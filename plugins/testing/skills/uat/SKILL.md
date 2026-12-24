---
name: uat
description: Use when the user runs /uat or asks for a user acceptance testing (UAT) list, a manual test plan, or a checklist for trying a repo's new changes by hand before committing, merging, or releasing them.
license: Artistic-2.0
compatibility: Needs git
---

# Write a user acceptance testing list

Write a Markdown checklist that the user works through by hand to decide
whether the new changes are right. Run every step yourself first, so the
list works and its expected results are true.

The user has asked for this, so write the file and run its commands
without asking first. Change nothing else in the repo, and don't commit.

## Choose the changes

1. If the user named some changes, such as `/uat the remove command`,
   cover only those, along with any messages and docs that changed because
   of them. Look in the uncommitted work first, then in the log.

2. Otherwise, cover everything since the last release, including
   uncommitted and untracked files. `git describe --tags --abbrev=0`
   gives the last tag. If there are no tags, ask the user where to start.

3. Read the diff, its tests, and its docs. Keep the changes that someone
   who uses the software can notice: commands, output, errors, files,
   pages, and docs. Leave out CI, tests, and refactoring.

## Choose the file

Use the name *uat.md*. If the repo has a directory for plans or notes that
git ignores, put it there, next to the plans for the next release if there
are any. Otherwise, put it at the top of the repo. If there's already a
*uat.md*, read it, and ask before you replace it.

## Write the list

It has these parts, in this order:

1. **Title and scope.** The date, the commit, whether there is
   uncommitted work, and which changes it covers.

2. **Summary table.** One row for each test: its number, what it checks,
   the commit or issue it comes from, and whether it passed for you.

3. **Setup.** Commands to paste that make everything the tests need:
   config, data, and local stand-ins for any servers. They:

   * use a fixed directory outside the repo, such as */tmp/REPO-uat*, so
     that later commands can name it
   * stop at the first error without closing the user's terminal, so the
     rest don't run in the wrong place. Give the commands to `sh -e` in a
     heredoc, not to the user's shell.
   * run the code from the repo, not an installed copy, with an
     interpreter that has what the code needs
   * cover every place the software looks for its config, including the
     ones it falls back to in the home directory

   Give one short command that puts everything back to the start, so each
   test can begin with it.

4. **Tests.** Each one has a line that says why it matters, then numbered
   steps in the order the user does them, as shown below.

5. **Clean up.** Commands that remove everything the setup made.

6. **Also noticed.** Problems outside these tests, and what the list
   doesn't cover, such as other platforms.

## Write each test as steps

A test is a sequence of steps. Each step has:

* **one action**: a single command to paste, or one thing to do
* **its expected outcome**: a checkbox for each thing the user should see
  right after that action, with the exact words or values

The user checks the outcome of a step before going on to the next one, so
the first box they can't check shows which action went wrong. Putting
everything back to the start is step 1, except in a test that only reads
docs. Looking at a file or a list to see what an action changed is a step
too. When an action prints nothing, the outcome is "It prints nothing".
When it should change nothing, the outcome says what is still the same.
Check an exit code only when a script would depend on it.

For example:

	### 3. Go back to an older version

	If a release turns out to be bad, removing it brings back the last one.

	1. Put everything back to the start.

			./reset

		- [ ] It prints `Ready`.

	2. Remove Foo 2.0.

			./tool --remove Foo-2.0.tar.gz

		- [ ] It prints `Removed Foo-2.0.tar.gz`.
		- [ ] It prints `Now using Foo 1.0`.

	3. List what's left.

			./tool --list

		- [ ] The only line is `Foo 1.0`.

If a step fails, the user stops that test and goes on to the next one.

## Choose what to test

Test each change the way people will really use it, start to finish. Then
try what they'll get slightly wrong: a path written another way, a missing
option, the same command twice. Leave out anything the automated tests
cover that a person learns nothing from seeing. Someone should be able to
finish the list in about half an hour.

The user's real config, data, accounts, and servers are off limits, in the
list and when you run it.

## Run the list

If the setup's directory already exists, use another name in the list.
Then run every command in order, exactly as written, from the setup to the
clean up. If you have to keep temporary files somewhere else, change only
the directory. Use an interactive shell in a real terminal, because some
commands ask questions or print differently there. Compare each step's
outcome with its checkboxes before you run the next step. If you change a
step, run that test again from step 1.

Each checkbox says what should happen. The software fails a test when it
contradicts its docs or its own messages, loses something, or leaves a job
half done. Then leave the checkbox as it is, write "fails now" next to it,
put the number of the step in the table, and say what happens instead. If
more than one result would be right, the checkbox says what they have in
common, such as "the file and its entry are both there or both gone".
Don't fix the software.

## Tell the user

Start with the tests that fail, with the step and what goes wrong there.
Then give the file, which changes it covers, how many tests it has, and
any step you couldn't run.
