#!/usr/bin/env bash
# Read-only setup check for /do-the-git-thing. Reports every problem it can find
# in one run, so the user does not have to fix them one failed attempt at a time.
# Exit 0: ready (warnings allowed). Exit 1: something is MISSING.

missing=0
need() { missing=1; printf 'MISSING: %s\n  fix: %s\n' "$1" "$2"; }
warn() { printf 'WARNING: %s\n  fix: %s\n' "$1" "$2"; }

install_hint() {
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) echo 'winget install --id GitHub.cli -e   (then reopen the terminal and Claude Code)'; return ;;
  esac
  if command -v dnf >/dev/null; then echo 'sudo dnf install gh'
  elif command -v brew >/dev/null; then echo 'brew install gh'
  elif command -v pacman >/dev/null; then echo 'sudo pacman -S github-cli'
  elif command -v apt-get >/dev/null; then echo 'sudo apt install gh'
  else echo 'see https://cli.github.com'
  fi
}

finish() {
  if [ "$missing" -eq 0 ]; then echo 'READY'; exit 0; fi
  echo 'NOT READY'
  exit 1
}

command -v git >/dev/null || { need 'git is not installed' 'install git'; finish; }

# Another program called `gh` can shadow the GitHub CLI, so check what each one says it is.
GH=''
while IFS= read -r candidate; do
  if "$candidate" --version 2>/dev/null | grep -qE '^gh version [0-9]'; then GH=$candidate; break; fi
done < <(type -ap gh)

if [ -z "$GH" ]; then
  other=$(command -v gh)
  note=''
  [ -n "$other" ] && note=" ($other is a different program; after installing, run the new one by its full path)"
  need "GitHub CLI is not installed$note" "$(install_hint)"
else
  echo "GH=$GH"
  # How the user should type it. Plain `gh` works when nothing shadows it; on Windows
  # the full path has spaces in it, so it has to be quoted otherwise.
  if [ "$(command -v gh)" = "$GH" ]; then gh_cmd=gh; else gh_cmd="\"$GH\""; fi
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  need 'this folder is not a git repository' 'cd into your project, or run: git init'
  finish
fi

[ -n "$(git config user.name)" ] || need 'git has no user name' 'git config --global user.name "Your Name"'
[ -n "$(git config user.email)" ] || need 'git has no email' 'git config --global user.email "you@example.com"'

git symbolic-ref -q HEAD >/dev/null || need 'HEAD is detached' 'git switch <branch>'
git_dir=$(git rev-parse --git-dir)
for state in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
  [ -e "$git_dir/$state" ] && need "a merge, rebase, cherry-pick or revert is half done ($state)" 'finish or abort it first (git status shows how)'
done

url=$(git remote get-url origin 2>/dev/null)
if [ -z "$url" ]; then
  need 'no "origin" remote' 'create a repo on GitHub, then: git remote add origin <url>'
  finish
fi

# git@host:owner/repo, ssh://git@host/owner/repo and https://host/owner/repo all reduce to host.
host=$(printf '%s\n' "$url" | sed -E 's#^[a-z+]+://##; s#^[^/@]*@##; s#[:/].*$##')
if [ -z "$host" ]; then
  need "origin is not a GitHub URL ($url)" 'git remote set-url origin git@github.com:<owner>/<repo>.git'
  finish
fi
# An SSH alias from ~/.ssh/config (git@github-work:...) has to be resolved to the real host.
case "$url" in
  http*) ;;
  *) real=$(ssh -G "$host" 2>/dev/null | awk '$1 == "hostname" { print $2; exit }')
     [ -n "$real" ] && host=$real ;;
esac
[ "$host" = ssh.github.com ] && host=github.com

limit=''
command -v timeout >/dev/null && limit='timeout 20'
if ! heads=$(GIT_TERMINAL_PROMPT=0 $limit git ls-remote --heads origin 2>/dev/null); then
  need "cannot reach origin ($url)" 'check the URL, your network and your SSH key or token: git ls-remote origin'
elif [ -z "$heads" ]; then
  need 'the GitHub repo is empty, so there is no branch to open a PR against' 'git push -u origin <main-branch>'
fi

[ -n "$GH" ] || finish

if ! "$GH" auth status --hostname "$host" >/dev/null 2>&1; then
  need "GitHub CLI is not signed in to $host (or that is not a GitHub host)" "$gh_cmd auth login --hostname $host"
  finish
fi

# owner/repo from any remote URL form
slug() {
  git remote get-url "$1" 2>/dev/null |
    sed -E 's#^[a-z+]+://##; s#^[^/@]*@##; s#^[^:/]+[:/]##; s#^[0-9]+/##; s#/$##; s#\.git$##'
}
permission() { "$GH" repo view "$host/$1" --json viewerPermission --jq .viewerPermission 2>/dev/null; }

# Pushing needs write access to origin. Merging needs it on upstream too, if this is a fork.
level=$(permission "$(slug origin)")
case "$level" in
  ADMIN|MAINTAIN|WRITE) ;;
  '') need 'the GitHub CLI cannot read this repository' "check that the signed-in account has access: $gh_cmd repo view" ;;
  *) need "your access to origin is $level, so you cannot push to it" "work from your own fork: $gh_cmd repo fork --remote" ;;
esac
if git remote get-url upstream >/dev/null 2>&1; then
  case "$(permission "$(slug upstream)")" in
    ADMIN|MAINTAIN|WRITE) ;;
    *) warn 'this is a fork and you cannot merge into upstream; the PR is opened and left for the maintainers' 'nothing, unless you should have write access to upstream' ;;
  esac
fi

# Only a hint: a reviewer that has not commented yet will not show up here.
bots=$(
  for kind in pulls issues; do
    "$GH" api "repos/{owner}/{repo}/$kind/comments?sort=created&direction=desc&per_page=50" \
      --jq '.[] | select(.user.type == "Bot") | .user.login' 2>/dev/null
  done | grep -viE '^(dependabot|renovate|vercel|netlify|codecov)' | sort -u | tr '\n' ' '
)
if [ -n "$bots" ]; then
  echo "BOTS SEEN: $bots"
else
  warn 'no review agent seen on this repo; without one the PR is opened but not merged unless you say so' \
    'add one (/install-github-app for Claude, CodeRabbit, or Copilot review)'
fi

# A hint too: some CI services are set up outside the repo and leave no file here.
root=$(git rev-parse --show-toplevel)
ci=''
for config in "$root"/.github/workflows/*.yml "$root"/.github/workflows/*.yaml "$root"/.circleci/config.yml \
  "$root"/Jenkinsfile "$root"/azure-pipelines.yml "$root"/.travis.yml "$root"/.buildkite; do
  [ -e "$config" ] && ci=yes
done
[ -n "$ci" ] || warn 'no CI configuration found; merging then relies on the tests run on your machine, and it asks first if there are none' \
  'optional: add a workflow under .github/workflows that runs your tests'

finish
