---
name: create-mirrored-repos
description: Use when creating a repo on GitHub, GitLab, Bitbucket, and Codeberg together, when backing up or mirroring a GitHub repo to the other services, or when setting up an "all" remote that pushes to every service at once.
license: Artistic-2.0
compatibility: Needs git, Perl 5.14 or later with IO::Socket::SSL, and an API credential for each service
---

# Create mirrored repos

GitHub is the main repo. GitLab, Bitbucket, and Codeberg are only backups
of it. A remote named `all` pushes to all four and fetches from only
GitHub, so nothing ever comes back from a backup.

*scripts/create_repos.pl* in this skill's directory does the work through
each service's API. Use it instead of writing your own requests: it checks
every service before it creates anything, and it never prints credentials.

## Steps

Run these inside the repo. `SKILL_DIR` is this skill's directory.

1. Run `git remote -v`. If the repo is already on GitHub under an
   organization or someone else's account, stop and tell the user. The
   script only works with the user's own account, so it would make a
   second repo there.

2. Find out whether the repos should be public or private. If the user
   hasn't said, ask.

3. Do a dry run, which changes nothing:

		perl SKILL_DIR/scripts/create_repos.pl --visibility public --dry-run

4. Show the user the result, and tell them that the real run also sets up
   the `all` remote and makes it the default for the current branch.

   * `missing` means it will create that repo.
   * `exists` means it will use the repo at that address as it is. Make
     sure it's the same project, because `all` will push to it.
   * `PROBLEM` means nothing can be created yet. Tell the user what that
     service needs. They can fix it, or leave out that backup with
     `--skip SERVICE`. GitHub can't be skipped.

5. Once the user agrees, run it again without `--dry-run`.

6. The script doesn't push. When the user wants to push, use `git push`
   for the current branch. To back up a repo that already has history, ask
   whether to push every branch and tag, since that publishes all of them:

		git push all --all
		git push all --tags

It's safe to run again. It leaves existing repos alone and adds only what's
missing, so that's also how to add a backup that was skipped. It doesn't
touch `origin` or any other remote. If there's already an `all`, it changes
the fetch URL to GitHub and keeps the push URLs that are there.

## Options

| Option               | What it does                                          |
|----------------------|-------------------------------------------------------|
| `--visibility`       | `public` or `private` on every service (required)     |
| `--dry-run`          | Checks every service, then stops                      |
| `--name NAME`        | Uses this repo name instead of the directory's name   |
| `--description TEXT` | Sets the description on every new repo                |
| `--skip SERVICE`     | Leaves out one backup; repeat it to leave out more    |

## Credentials

These come from the environment. Never print them, and never put them in a
file or a command.

| Service   | Variables                                                   | Access it needs                |
|-----------|-------------------------------------------------------------|--------------------------------|
| GitHub    | `GH_TOKEN` or `GITHUB_TOKEN`                                | Create repos                   |
| GitLab    | `GITLAB_TOKEN`                                              | `api`                          |
| Codeberg  | `CODEBERG_API_TOKEN`                                        | Write to repositories and user |
| Bitbucket | `BITBUCKET_EMAIL` and `BITBUCKET_API_TOKEN`                 | Read and administer repos      |
| Bitbucket | or `BITBUCKET_API_KEY` and `BITBUCKET_API_SECRET` for OAuth | `repository:admin`             |

Bitbucket also needs `BITBUCKET_WORKSPACE`, or `BITBUCKET_USER` if the
workspace has the same name. If both kinds of Bitbucket credential are set,
the script uses `BITBUCKET_API_TOKEN`. Bitbucket app passwords stopped
working in June 2026.

If a credential fails, tell the user what it needs and let them set the
right variable. Don't try other credentials you find, even if the user
says any of them will do.

## When something goes wrong

| What you see                               | What to do                                                                                        |
|--------------------------------------------|---------------------------------------------------------------------------------------------------|
| `HTTP 401`                                 | The credential is wrong or expired. The user needs a new one.                                     |
| `HTTP 403`                                 | The credential doesn't have the access in the table above.                                        |
| `WARNING: not public` or `not private`     | An existing repo has the other visibility. Ask the user before going on.                          |
| `FAILED` on one service                    | The others were created. Fix the problem, then run it again.                                      |
| `Host key verification failed` on a push   | The user needs to connect to that host once with `ssh` and check its key.                         |
| GitHub rejects a push                      | The local branch is behind GitHub. Pull from `all`, then push again.                              |
| Only a backup rejects a push               | See the next section.                                                                             |

### Only a backup rejects a push

The backup has commits that aren't in the local branch, often because the
branch was rebased or amended after the last push. The other services still
got the push. Look at the extra commits before doing anything else:

	git remote get-url --push --all all
	git fetch BACKUP_URL BRANCH
	git log --oneline BRANCH..FETCH_HEAD

Show them to the user. Only if the user then says to replace them, force
that one backup, using the hash that `git rev-parse FETCH_HEAD` shows:

	git push --force-with-lease=BRANCH:HASH BACKUP_URL BRANCH

Never force a push to `all`, because that forces GitHub too.
