#!/usr/bin/env bash
# Creates the backdated release tags from CHANGELOG.md, each dated to the commit it sits on.
# Safe to re-run: tags that already exist are skipped. Needs tag-push rights.
#   scripts/backfill-tags.sh            create tags locally
#   scripts/backfill-tags.sh --push     also push them (and the floating v1) and create GitHub Releases
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
git fetch -q origin main --tags
RELEASES="v0.1.0:7bde8e1 v0.2.0:7e57868 v0.3.0:40cefb2 v0.4.0:3c30cc5 v0.5.0:c214d4d v0.5.1:ad807c4
v0.6.0:ec2f8de v0.6.1:e6e9d8e v0.7.0:9521867 v0.7.1:c002cd8 v1.0.0:9741d50"
for r in $RELEASES; do
  tag=${r%%:*}; sha=${r##*:}
  git rev-parse -q --verify "refs/tags/$tag" >/dev/null && { echo "skip $tag"; continue; }
  d=$(git log -1 --format=%aI "$sha")
  GIT_COMMITTER_DATE="$d" git tag -a "$tag" "$sha" -m "$tag"
  echo "tagged $tag at $sha ($d)"
done
git tag -fa v1 "$(git rev-parse v1.0.0^{commit})" -m "v1" >/dev/null   # floating major
if [ "${1:-}" = "--push" ]; then
  git push origin $(for r in $RELEASES; do echo "${r%%:*}"; done)
  git push -f origin v1
  for r in $RELEASES; do
    tag=${r%%:*}
    # notes: the tag's section of CHANGELOG.md
    notes=$(awk -v t="${tag#v}" '$0 ~ "^## \\["t"\\]"{f=1;next} /^## \[/{f=0} f' CHANGELOG.md)
    gh release view "$tag" >/dev/null 2>&1 || gh release create "$tag" --title "$tag" --notes "$notes" $([ "$tag" = v1.0.0 ] && echo --latest)
  done
fi
