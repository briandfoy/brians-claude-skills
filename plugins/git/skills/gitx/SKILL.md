---
name: gitx
description: Use when the user runs /gitx or asks to open or show the current repo in GitX.
license: Artistic-2.0
compatibility: Needs macOS with GitX installed
---

# Open the repo in GitX

The user has asked for this, so do it without asking first.

1. Run `git rev-parse --show-toplevel` in the current directory to get the
   top of the repo. If it isn't a repo, tell the user and stop.

2. Open that directory, with its path in place of `REPO`:

		open -a GitX "REPO"

3. Say which repo you opened, in one line. If `open` fails, show the user
   its error.
