---
name: update-before-commit
description: Use when about to commit to master, main, or whatever the default branch is in a repo that's on GitHub, including when giving the user a commit command to run themselves, or when a push to that branch was rejected because the remote has newer commits.
license: Artistic-2.0
compatibility: Needs git 2.27 or later
---

# Update before committing

Get the latest commits from GitHub before every commit to the default
branch, so the new commit goes on top of them. The local copy can be out
of date even when `git status` says it isn't, because `git status` only
knows about the last fetch.

This covers how to commit, not whether to. Commit only if the user or the
project's instructions allow it. If the user runs the commands themselves,
give them these steps along with the commit.

## Steps

1. Run `git branch --show-current`. If it isn't `master`, `main`, or the
   repo's default branch, this skill doesn't apply.

2. Run `git fetch`. If it fails, stop and tell the user. Don't go on to
   the next step, because the status will look up to date when it may not
   be. Commit without updating only if the user says to.

3. Run `git status --short --branch`, and use the first line:

   | First line ends with     | What to do                                        |
   |--------------------------|---------------------------------------------------|
   | `master...all/master`    | It's up to date. Commit.                          |
   | `[ahead 1]`              | It's up to date, with unpushed commits. Commit.   |
   | `[behind 1]`             | Fast-forward, as shown below.                     |
   | `[ahead 1, behind 1]`    | Rebase, as shown below.                           |
   | `master`, or `[gone]`    | It doesn't follow a GitHub branch. Ask the user.  |

4. If that brought in new commits, run the project's tests again, or
   whatever check the change already passed. If they fail, don't commit.
   Tell the user what broke and which new commits came in.

5. Look at `git diff --cached`, then commit what the user wanted
   committed and nothing else. Tell them which new commits came in.

## Fast-forward

List the new commits so you can tell the user about them, then update:

	git log --oneline HEAD..FETCH_HEAD
	git merge --ff-only

This keeps uncommitted work as it is, including what's staged. If the new
commits change the same files, it refuses and changes nothing. Then save
what's staged, as shown below, and use:

	git merge --ff-only --autostash

That sets the work aside, updates, and puts the work back.

## Rebase

The branch has local commits that were never pushed, and GitHub has others.
Save what's staged, as shown below, then put the local commits on top:

	git pull --rebase --autostash

If it stops with a conflict, show the user. `git rebase --abort` goes back
to where the branch was.

## Keep the same changes staged

`--autostash` forgets what was staged. Running `git add` on the files again
isn't enough, because the user may have staged only part of a file. If
anything is staged, save it to a temporary file outside the repo first:

	git diff --cached --binary --output=PATCH

After the update says `Applied autostash`, stage exactly that again:

	git restore --staged .
	git apply --cached --3way PATCH

## When the work conflicts

Read the output of any command that uses `--autostash`. It can say
`Applying autostash resulted in conflicts` and still report success.

When it says that, the files have conflict markers and the original work is
safe in `git stash list`. Show the user both versions, and settle both the
conflict and what to stage with them before committing. Drop the stash only
after they agree that nothing is missing.

If git refuses because an untracked file would be overwritten, GitHub has a
new file with the same name. Show the user both versions. Don't move or
delete theirs.

Never get past any of this with `git reset --hard`, `git checkout -- FILE`,
or a forced push. Those throw away someone's work.
