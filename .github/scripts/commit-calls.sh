#!/usr/bin/env bash
# Packt die Aufzeichnungen und legt sie auf den Zweig, auf dem der Lauf gestartet wurde.
set -euo pipefail
git config --global --add safe.directory "$PWD"
.github/scripts/pack-calls.sh
git config user.name hhgym-berlin
git config user.email 50577548+hhgym-berlin@users.noreply.github.com
git add tests/replay/calls
git diff --cached --quiet && exit 0
git commit -qm "Aufzeichnungen der Lua-Aufrufe erneuert [skip ci]"
git push origin "HEAD:${GITHUB_REF_NAME}"
