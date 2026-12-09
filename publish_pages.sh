#!/usr/bin/env bash
# Rebuild dashboard data and push to GitHub Pages (bwk11/forex-dashboard)
set -euo pipefail
SRC=/workspace/fxscanner/dashboard
DST=/workspace/ghpages-deploy
cd /workspace/fxscanner
.venv/bin/python dashboard/build_dashboard_data.py >/dev/null
if [ ! -d "$DST/.git" ]; then rm -rf "$DST"; gh repo clone bwk11/forex-dashboard "$DST" -- -q; fi
cd "$DST"
git pull -q --rebase || true
find "$DST" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
(cd "$SRC" && tar --exclude=./screenshots --exclude='*.py' --exclude='*.bak_*' --exclude='__pycache__' -cf - .) | (cd "$DST" && tar xf -)
touch .nojekyll
git add -A
if git diff --cached --quiet; then echo "PAGES: no changes"; exit 0; fi
git -c user.name=bwk11 -c user.email=bwk11@users.noreply.github.com commit -qm "Dashboard refresh $(date '+%Y-%m-%d %H:%M %Z')"
git push -q
echo "PAGES: pushed $(git rev-parse --short HEAD)"
