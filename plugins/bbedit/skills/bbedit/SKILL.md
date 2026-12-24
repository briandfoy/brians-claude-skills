---
name: bbedit
description: Use when the user runs /bbedit or asks to open the current directory or project in BBEdit.
license: Artistic-2.0
compatibility: Needs macOS with BBEdit and its command-line tools installed
---

# Open the current directory in BBEdit

The user has asked for this, so do it without asking first.

1. In the current directory, run:

		bbedit .

	BBEdit opens the directory as a project.

2. Say which directory you opened, in one line. If `bbedit` fails, show
   the user its error. If there's no `bbedit` command, tell the user to
   choose Install Command Line Tools from the BBEdit menu.
