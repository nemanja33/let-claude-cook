# let-claude-cook

Claude Code skills with meme names that do useful work.

| Skill | What it does |
|---|---|
| [`/do-the-git-thing`](skills/do-the-git-thing/SKILL.md) | Commits, pushes, opens a PR, handles the review agent's comments and merges when everything is green |
| [`/let-claude-cook`](skills/let-claude-cook/SKILL.md) | Takes a goal to a finished feature: asks what is unclear, plans, writes ticket batches and prompts, reviews them, implements and verifies batch by batch, committing on its own or waiting for your review, then audits the finished work |

## Install

From the root of this repo, link a skill into your personal skills folder to use it in every project.

Linux and macOS:

```bash
mkdir -p ~/.claude/skills
ln -s "$PWD/skills/do-the-git-thing" ~/.claude/skills/do-the-git-thing
```

Windows (PowerShell, no admin rights needed):

```powershell
New-Item -ItemType Directory -Force "$HOME\.claude\skills"
New-Item -ItemType Junction -Path "$HOME\.claude\skills\do-the-git-thing" -Target "$PWD\skills\do-the-git-thing"
```

On Windows, the project link in `.claude/skills` may check out as a plain text file, so use the commands above even inside this repo.

To link another skill, use its name in place of `do-the-git-thing`.

## Usage

```
/let-claude-cook add CSV export to the reports page
/let-claude-cook <goal> --time 2h      # start no new ticket after two hours
/let-claude-cook <goal> --no-commit    # leave everything uncommitted
```

At the start it asks whether to commit automatically, or to wait for your approval before committing each ticket or each batch. Run it with the same goal again to resume in a new session. It works on its own branch and needs a clean tree to start, so commit your work first and leave the project alone while it is building. Its documents go in `docs/<feature>/` and stay out of git.

```
/do-the-git-thing              # picks the target branch from the repo's habits
/do-the-git-thing dev          # open the PR against dev
/do-the-git-thing --no-merge   # stop once the PR is ready to merge
```

## Setup

`/do-the-git-thing` needs:

- the [GitHub CLI](https://cli.github.com), signed in with `gh auth login`
- a GitHub `origin` remote you have write access to
- a review agent on the repo, if you want it to merge without asking
- CI is optional. Without it, the repo's own tests are run locally, and if there are none it asks before merging

Install and sign in:

| System | Install the GitHub CLI |
|---|---|
| Windows | `winget install --id GitHub.cli -e` |
| macOS | `brew install gh` |
| Fedora, Nobara | `sudo dnf install gh` |
| Debian, Ubuntu | `sudo apt install gh` |
| Arch | `sudo pacman -S github-cli` |

```
gh auth login
```

Windows also needs [Git for Windows](https://git-scm.com/download/win), which provides Git and the Git Bash that runs the setup check:

```powershell
winget install --id Git.Git -e
```

Reopen the terminal and Claude Code after installing either one.

You don't have to check these by hand. The skill checks first and, if something is missing, tells you what to run.

## Checking the skills

GitHub Actions checks every skill header and runs ShellCheck on the scripts. To run the header check yourself:

```bash
bash scripts/check-skills.sh
```
