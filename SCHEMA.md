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

## outcomes.json (trade-outcome tracking; built by `build_outcomes_json.py`, called from `build_dashboard_data.py`)
Source: `forward/outcomes.csv` (written by `forward/resolve_outcomes.py`) + `forward/performance_weights.json`. If neither exists the file is simply not written. `generated_utc` only changes when content changes. Signals are **hypothetical** - Ben has not necessarily taken them.

`{schema_version, generated_utc, method{}, data_through_utc, summary{}, near_miss_by_failed_tag[], outcomes[], weights{}}`

* `summary.{all_signals, strict_era, legacy, counted_for_weights, near_misses}` each = `{count, resolved, still_open, invalid, hit_target, stopped_out, expired, win_rate (0-1|null), win_rate_ci95 [lo,hi] (Wilson), avg_r, total_r, open_mark_r}`. `resolved = hit_target + stopped_out + expired`; `win_rate = hit_target / resolved`; `avg_r`/`total_r` use resolved rows only (expired = mark-to-market R); `open_mark_r` = sum of the current mark-to-market R of still-open rows (not in avg/total). `strict_era` = 4H closes on/after 9 Dec 2026 (strict rules), `legacy` = earlier looser-rule flags. `summary.hit_by_week_end` = signals whose target was hit before that week's Friday 21:00 UTC.
* `near_miss_by_failed_tag[]`: `{failed_tag, ...same stats}` for logged near-misses that have entry/SL/TP (tags: weekly bias, daily AOI, 4H body close, 1:2 RR, other...). Not used for weights.
* `outcomes[]` (newest first, one per signal): `id` (= `entries.json` id for forward-log signals; `NM_<PAIR>_<L|S>_<YYYYMMDDHHMM>` for near-misses; `TV_...` for tiered VALID), `source` (`signal|tiered_valid|near_miss`), `pair, dp, direction, bar_close_utc, bar_close_uk, session` (`06|10|14|18|other` = UK hour of the 4H close), `in_session` (Mon-Thu 06/10/14/18 UK), `cohort` (`strict_era|legacy`), `aoi_tf` (`W|D|4H|unknown`), `freshness` (0-1|null), `freshness_bucket` (`fresh>=0.6|mid0.3-0.6|stale<0.3|unknown`), `setup, setup_type` (`break_retest|hs_neck_retest|aoi_rejection`), `aoi{lo,hi}`, `entry, sl, tp, planned_rr`, `status_flag`, `failed_tags[]`, **`outcome`** (`hit_target|stopped_out|expired|still_open|invalid`), **`r`** (R multiple: win = realised RR net of entry spread, loss = -1, expired/open = mark-to-market, null if invalid/not started), `resolved_utc, bars_held, hours_held` (1H bars / hours from the signal close), `hit_by_week_end, same_bar_tie` (TP and SL in one bar -> stopped_out), `data_gap`, `fill_price, exit_price, mark_price`, `window_end_utc`, `counts_for_weights`.
* `weights`: `{generated_utc, method{}, baseline{n,wins,win_rate,avg_r,total_r}, dims[], tables{dim: [row]}}` with dims `aoi_tf, freshness, setup_type, session, pair, direction, aoi_zone`. Row = `{key, n, wins, win_rate, avg_r, total_r, shrunk_avg_r, shrunk_win_rate, weight, confidence}` (`aoi_zone` rows also have `pair, zone_lo, zone_hi`). `weight` is a multiplier, 1.0 = neutral, clipped to 0.85-1.15 and exactly 1.0 while `n < 5`; shrunk with a prior of 20 pseudo-trades at the pooled baseline. Weights only order near-tied flags and annotate them - they never relax a strict rule.

## backtest.json (strict-rules historical backtest) - written by `backtest/strict_backtest.py` (via `backtest/report_strict.py`)
Run: `.venv/bin/python backtest/strict_backtest.py` (~20 s, 7 processes) -> `results/backtest_strict_YYYYMMDD/` (trades.csv, trades_<variant>.csv, backtest.json, backtest_equity.png) and copies `backtest.json` + `backtest_equity.png` into `dashboard/data/`. Nothing in the live scanner is modified.
Top level keys (all optional for the UI - check before use):
- `generated_utc`, `disclaimer`, `rules` (one-line rule text), `period` `{trade_start, data_end, weeks, markets, data_source, warmup}`, `costs` `{spread, sl_tp_same_bar, expiry, position_limit, risk}`.
- `summary` = stats of the base variant; `variants` = `{base, tp_2r, aoi35, aoi35_tp_2r, with_bounce, with_bounce_2r, base_max3_open}`, each with a `label`. Every stats object: `trades, trades_per_week, win_rate (R>0 incl. profitable expiries, 0-1), tp_hit_rate (0-1), avg_rr_winners, avg_planned_rr, avg_r_per_trade (= expectancy_r), expectancy_ci95 [lo,hi] (bootstrap), profit_factor, total_r, max_dd_r, max_dd_pct_1pct_risk (realised, compounding 1%/trade), final_equity_x, longest_losing_streak, tp_hits, sl_hits, expired, avg_bars_held, avg_risk_pips`.
- `monte_carlo_drawdown_pct` `{median, p95, p99}` (trade order reshuffled 5000x, 1% risk); `half_period_split` `{"2017-2021": {...}, "2022-2026": {...}}`.
- `breakdowns` `{by_pair, by_session ("06:00 UK"...), by_setup (BR / HS), by_year, by_direction, by_aoi_tf, by_trigger, by_weekday}`; each maps label -> `{trades, win_rate, avg_r_per_trade, total_r, profit_factor, avg_rr_winners}`.
- `funnel` `{base|w35|bounce: {session_bars, trend_ok, candle_at_aoi, break_retest, sl_ok, signal}}` (counts of session-close x direction checks reaching each stage).
- `random_timing_control` `{n, expectancy_r, win_rate, note}`: same pair/direction/risk/RR but random timing - what costs + geometry alone give.
- `alexg_catch` `{evaluated, caught_in_session, caught_any_time, catch_rate, catch_rate_incl_out_of_session, window, why_missed{reason: count}, rows[{call_id, pair, direction, date_utc, best_stage, any_signal, in_session_signal, signal_time, setup}]}`.
- `lookahead_audit` `{sampled, reproduced, mismatches[]}`: signals rebuilt from data truncated at their own close.
- `equity_curve` `[{t (UTC "YYYY-MM-DD HH:MM"), equity (start 1.0, realised, 1% compounding), cum_r}]` (<= ~700 points, at trade exits) and `equity_png` = file name inside `data/` (`backtest_equity.png`).
- `caveats` list of strings (show them next to the numbers).

## watchlist.json (two-pile watchlist; built by `forward/build_watchlist.py`, called from `build_dashboard_data.py` inside try/except)
Pile 1 = strict VALID setups of the **latest scan** (real trade candidates). Pile 2 = setups of the latest scan that fail **exactly one** strict rule (tracked forward, **not traded**). Hypothetical signals only; research / alert, not financial advice. Pile-1 rules and `tiered.py` thresholds are never changed by this file. `generated_utc` only changes when content changes.

`{schema_version, generated_utc, note, scan{scan, close_utc, close_uk, in_session}, rules{pile1, pile2}, pile1[], pile2[], categories[], ranking[], pile1_baseline{}, promotion{}, tracking{}, pile2_open[], pile2_recent[], disclaimer}`

* **Item** (`pile1[]`, `pile2[]`; same shape as a monitor setup so the page reuses its card): `id, pair, dp, direction (LONG|SHORT), timeframe, scan_close_utc, scan_close_uk, bar_close_utc, bar_close_uk, scan, in_session, aoi{lo,hi,tf,touches}, entry, sl, tp (single TP), rr, risk_pips, trigger, setup, tp_note, ema_label, news_label, labels{EMA,news}, chart_src (repo-relative scanner chart, not copied to data/charts), status`. Pile 2 items add `failed[]` (one object `{category, tag, condition, value, threshold}`; `category` is one of `weekly_bias|daily_aoi|body_close|rr|session|other`), `failed_rule` (the tag) and optionally `outcome_so_far{outcome, r}` once the item has been resolved.
* **Failed-rule tags (pile-2 categories)**: `weekly bias` (trend: < 2 of W/D/4H with the trade), `daily AOI` (AOI not in current leg / stale / opposing AOI < 1R), `4H body close` (no engulfing/rejection), `1:2 RR` (R:R < 2 from the entry), `session window` (a tiered OUT_OF_SESSION whose other strict rules all pass), `other` (SL > 3 ATR). EMA and news are labels only and never count as the failed rule.
* `ranking[]` (one row per category, sorted by avg R then win rate; `rank`): `category, n (= resolved), tracked, resolved (hit_target + stopped_out + expired), wins (hit_target), losses (stopped_out), expired, open (still_open), invalid, win_rate (0-1|null), wilson_lo, wilson_hi (95%), avg_r, total_r, avg_win_rr, breakeven_win_rate (= 1/(1+avg_win_rr)), info{description}, independent{...same stats on independent trades only}, checks{enough_trades, wilson_lo_above_breakeven, avg_r_positive}, checks_independent{...}, promotion_candidate (bool), ranks{by_avg_r, by_win_rate_lower_bound}`. `invalid` rows (SL/TP on the wrong side of the real fill, e.g. TP already inside the spread) are excluded from every statistic.
* `independent`: repeat sightings of the same pair/direction/failed rule on an overlapping zone (>= 50% of the narrower zone) within 48 h of the previous sighting are collapsed to one, so one idea is not counted several times.
* `pile1_baseline`: same stats for strict-VALID items (live + as-of replay) since 9 Nov, for comparison.
* `promotion{criteria, candidates[] (names), newly_flagged[] (names), already_notified[], min_resolved}`.
* `tracking{since, items, resolved, open, data_through_utc, history_file, outcomes_file, repeat_rule}`; `pile2_open[]` / `pile2_recent[]` (80 newest) rows: `id, pair, dp, direction, bar_close_utc, failed_rule, aoi_tf, entry, sl, tp, planned_rr, outcome (hit_target|stopped_out|expired|still_open|invalid), r, resolved_utc, independent, source (live|replay)`.

### Pile-2 tracking files (all under `forward/`)
* `pile2_history.csv` (+ `pile2_history_closes.txt`): as-of replay of `tiered.scan_pair()` over every 4H close Mon 02:00 - Fri 18:00 UK since 9 Nov (closed candles only -> no look-ahead), written by `forward/backfill_pile2.py` (idempotent; rerun it only to extend the range). `near_misses.csv` only starts on 9 Dec, so this supplies the earlier history; live rows (`near_misses.csv`, `results/scan4h_*/summary.json` tiered) win over replay rows for the same close/pair/direction.
* `pile2_outcomes.csv`: one row per tracked item (`pile` 1 or 2) with `outcome`, `r_multiple` etc. from `resolve_outcomes.resolve_one()` (market fill at the 4H close, ask-side shorts, same-bar tie = stopped_out, 10-trading-day expiry; finished rows are frozen).
* `promotion_candidates.json`: `{generated_utc, criteria, candidates[] (full ranking rows), candidate_names[], newly_flagged[] (full rows), newly_flagged_names[], already_notified[], categories[]}`.
* `promotion_state.json`: `{notified{category: utc}, last_commit_utc}`; only written by `build_watchlist.py --commit`.

**Promotion rule**: category is a candidate when resolved >= 20 AND Wilson-95% lower bound of win rate > 1/(1+avg winning R) AND avg R > 0 (checked on all tracked trades **and** on independent trades). **newly_flagged** = candidates not yet in `promotion_state.json.notified`. The 4H routine runs with `--commit` (records them as notified, so each category fires once); the dashboard publish hook runs without `--commit` and never touches the state. A flag is a suggestion for Ben only; nothing is promoted automatically.

## optimization.json (rule-variant optimisation backtest, research only) - written by `backtest/optimize_report.py write` (engine `backtest/optimize_variants.py`, which reuses GB-16's `backtest/strict_backtest.py`)
Static research output (not rebuilt by `build_dashboard_data.py`; copied as-is by `publish_pages.sh`). Rendered by `renderVariants()` in the hidden `#variants` section.
`{schema_version, title, generated_uk, window{start_utc, data_end_uk, label}, robustness_window, engine, execution, win_definition, baseline, top_variants[], top_why{variant: text}, variants[], window_trades{variant: [..]}, caveats[], note}`

`variants[]` (one per variant; window = 9 Nov 2026 to data end, `*_9y` = 1 Jan 2017 to data end, same engine/costs):
| field | meaning |
|---|---|
| variant, description | id (A0 baseline, B* one rule relaxed, C* touches, D* SL buffer, E* confirmation, K* combinations, P0 engine parity) and plain text |
| top, baseline | booleans (top = listed in `top_variants`) |
| trades, wins, losses, expired, open | closed trades in the window (wins = TP first, losses = SL, expired = 60-bar expiry, non-win); `open` = still running, excluded from totals |
| win_rate, win_rate_ci95[lo,hi] | % of closed trades hitting TP; Wilson 95% interval |
| avg_r, total_r, max_dd_r, longest_losing_streak | per closed trade / sum / peak-to-trough of cumulative R (by exit time) / consecutive R<=0 |
| open_mtm_r | mark-to-market R of open trades (reported separately) |
| trades_9y, win_rate_9y, win_rate_ci95_9y, avg_r_9y, avg_r_ci95_9y (bootstrap), total_r_9y, max_dd_r_9y, longest_losing_streak_9y | same metrics over 2017-2026 (robustness) |
| beats_baseline_window, beats_baseline_9y | higher win rate AND higher total R than A0 in that window |
| years_beating_baseline_9y | calendar years (of 10) where the variant's total R beat A0's |

`top_variants` = variants beating A0 on BOTH win rate and total R in the window, ranked by also beating it over 2017-2026, then 9y avg R (max 3). `window_trades` = closed/open trades in the window for A0 and the top variants: `pair, direction, entry_uk, aoi_tf, setup (BR|HS), trigger (ENGULF|PIN|ENGULF2), outcome (TP|SL|EXPIRED|OPEN), R, rr_plan, risk_pips`. No grades or chance-of-TP figures.


## board.json (4H Board; built by `build_board.py`, called at the end of `build_dashboard_data.py` inside try/except) - added 9 Dec 2026
Display only. Reads the latest `results/scan4h_*/summary.json` (its `tiered` block, the same strict classification the two-pile watchlist uses) and `data/watchlist.json` ranking. It never changes scanner, tiered, resolve or watchlist logic.

`{schema_version, generated_utc, latest_scan{scan, close_utc, close_uk, run_uk, in_session, n_markets, forced}, next_scan{close_uk, close_utc}, legend, source (tiered|legacy), reset{cutoff_uk, cutoff_utc, file}, sections{ready[], near_miss[], missed[], clean{pairs[], n_scanned, n_markets, coverage, rule}}, pile2_ranking[], promotion{candidates[]}, empty_text{}, disclaimer}`

* **Row** (ready / near_miss / missed): `pair, dp, direction (LONG|SHORT), side (Buy|Sell), bar_close_utc, bar_close_uk, scan, in_session, aoi{lo,hi,tf,touches}, entry, sl, tp, rr, trigger, reason (one line: trend + trigger), labels{EMA,news}, tiered_category, n_failed, chart?`. Near-miss rows add `failed[]` and `missing` (pill text "Missing: ..."). Missed rows add `what_happened` (e.g. "stopped out", "price ran to TP", "moved 40 pips in favour", from 1h bid data after the signal close) and `result_r`. `lots` is only present if the data supplies lots (currently not supplied).
* **ready** = tiered `VALID` with no failed strict rule (pile 1). **near_miss** = tiered `NEAR_MISS`/`OUT_OF_SESSION` failing exactly one strict rule (pile 2; EMA/news are labels only). Scans without a tiered block fall back to legacy `valid` rows (`source: legacy`).
* **missed** = strict VALID on an earlier close within 24 h / the last 6 closes before the latest close, not still valid on the latest close, and not before the reset cutoff.
* **clean** = markets in `per_market.csv` whose buy and sell sides are both "counter-trend" or "no AOI retested", excluding pairs listed above.
* **next_scan** = next weekday 4H close in 02/06/10/14/18/22 UK after the latest close.
* `dashboard/reset_cutoff.txt` (optional, `YYYY-MM-DD HH:MM` UK): closes before it never feed the board. Delete the file to undo.
* `dashboard/board_scan.txt` (optional): a scan folder name to build the board from instead of the latest (layout checks only).

## Week tab display extras (weekly.json)
`pairs[].top_aois[]`: up to two display-only picks `{role (primary|secondary), tf, lo, hi, touches, position, dist_pips, score, freshness, last_respected, in_trend_direction, reason}`. Rule in `top_aois_rule`: AOIs on the pullback side of the bias (below price if bullish, above if bearish; price-inside counts), nearest to price first, then inside the current leg, then higher freshness-weighted score; zones overlapping an earlier pick by more than 50% are skipped. The remaining AOIs are shown under "More AOIs (n)". The underlying AOI list is unchanged. Gold distances in the reason line are shown in points.

## my_trades.json (History tab, "My Trades")
`{schema_version, trades[]}`. Created empty (`"trades": []`) if missing; the builder never overwrites it. Each trade (added by hand later): `pair, direction (LONG|SHORT), opened_uk, entry, sl, tp, lots_105, lots_200, outcome (open|TP|SL|closed_early), exit, r, notes`.

## Signal History label
`entries.json.signal_history_label` = "Signal History — detected, not traded" (display label for the old entries log).
