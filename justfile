# List the available recipes
help:
	@just --list

# Validate the marketplace and every plugin
validate: licenses
	claude plugin validate .
	for plugin in plugins/*; do claude plugin validate "$plugin" || exit 1; done

# Check that every skill declares its license in its frontmatter
licenses:
	#!/usr/bin/env perl
	use strict;
	use warnings;

	my $missing = 0;
	foreach my $file ( glob 'plugins/*/skills/*/SKILL.md' ) {
		open my $fh, '<:encoding(UTF-8)', $file or die "$file: $!\n";
		my $text = do { local $/; <$fh> };
		my( $frontmatter ) = $text =~ /\A---\R(.*?)^---\h*$/ms;
		next if defined $frontmatter and $frontmatter =~ /^license:\h*\S/m;
		warn "$file: no license in the frontmatter\n";
		$missing++;
	}

	exit( $missing ? 1 : 0 );

# Start Claude Code with one plugin loaded from this directory, e.g. just try perl
try plugin:
	claude --plugin-dir plugins/{{plugin}}

# Tag HEAD and push the tag to make a GitHub release, e.g. just release 20261218.001
release version: validate
	@test -z "$(git status --porcelain)" || { echo "Commit your changes first; the release is made from HEAD" >&2; exit 1; }
	git tag release-{{version}}
	git push origin release-{{version}}
