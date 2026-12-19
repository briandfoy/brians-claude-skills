# brians-claude-skills

This repo is a Claude Code plugin marketplace. Each plugin groups the
skills for one subject.

	.claude-plugin/marketplace.json             lists the plugins
	plugins/PLUGIN/.claude-plugin/plugin.json   describes one plugin
	plugins/PLUGIN/skills/SKILL/SKILL.md        one skill

## Every skill declares its license

* every *SKILL.md* must have a `license` field in its frontmatter. A
  skill without one is not finished.

* use the SPDX identifier for the license

* use `Artistic-2.0` unless brian says otherwise or the skill includes
  someone else's work

* if a skill includes someone else's work, declare a license that their
  terms allow, keep their copyright notice, and put their license file
  in the skill's directory

* if you can't tell how something is licensed, ask brian before adding it

The frontmatter for a skill looks like this:

	---
	name: skill-name
	description: What the skill does, and when to use it
	license: Artistic-2.0
	---

## Adding skills and plugins

* the `name` in *SKILL.md* must match the name of the skill's directory

* a new plugin needs its own *plugin.json*, an entry in
  *marketplace.json*, and a row in the table in *README.md*

* do not add a `version` to *plugin.json* or *marketplace.json*. Without
  one, every commit counts as a new version, so people get updates.

* check changes with `claude plugin validate .` and
  `claude plugin validate plugins/PLUGIN`. A warning about the missing
  version is expected.

## Releases

* pushing a tag that starts with `release-`, such as
  `release-20261218.001`, runs *.github/workflows/release.yml*. It
  archives the repo, attests the archive, and creates the GitHub release.
