#!/bin/bash
# Fails if the version isn't the same everywhere. Bump all of these together:
#   bin/claude-profiles, pyproject.toml, python/claude_profiles/__init__.py,
#   package.json, js/index.js, Formula/claude-profiles.rb (url tag)
set -euo pipefail
cd "$(dirname "$0")/.."
v=$(sed -n 's/^VERSION="\(.*\)"/\1/p' bin/claude-profiles)
status=0
expect() {
  if [ "$2" != "$v" ]; then echo "FAIL $1 has '$2', bin/claude-profiles has '$v'"; status=1; else echo "ok   $1 $2"; fi
}
expect pyproject.toml "$(sed -n 's/^version = "\(.*\)"/\1/p' pyproject.toml)"
expect python/claude_profiles/__init__.py "$(sed -n 's/^__version__ = "\(.*\)"/\1/p' python/claude_profiles/__init__.py)"
expect package.json "$(sed -n 's/^  "version": "\(.*\)",/\1/p' package.json)"
expect js/index.js "$(sed -n "s/^const VERSION = '\(.*\)';/\1/p" js/index.js)"
expect Formula/claude-profiles.rb "$(sed -n 's|.*/tags/v\(.*\)\.tar\.gz"|\1|p' Formula/claude-profiles.rb)"
exit $status
