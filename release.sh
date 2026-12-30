#!/bin/bash
# A release: ./release.sh v1.2.3, on the commit to release, once ./test.sh has passed on a Mac and on Linux.
# It runs ./test.sh, tags this commit and pushes the tag. Then it checks what a newcomer gets: a new project from nothing, by the README's own commands, and the garden judged by it.
# For a tag that is out already it does only that last check.
set -euo pipefail
cd "$(dirname "$0")"
tag=${1:?which version, as v1.2.3}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
sed -n '/^## Add it to your project/,/^```$/p' README.md | sed -n '/^```sh$/,/^```$/p' | grep -v '^```' >"$work/steps.sh"
grep -q "dialysis@$tag " "$work/steps.sh" || { echo "release.sh: the README doesn't say how to add $tag" >&2; exit 1; }

if ! git ls-remote --exit-code origin "refs/tags/$tag" >/dev/null; then
    git fetch -q origin main
    [ -z "$(git status --porcelain)" ] && [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "release.sh: this isn't main as it is on GitHub, without changes" >&2; exit 1; }
    ./test.sh
    git tag "$tag"; git push -q origin "refs/tags/$tag"
fi

here=$PWD
mkdir "$work/new"; cp -r example/garden "$work/new/app"; cd "$work/new"
set -x
. "$work/steps.sh"
blood build -o ../app-rules
cd ..
for rule in clock colour layer; do ./app-rules app --today rules/today.tsv --begin $rule; done
./app-rules app --today rules/today.tsv
{ set +x; } 2>/dev/null
echo "all is well: $tag works for a newcomer"
