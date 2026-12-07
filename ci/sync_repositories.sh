#!/bin/sh
set -eu

# Run in an isolated bare repository with the github and gitverse remotes.
# Fetch into separate namespaces so a mismatch never overwrites a local ref.
for remote in github gitverse; do
    git fetch --no-tags --prune "$remote" \
        "+refs/heads/*:refs/sync/$remote/heads/*" \
        "+refs/tags/*:refs/sync/$remote/tags/*"
done

refs=$(git for-each-ref --format='%(refname)' refs/sync/ |
    sed -e 's|^refs/sync/github/|refs/|' -e 's|^refs/sync/gitverse/|refs/|' |
    sort -u)
conflicts=0
for ref in $refs; do
    github_ref="refs/sync/github/${ref#refs/}"
    gitverse_ref="refs/sync/gitverse/${ref#refs/}"
    github_id=$(git rev-parse --verify "$github_ref" 2>/dev/null || true)
    gitverse_id=$(git rev-parse --verify "$gitverse_ref" 2>/dev/null || true)
    if [ "$github_id" = "$gitverse_id" ]; then
        continue
    fi

    if [ -z "$github_id" ] || { [ -n "$gitverse_id" ] &&
        [ "${ref#refs/heads/}" != "$ref" ] &&
        git merge-base --is-ancestor "$github_id" "$gitverse_id"; }; then
        source=gitverse
        target=github
        source_ref=$gitverse_ref
    elif [ -z "$gitverse_id" ] || { [ "${ref#refs/heads/}" != "$ref" ] &&
        git merge-base --is-ancestor "$gitverse_id" "$github_id"; }; then
        source=github
        target=gitverse
        source_ref=$github_ref
    else
        printf 'Divergent ref %s. Merge the branches or reconcile the tag before syncing.\n' "$ref" >&2
        conflicts=1
        continue
    fi

    git lfs fetch --all "$source" "$source_ref"
    git lfs push --all "$target" "$source_ref"
    GIT_LFS_SKIP_PUSH=1 git push "$target" "$source_ref:$ref"
done
exit "$conflicts"
