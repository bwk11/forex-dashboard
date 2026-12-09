# Dashboard data schema (`dashboard/data/*.json`)

All files are written by `build_dashboard_data.py` (schema_version 1). The page fetches them with relative paths. Missing upstream inputs produce empty arrays / `null` fields, never errors. Prices are floats; use `dp` (decimal places) to format them. Times are `"YYYY-MM-DD HH:MM"` UTC (`*_utc`) or `"Wed 09 Dec 14:00"` UK local (`*_uk`). No letter grades and no chance-of-TP figures are ever written.

## meta.json
| field | meaning |
|---|---|
| generated_utc / generated_uk | when the builder last changed any data (kept stable if nothing changed) |
| last_4h_close_utc / _uk | latest scanned 4H close |
| last_scan / shown_scan | scan folder of the latest scan / the one driving the monitor panels (latest *in-session* close) |
| price_data_through_utc | end of the local 1h price data |
| weekly_structure_asof_uk | date of the Sunday structure review |
| sources | `{name: {path, found, detail}}` for every upstream input |
| upstream_features | booleans: `near_misses_csv`, `alexg_called_trades_csv`, `aoi_freshness_upstream`, `scan_summary_json` |
| counts | pairs, valid, near_misses, out_of_session_recent, entries, charts |

## weekly.json
`{source, structure_asof_utc, structure_asof_uk, week_note, freshness_params, priority_pairs[], pairs[], plans[]}`

`pairs[]` (watch-list pairs first, then the rest):
`pair, dp, priority, priority_rank, weekly, daily, h4_sunday, h4_now` (`bullish|bearish|range|null`), `bias` (`bullish|bearish|mixed`), `bias_basis`, `price`, `price_asof_utc`, `sunday_price`, `pip`, `leg_weekly[lo,hi]`, `leg_daily[lo,hi]`, `plan` (plan object or null), `aois[]`.

Bias rule: weekly = daily -> that direction; else daily = 4H -> that direction ("weekly against"); else `mixed`.

`aois[]` (sorted by `score` desc): `tf` (W|D), `lo`, `hi` (body-based zone), `touches`, `width_pips`, `in_leg`, `position` (above|below price), `dist_pips`, `last_respected` (date of the last candle whose BODY touched the zone), `age_days`, `freshness` (0-1), `recent_touches` (touch-candles in the last 26 weeks (W) / 60 days (D)), `score` (0-100).

Freshness: `0.5 ^ (age_days / half_life)`, half-life W = 56 d, D = 21 d (`freshness_params`). Score = `100 x freshness x tf_weight (W 1.0, D 0.85) x strength (0.5 + 0.5 x min(touches,8)/8) x in_leg (1.0, else 0.6)`. If the scanner later supplies `freshness`, `freshness_score`, `last_respected`/`last_touch` or `weighted_score` on a zone in the Sunday `data.json`, those override the computed values.

`plans[]` / `pairs[].plan`: `n, pair, dp, direction, entry, sl, tp, rr, aoi{lo,hi,tf}, risk_pips, reward_pips, spread_pips, chart, basis` (from `results/rescan*/plans.json`).

## monitor.json
`{latest_scan, shown_scan, session_rule, min_rr, categories, valid[], near_misses[], out_of_session[], per_market[], per_market_scan, recent_scans[]}`

* `latest_scan`: `scan, bar_close_utc, bar_close_uk, in_session, run_uk, n_markets, refresh, stale_markets`.
* `shown_scan`: the scan the `valid`/`near_misses` lists come from (most recent in-session close) plus a `note` when it differs from the latest scan.
* **Setup object** (valid / near_misses / out_of_session): `id, pair, dp, direction (LONG|SHORT), timeframe, bar_close_utc, bar_close_uk, aoi{lo,hi,tf,touches}, entry, sl, tp (single TP = scanner tp1), rr, structure_reason, trigger_text, setup, confluences[], W, D, H4, tradable_note, in_session, session_reason, scanner_status, chart, failed[]` and optional `tier_score` (+ `tier_score_field`) when the scanner supplies a tiered score.
* A scanner "valid" row only stays in `valid[]` if it has **no** failed condition; e.g. R:R below `min_rr` moves it to `near_misses[]` with an `rr` failure.
* `failed[]`: `{category, condition, value, threshold, detail?}`. `category` is one of `weekly_bias | daily_aoi | body_close | rr | session | other` (labels in `categories`). The builder derives failures for scanner rows (alignment, no trigger candle, R:R < 2, session) and merges any rows in `forward/near_misses.csv` (grouped per bar close/pair/direction; columns are matched by aliases such as `failed_condition|condition|filter`, `value|actual`, `threshold|required`, `tier|score`).
* `out_of_session[]`: setups from the last 48 h whose 4H close is outside the tradable window (Mon-Thu 06:00/10:00/14:00/18:00 UK). They are never in `valid`/`near_misses`. An upstream `OUT_OF_SESSION` tag / `out_of_session` column is honoured.
* `per_market[]`: `pair, priority, last_closed_uk, w, d, h4, long{text, category, flagged}, short{...}` - the scanner's "why not" text per side, normalised to the same categories. Scanner-flagged sides show `flagged: true` (grades stripped).
* `recent_scans[]`: last 12 scans with `scan, bar_close_*, in_session, n_valid, n_near, run_uk, markets`.

## entries.json
`{entries[], summary, outcome_note, alexg_called_trades}`

`entries[]` (newest first): `id, type (valid|near_miss|out_of_session|plan), pair, dp, direction, timeframe, bar_close_utc, date_uk, entry, sl, tp, rr, aoi{lo,hi}, status, outcome (TP|SL|open|not triggered|expired|unknown), outcome_r, exit_utc, outcome_source (forward_log|manual|simulated), failed[], note, reason, chart, plan (bool), seen_count, last_seen_utc?`

Sources, in priority order: `forward/candidates.csv` (real outcomes), `forward/scan4h_log.csv` (every valid / very_close row; repeated sightings of the same pair/direction/AOI within 48 h are collapsed into `seen_count`), `forward/near_misses.csv` (if present), the weekly plan (`results/rescan*/plans.json`, merged into the matching forward-log trade if one exists), then `dashboard/overrides.json` (manual `status/outcome/outcome_r/note/type` per `id`).

`outcome_source = simulated`: 1h bid-price walk from the signal - entry level must trade, then the first of SL/TP within 7 days, SL first if both are in one bar, no spread. Indicative only. The page lets you exclude simulated outcomes from the stats.

`summary`: `all`, `logged_only` and `by_type.{valid,near_miss,out_of_session,plan}`, each `{count, closed, wins, win_rate (0-1|null), avg_r, total_r}` (closed = TP or SL).

`alexg_called_trades`: `{available, columns[], rows[] (max 300, raw CSV columns), caught}`; `caught = {column, caught, total, rate}` if the CSV has a boolean column such as `caught|matched|scanner_flagged`.

## Charts
`data/charts/*.png` are copies of the scanner charts referenced by the JSON (only referenced ones are kept; stale ones are pruned on each run). Paths in JSON are relative to `data/` (e.g. `charts/scan4h_20261209_1413__charts__EURCHF_LONG_4H.png`). Note: the scanner's own chart images may carry their original title text.
