#!/usr/bin/env bash
set -euo pipefail

version=$(nvim --headless -u NONE -i NONE -l scripts/get_version.lua)
git check-ref-format "refs/tags/$version"
if git show-ref --verify --quiet "refs/tags/$version"; then
    echo "Tag $version already exists."
    exit 0
fi

git push origin "HEAD:refs/tags/$version"
