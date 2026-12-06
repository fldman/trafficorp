#!/usr/bin/env bash
# Vercel Ignored Build Step (vercel.json "ignoreCommand").
# Vercel convention: exit 1 = continue the build, exit 0 = skip it.
# Whenever the answer is unclear, build.

set -u

ref="${VERCEL_GIT_COMMIT_REF:-}"
pr="${VERCEL_GIT_PULL_REQUEST_ID:-}"

build() { echo "ignore-build: building ($1)"; exit 1; }
skip() { echo "ignore-build: skipping ($1)"; exit 0; }

# 1. Branch gate: main, preview, staging, preview/*, staging/*, an unknown
#    ref, or any branch with an open PR. Everything else is skipped.
case "$ref" in
  main | preview | staging | preview/* | staging/* | "") ;;
  *) [ -n "$pr" ] || skip "branch '$ref' has no open PR" ;;
esac

# 2. Docs skip: compare against the last successful deploy of this branch
#    if that commit is in the clone, otherwise against the parent commit.
prev="${VERCEL_GIT_PREVIOUS_SHA:-}"
if [ -n "$prev" ] && git cat-file -e "${prev}^{commit}" 2>/dev/null; then
  base="$prev"
elif git rev-parse --verify -q 'HEAD^' >/dev/null 2>&1; then
  base="HEAD^"
else
  build "no base commit to compare against"
fi

# --no-renames lists both sides of a move, so moving a file into docs/
# still counts as a change outside docs/.
files="$(git -c core.quotePath=false diff --no-renames --name-only "$base" HEAD 2>/dev/null)" \
  || build "git diff failed"
[ -n "$files" ] || build "no changes detected since $base"

while IFS= read -r f; do
  case "$f" in
    docs/* | playbook/* | CLAUDE.md) ;;
    *) build "changed outside docs: $f" ;;
  esac
done <<< "$files"

skip "only docs/, playbook/ or CLAUDE.md changed since $base"
