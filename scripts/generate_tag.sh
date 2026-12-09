#!/usr/bin/env bash
set -euo pipefail

# Read the version from the checkout being tagged. The Lua helper writes only
# the version to stdout so the result can be used directly as the remote ref.
version=$(nvim --headless -u NONE -i NONE -l scripts/get_version.lua)
git check-ref-format "refs/tags/$version"
if git show-ref --verify --quiet "refs/tags/$version"; then
    echo "Tag $version already exists."
    exit 0
fi

git push origin "HEAD:refs/tags/$version"
