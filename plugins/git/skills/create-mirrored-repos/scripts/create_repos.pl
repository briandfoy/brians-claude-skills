#!/usr/bin/env perl
# This file is licensed under the Artistic License 2.0
package local::create_repos;
use v5.14;
use warnings;

use Encode         qw(decode);
use File::Basename qw(basename);
use Getopt::Long   qw(GetOptionsFromArray);
use HTTP::Tiny;
use JSON::PP;
use MIME::Base64   qw(encode_base64);

=encoding utf8

=head1 NAME

create_repos.pl - create the same repo on GitHub, GitLab, Bitbucket, and Codeberg

=head1 SYNOPSIS

	perl create_repos.pl --visibility public|private [--dry-run]
		[--name NAME] [--description TEXT] [--skip SERVICE]

=head1 DESCRIPTION

Run this inside a git repo. It creates the repo on each service that
doesn't already have it, then sets up a remote named C<all> that fetches
from GitHub and pushes to every service. The other services are only
backups. It does not push.

It checks every service before it creates anything. If one of them has a
problem, it stops there.

This never prints a request, because requests contain the credentials.

=head1 OPTIONS

=over 4

=item * --visibility - C<public> or C<private>, for every service (required)

=item * --dry-run - check every service, then stop

=item * --name - the repo name (default: the name of the top directory)

=item * --description - a short description for every service

=item * --skip - leave out C<gitlab>, C<bitbucket>, or C<codeberg>; can be repeated

=back

=head1 ENVIRONMENT

=over 4

=item * GH_TOKEN or GITHUB_TOKEN, in the same order that C<gh> uses them

=item * GITLAB_TOKEN

=item * CODEBERG_API_TOKEN

=item * BITBUCKET_WORKSPACE, or BITBUCKET_USER if they are the same

=item * BITBUCKET_EMAIL and BITBUCKET_API_TOKEN, or BITBUCKET_API_KEY and BITBUCKET_API_SECRET for an OAuth consumer

=back

=head1 LICENSE

This is licensed under the Artistic License 2.0.

=cut

my $JSON = JSON::PP->new->utf8->canonical;

# GitHub is first because everything else is a backup of it.
my @Services = (
	{
		id     => 'github',
		label  => 'GitHub',
		auth   => sub { 'Bearer ' . ( $ENV{GH_TOKEN} || env('GITHUB_TOKEN') ) },
		owner  => sub { api( 'GET', 'https://api.github.com/user', $_[0] )->{login} },
		lookup => sub { "https://api.github.com/repos/$_[0]/$_[1]" },
		create => sub {
			my( $owner, $name, $opt ) = @_;
			return 'https://api.github.com/user/repos',
				{ name => $name, private => is_private($opt) };
			},
		parse  => sub { {
			ssh        => $_[0]{ssh_url},
			web        => $_[0]{html_url},
			visibility => $_[0]{private} ? 'private' : 'public',
			} },
	},
	{
		id     => 'gitlab',
		label  => 'GitLab',
		auth   => sub { 'Bearer ' . env('GITLAB_TOKEN') },
		owner  => sub { api( 'GET', 'https://gitlab.com/api/v4/user', $_[0] )->{username} },
		lookup => sub { "https://gitlab.com/api/v4/projects/$_[0]%2F$_[1]" },
		create => sub {
			my( $owner, $name, $opt ) = @_;
			return 'https://gitlab.com/api/v4/projects',
				{ name => $name, path => $name, visibility => $opt->{visibility} };
			},
		parse  => sub { {
			ssh        => $_[0]{ssh_url_to_repo},
			web        => $_[0]{web_url},
			visibility => $_[0]{visibility},
			} },
	},
	{
		id     => 'bitbucket',
		label  => 'Bitbucket',
		auth   => \&bitbucket_auth,
		owner  => sub { $ENV{BITBUCKET_WORKSPACE} // env('BITBUCKET_USER') },
		lookup => \&bitbucket_url,
		ready  => \&bitbucket_ready,
		create => sub {
			my( $owner, $name, $opt ) = @_;
			return bitbucket_url( $owner, $name ),
				{ scm => 'git', is_private => is_private($opt) };
			},
		parse  => sub {
			my( $ssh ) = grep { $_->{name} eq 'ssh' } @{ $_[0]{links}{clone} };
			return {
				ssh        => $ssh->{href},
				web        => $_[0]{links}{html}{href},
				visibility => $_[0]{is_private} ? 'private' : 'public',
				};
			},
	},
	{
		id     => 'codeberg',
		label  => 'Codeberg',
		auth   => sub { 'token ' . env('CODEBERG_API_TOKEN') },
		owner  => sub { api( 'GET', 'https://codeberg.org/api/v1/user', $_[0] )->{login} },
		lookup => sub { "https://codeberg.org/api/v1/repos/$_[0]/$_[1]" },
		create => sub {
			my( $owner, $name, $opt ) = @_;
			return 'https://codeberg.org/api/v1/user/repos',
				{ name => $name, private => is_private($opt), default_branch => $opt->{branch} };
			},
		parse  => sub { {
			ssh        => $_[0]{ssh_url},
			web        => $_[0]{html_url},
			visibility => $_[0]{private} ? 'private' : 'public',
			} },
	},
	);

exit run( @ARGV ) unless caller;

sub run {
	my( @args ) = @_;
	STDOUT->autoflush(1);

	my %opt = ( skip => [] );
	GetOptionsFromArray( \@args, \%opt,
		qw( visibility=s name=s description=s skip=s@ dry-run ) )
		or return usage();
	return usage( "Unexpected arguments: @args" ) if @args;
	return usage( 'Use --visibility public or --visibility private' )
		unless ( $opt{visibility} // '' ) =~ /\A(?:public|private)\z/;

	my %backups = map { $_->{id}, 1 } @Services[ 1 .. $#Services ];
	foreach my $id ( @{ $opt{skip} } ) {
		return usage( "Can't skip $id. Use one of: " . join ' ', sort keys %backups )
			unless $backups{$id};
		}

	my( $top ) = git_lines( qw(rev-parse --show-toplevel) );
	return problem( 'Run this inside a git repo' ) unless defined $top;
	( $opt{branch} ) = git_lines( qw(symbolic-ref --short HEAD) );
	return problem( 'Check out a branch first' ) unless defined $opt{branch};

	my $name = $opt{name} // basename($top);
	return problem( "<$name> won't work as a repo name on every service; use --name" )
		if $name !~ /\A[a-z0-9][a-z0-9._-]*\z/i or $name =~ /\.git\z/i;

	my( $can_ssl, $why ) = HTTP::Tiny->can_ssl;
	return problem( "Perl can't use HTTPS: $why" ) unless $can_ssl;

	my %skip     = map { $_, 1 } @{ $opt{skip} };
	my @services = grep { ! $skip{ $_->{id} } } @Services;

	# Check everything first so a bad credential doesn't leave the repo on
	# only some of the services.
	my( @repos, $problems );
	foreach my $service ( @services ) {
		my $repo = eval { check( $service, $name ) };
		if( ! $repo ) {
			report( $service, 'PROBLEM', $@ );
			$problems++;
			next;
			}
		push @repos, $repo;
		if( $repo->{found} ) { report_found( $service, 'exists', $repo->{found}, \%opt ) }
		else { report( $service, 'missing', "will create $repo->{owner}/$name ($opt{visibility})" ) }
		}

	return problem( 'Nothing was created. Fix the problems, or leave out a backup with --skip.' )
		if $problems;

	if( $opt{'dry-run'} ) {
		say 'Dry run: nothing was created or changed.';
		return 0;
		}

	my $failures = 0;
	foreach my $repo ( grep { ! $_->{found} } @repos ) {
		$repo->{found} = eval { create( $repo, $name, \%opt ) };
		if( $repo->{found} ) {
			report_found( $repo->{service}, 'created', $repo->{found}, \%opt );
			next;
			}

		report( $repo->{service}, 'FAILED', $@ );
		return problem( 'Stopped: there is nothing to back up without GitHub.' )
			if $repo->{service}{id} eq 'github';
		$failures++;
		}

	configure_remote( $opt{branch}, map { $_->{found}{ssh} } grep { $_->{found} } @repos );

	return problem( 'Run this again to retry the services that failed.' ) if $failures;
	return 0;
	}

sub check {
	my( $service, $name ) = @_;

	my $auth  = $service->{auth}->();
	my $owner = $service->{owner}->($auth) // die "Could not get the account name\n";
	my $data  = api( 'GET', $service->{lookup}->( $owner, $name ), $auth );
	$service->{ready}->() if ! $data and $service->{ready};

	return {
		service => $service,
		auth    => $auth,
		owner   => $owner,
		found   => $data ? $service->{parse}->($data) : undef,
		};
	}

sub create {
	my( $repo, $name, $opt ) = @_;

	my( $url, $body ) = $repo->{service}{create}->( $repo->{owner}, $name, $opt );
	$body->{description} = decode( 'UTF-8', $opt->{description} )
		if defined $opt->{description};

	return $repo->{service}{parse}->( api( 'POST', $url, $repo->{auth}, $body ) );
	}

# The fetch URL is only GitHub. Once a remote has any pushurl, git stops
# pushing to its url, so GitHub has to be a pushurl too.
sub configure_remote {
	my( $branch, $github, @backups ) = @_;

	git( qw(remote add all), $github ) unless grep { $_ eq 'all' } git_lines( 'remote' );
	git( qw(config --replace-all remote.all.url), $github );

	my %already = map { $_, 1 } git_lines( qw(config --get-all remote.all.pushurl) );
	foreach my $url ( grep { ! $already{$_} } $github, @backups ) {
		git( qw(config --add remote.all.pushurl), $url );
		}

	git( 'config', "branch.$branch.remote", 'all' );
	git( 'config', "branch.$branch.merge", "refs/heads/$branch" );

	say "\nThe all remote is the default for $branch:";
	say "  fetch  $github";
	say "  push   $_" foreach git_lines( qw(config --get-all remote.all.pushurl) );
	}

# Returns the decoded response, or nothing if a GET finds no such thing.
# Redirects are off so that a renamed repo isn't mistaken for this one.
sub api {
	my( $method, $url, $auth, $body ) = @_;
	state $http = HTTP::Tiny->new( max_redirect => 0, timeout => 30, verify_SSL => 1 );

	my %request = ( headers => { Accept => 'application/json', Authorization => $auth } );
	if( defined $body ) {
		$request{headers}{'Content-Type'} = ref $body ? 'application/json' : 'application/x-www-form-urlencoded';
		$request{content} = ref $body ? $JSON->encode($body) : $body;
		}

	my $response = $http->request( $method, $url, \%request );
	my $data     = eval { $JSON->decode( $response->{content} ) };

	return $data if $response->{success} and ref $data eq ref {};
	return undef if $method eq 'GET' and $response->{status} == 404;
	die "HTTP $response->{status}: " . error_text( $response, $data ) . "\n";
	}

sub error_text {
	my( $response, $data ) = @_;

	my @parts;
	if( ref $data eq ref {} ) {
		my $error = $data->{error_description} // $data->{message} // $data->{error};
		if( ref $error eq ref {} and defined $error->{message} ) {
			push @parts, $error->{message};
			my $required = ref $error->{detail} eq ref {} ? $error->{detail}{required} : undef;
			push @parts, "It needs @$required." if ref $required eq ref [];
			}
		elsif( defined $error ) {
			push @parts, ref $error ? $JSON->encode($error) : $error;
			}
		push @parts, map { ref $_ eq ref {} ? $_->{message} // () : () } @{ $data->{errors} }
			if ref $data->{errors} eq ref [];
		}

	# HTTP::Tiny uses 599 when it couldn't complete the request
	push @parts, $response->{status} == 599 ? $response->{content} : $response->{reason}
		unless @parts;

	return substr( join( ' ', @parts ) =~ s/\s+/ /gr, 0, 300 );
	}

my $Bitbucket_scopes;

sub bitbucket_auth {
	undef $Bitbucket_scopes;
	return basic( env('BITBUCKET_EMAIL'), env('BITBUCKET_API_TOKEN') )
		if length( $ENV{BITBUCKET_API_TOKEN} // '' );

	die "Set BITBUCKET_EMAIL and BITBUCKET_API_TOKEN, or BITBUCKET_API_KEY and BITBUCKET_API_SECRET\n"
		unless length( $ENV{BITBUCKET_API_KEY} // '' );

	my $data = api(
		'POST', 'https://bitbucket.org/site/oauth2/access_token',
		basic( env('BITBUCKET_API_KEY'), env('BITBUCKET_API_SECRET') ),
		'grant_type=client_credentials'
		);
	$Bitbucket_scopes = $data->{scope};
	return "Bearer $data->{access_token}";
	}

# Looking up a missing repo works even when the key can't create one
sub bitbucket_ready {
	return unless defined $Bitbucket_scopes;
	die "BITBUCKET_API_KEY can't create repos. Its OAuth consumer needs repository:admin.\n"
		unless grep { $_ eq 'repository:admin' } split ' ', $Bitbucket_scopes;
	}

# Bitbucket repo names in URLs are always lowercase
sub bitbucket_url { sprintf 'https://api.bitbucket.org/2.0/repositories/%s/%s', $_[0], lc $_[1] }

sub basic { 'Basic ' . encode_base64( join( ':', @_ ), '' ) }

sub env {
	my( $name ) = @_;
	return $ENV{$name} if length( $ENV{$name} // '' );
	die "Set $name\n";
	}

sub is_private { $_[0]{visibility} eq 'private' ? JSON::PP::true : JSON::PP::false }

sub git {
	system( 'git', @_ ) == 0 or die "Failed: git @_\n";
	}

sub git_lines {
	open my $fh, '-|', 'git', @_ or die "Could not run git: $!\n";
	chomp( my @lines = <$fh> );
	close $fh;
	return @lines;
	}

sub report {
	my( $service, $state, $message ) = @_;
	chomp $message;
	printf "%-10s %-8s %s\n", $service->{label}, $state, $message;
	}

sub report_found {
	my( $service, $state, $found, $opt ) = @_;
	my $note = $found->{visibility} eq $opt->{visibility} ? '' : " WARNING: not $opt->{visibility}";
	report( $service, $state, "$found->{web} ($found->{visibility})$note" );
	}

sub problem {
	say STDERR $_[0];
	return 1;
	}

sub usage {
	say STDERR $_[0] if @_;
	say STDERR 'Usage: create_repos.pl --visibility public|private [--dry-run] [--name NAME] [--description TEXT] [--skip SERVICE]';
	return 2;
	}

1;
