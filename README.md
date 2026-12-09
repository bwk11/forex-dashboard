# FX dashboard (static, no build step)

One self-contained page (`index.html`, inline CSS/JS, no CDN) that renders JSON from `./data/`:
Sunday weekly analysis, live 4H monitor (valid / near-misses / out-of-session), and the entries log.
Data format: see [SCHEMA.md](SCHEMA.md). Footer: *Alert/research only — not financial advice*.

## Update the data
```bash
cd /workspace/fxscanner
.venv/bin/python dashboard/build_dashboard_data.py
```
Safe to run after every scan (idempotent). It only reads the scanner outputs and writes `dashboard/data/*.json` and `dashboard/data/charts/`.
Manual status/outcome notes for entries go in `dashboard/overrides.json`.

## View locally
`fetch()` does not work from `file://`, so serve the folder:
```bash
cd /workspace/fxscanner/dashboard
python3 -m http.server 8000      # then open http://localhost:8000
```

## Host free on GitHub Pages
1. Create a new GitHub repo (e.g. `fx-dashboard`).
2. Copy the **contents** of the `dashboard/` folder into the repo root (`index.html`, `data/`, optionally the docs). Skip `screenshots/` and `build_dashboard_data.py` if you like.
3. Commit and push to `main`.
4. Repo → **Settings → Pages → Build and deployment → Source: Deploy from a branch**, branch `main`, folder `/ (root)` → Save. The site appears at `https://<user>.github.io/<repo>/` after a minute.
5. **To update:** re-run the builder, then in the repo copy the refreshed `data/` folder and `git add -A && git commit -m "update" && git push`. Pages redeploys in about a minute.

## Privacy
* A **public** repo (and anything on GitHub Pages from a free public repo) exposes everything in it: your pairs, levels, plans and outcomes are readable by anyone with the URL or repo link.
* **Private repos** can only publish via GitHub Pages on a paid plan (Pro/Team/Enterprise). On those plans the site itself is still public unless you are on Enterprise Cloud with access control. On the free plan, keep the repo private and just view the dashboard locally, or use a public repo only if you are comfortable sharing the data.
* The page contains no logins or keys. Nothing here places trades.

_Nothing has been deployed or pushed; these are local files only._
