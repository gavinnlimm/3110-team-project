# Cornell Krillion — shared future work

Living checklist for **all** owners and agents. Update this file when you finish
a bullet or discover new integration work. Module headers in `lib/` and `bin/`
point here; keep them in sync when ownership changes.

## Ownership map

| Area | Primary | Backup | Status |
| --- | --- | --- | --- |
| Question bank / packs / selection | Gavin (gl568) | Karan | `Pack` used by `Session`; custom packs load from the Question bank menu (MS3); default pack facts checked |
| Answer matching + game history I/O | Vinson (vc377) | Gavin | Fuzzy matcher (`Matcher.find_question_answer`) used by `Session`; `History` saves every game |
| Crowd rarity scoring + achievements + stats | Colin (czt4) | Vinson | Frequency scoring + `Profile` wired through `Session` / `App` |
| Game sessions / timed rounds | Karan (km2253) | Ryan | `Session` runs every game; 20-second timed rounds via `Timer` (MS3) |
| Terminal UI + integration | Ryan (rls494) | Colin | Done — screens + `App.play_with_pack` on Session/History/Timer |

## Cross-cutting integration seam

`Terminal.Session` / `Session.Game_driver` is the boundary between UI and game
logic. `App.play_with_pack` starts a `Session` and runs either
`Terminal.run_play_session` (untimed) or `Timer.play` (timed).

## By owner

### Gavin (gl568) — question bank

- [x] Define pack file format and ship the default Cornell prompt bucket
      (`docs/PACK_FORMAT.md`, `data/default_pack.txt`, 6 questions).
- [x] Implement pack loader/parser with clear errors for malformed files
      (`lib/pack.mli`: `of_string`, `load_file`, `default`).
- [x] Seeded prompt selection with no repeats within a game (`Pack.select`).
- [x] Custom question import for the terminal “Question bank” → Custom path
      (`App.handle_bank` calls `Pack.load_file`, shows `Pack.error_to_string`
      on failure and keeps the previous pack; example file
      `data/example_custom_pack.txt`; tests in `test/test_bank.ml`).
- [x] Check default pack names against Cornell's official pages (Dec 2026).
- [x] Gem answers: `answer: Name | count | nicknames | gem` (one per
      question), passed to Colin's `Scoring` by `Session`; one gem per default
      question (`test/test_pack.ml`, `test/test_stats.ml`).
- [ ] More default questions (the default pack has 6, so a game is at most
      6 rounds).
- [x] Session uses `Pack.select`; points come from Colin’s scoring of
      `answer.count` (stub Driver retired).
- [x] OUnit: valid packs load; malformed packs rejected; selection is seeded
      (`test/test_pack.ml`).
- [x] Personal statistics: `History` saves every finished game (default
      `~/.cornellion_history`, or `$CORNELLION_HISTORY`); `App` rebuilds
      Colin's `Profile` from it, announces new achievements, and the
      Statistics screen shows real numbers (`test/test_stats.ml`). Written by
      Gavin; Vinson (history owner) and Colin (Profile owner) to review.

### Vinson (vc377) — matcher + history

- [x] Normalize typed input; nickname lookup.
- [x] Integrate answer validation and return into game driver.
- [x] Save completed games to a history file (`lib/history.ml`, written by
      Gavin for personal stats; please review the format).
- [x] Implement fuzzy matching with optimal string alignment.
- [x] Integrate fuzzy matching into Session.
- [x] OUnit: edit distance, typo tolerance, false positives,
      ambiguous matches, numeric protection, custom packs, and
      fuzzy answer scoring (`test/test_matcher.ml`,
      `test/test_session.ml`).
- [x] OUnit: history round-trip (`test/test_stats.ml`).

### Colin (czt4) — scoring + achievements + stats

- [x] Rarity tiers and points from simulated crowd frequencies.
- [x] Total score / depth and per-answer breakdown for results screen.
- [x] Achievements unlocked from performance.
- [x] Personal stats (best depth, average, games played) from history
      (`App` uses `Profile.of_history` / `Profile.update`).
- [x] Live path no longer uses fixed Driver points / `placeholder_stats`
      (demo helpers may still exist in `Scoring` / `Pack` for older tests).
- [x] OUnit: tier boundaries, depth, achievements, stats on fixed samples
      (`test/test_scoring.ml`).

### Karan (km2253) — game sessions

- [x] Session engine: seed → prompts, submit → match/score, track rounds/depth
      (`lib/session.ml`, MS2).
- [x] End-of-game summary consumed by `Terminal.render_results`.
- [x] Timed rounds: 20 seconds per round; no answer, or an answer after the
      limit, scores 0 and the game moves on (`Session.time_out`,
      `Session.submit_timed`, `lib/timer.ml`). Uses `Unix.select` instead of
      the Lwt we planned at MS2: it only waits on one input and needs no extra
      package. Only timed when stdin is a terminal, so piped/scripted games
      are unchanged.
- [x] Replace stub session / `order_prompts` rotation (`App` plays `Session`).
- [x] OUnit: full games with fixed seed and fixed answers
      (`test/test_session.ml`); timed behavior with a scripted reader
      (`test/test_timer.ml`).
- [ ] Use Vinson's fuzzy matcher in `Session.match_answer` once it lands.

### Ryan (rls494) — terminal + integration

- [x] Main menu, prompt, feedback, results, stats/bank scaffolds.
- [x] Scriptable `Terminal.io` and OUnit screen + scripted-game tests.
- [x] Temporary Driver retired; `App` uses `Session` / `Timer` only.
- [x] Driver-era leftovers removed (`Pack.builtin_prompts` / `prompt_entry`,
      `Matcher.find_answer`, `Scoring.score` / `placeholder_stats`).
- [x] Wire real pack / matcher / scoring / session into `App`.
- [x] Stats screen backed by real history aggregates (not placeholder).
- [x] Custom bank flow (`Pack.load_file` via Question bank menu).
- [x] Timed-round UX: the prompt shows the limit; "Time's up!" then Enter to
      continue (`Timer.play`, written by Karan for MS3).
- [ ] Optional: richer TUI later (not required for MVP).

## Shared polish (anyone / after core modules)

- [x] Persist every completed game immediately after results (`History.append`
      in `App.record`).
- [x] Announce achievements after a game; stats via `Profile.to_stats_view`.
- [x] End-to-end tests that use **real** modules with fixed seed + answers
      (`test/test_terminal.ml`, `test/test_session.ml`, `test/test_stats.ml`).
- [ ] Announce `.mli` changes in the team chat before merge (team contract).
