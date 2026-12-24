# brian's Claude skills

These are the Claude skills I find personally useful. I work mostly on
macOS, and mostly on Perl things, so that's what they're good at. Steal
what you like and ignore the rest.

The skills are grouped into plugins, so you can install only the ones
you want:

| Plugin    | What it's for         |
|-----------|-----------------------|
| `bbedit`  | Working with BBEdit   |
| `git`     | Working with Git      |
| `linux`   | Working on Linux      |
| `macos`   | Working on macOS      |
| `perl`    | Working with Perl     |
| `testing` | Testing software      |
| `windows` | Working on Windows    |

## Installation

You need [Claude Code](https://code.claude.com/docs). Add this repo as a
plugin marketplace, then install the plugins you want:

	claude plugin marketplace add briandfoy/brians-claude-skills
	claude plugin install perl@brians-claude-skills

You can do the same thing from inside a Claude Code session:

	/plugin marketplace add briandfoy/brians-claude-skills
	/plugin install perl@brians-claude-skills

A skill can run commands as you, so read the ones in a plugin before
you install it.

If you want only one skill, copy its directory from
*plugins/PLUGIN/skills* into *~/.claude/skills*.

## Using the skills

Claude uses a skill on its own when your request matches the skill's
description. To run one yourself, use the plugin name and the skill
name:

	/perl:skill-name

To see what's in a plugin you've installed:

	claude plugin details perl

## Updating

	claude plugin marketplace update brians-claude-skills
	claude plugin update perl@brians-claude-skills

## Removing

Remove one plugin, or remove the marketplace and everything you
installed from it:

	claude plugin uninstall perl@brians-claude-skills
	claude plugin marketplace remove brians-claude-skills

## Verifying a release

You don't need a release to use the skills, but each one has an archive
of the repo with an attestation that GitHub built it from this source.
Check the archive with the [GitHub CLI](https://cli.github.com):

	gh attestation verify ARCHIVE.tar.gz --repo briandfoy/brians-claude-skills

## License

This repo is licensed under the Artistic License 2.0. See the
[LICENSE](LICENSE) file. Each skill also declares its own license in its
*SKILL.md*, and that's the one that applies to that skill.
