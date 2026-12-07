# Cornell Krillion — shared future work

Living checklist for **all** owners and agents. Update this file when you finish
a bullet or discover new integration work. Module headers in `lib/` and `bin/`
point here; keep them in sync when ownership changes.

## Ownership map

| Area | Primary | Backup | Status |
| --- | --- | --- | --- |
| Question bank / packs / selection | Gavin (gl568) | Karan | `Pack` used by `Session`; custom packs load from the Question bank menu (MS3); default pack facts checked |
| Answer matching + game history I/O | Vinson (vc377) | Gavin | Not started (exact/alias stub in `Driver`) |
| Crowd rarity scoring + achievements + stats | Colin (czt4) | Vinson | Not started (fixed points + `placeholder_stats`) |
| Game sessions / timed rounds | Karan (km2253) | Ryan | `Session` runs every game; 20-second timed rounds via `Timer` (MS3) |
| Terminal UI + integration | Ryan (rls494) | Colin | WIP — screens + scriptable I/O shipped |

## Cross-cutting integration seam

`Driver.Game_driver` / `Terminal.Session` is the intended boundary between UI and
game logic. `App.play_with_driver` packs any module matching that shape.

When real modules land:

1. Adapt Karan’s session (or a thin adapter) to `Game_driver` / `Session`.
2. Point `App` at that module instead of the temporary `Driver` implementation.
3. Delete or shrink `lib/driver.ml` so it no longer owns pack/match/score logic.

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
- [ ] Replace `Driver.builtin_prompts` as the source of truth (with Karan/Ryan:
      session uses `Pack.select`; points come from Colin’s scoring of
      `answer.count`).
- [x] OUnit: valid packs load; malformed packs rejected; selection is seeded
      (`test/test_pack.ml`, 27 tests).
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

- [ ] Rarity tiers and points from simulated crowd frequencies.
- [ ] Total score / depth and per-answer breakdown for results screen.
- [ ] Achievements unlocked from performance.
- [x] Personal stats (best depth, average, games played) from history
      (`App` uses `Profile.of_history` / `Profile.update`).
- [ ] Replace fixed `points`/`rarity_label` in `Driver` and
      `Driver.placeholder_stats`.
- [ ] OUnit: tier boundaries, depth, achievements, stats on fixed samples.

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
- [x] Replace `Driver` session state / `order_prompts` rotation (`App` plays
      `Session`).
- [x] OUnit: full games with fixed seed and fixed answers
      (`test/test_session.ml`, 25 tests); timed behavior with a scripted
      reader (`test/test_timer.ml`, 16 tests).
- [ ] Use Vinson's fuzzy matcher in `Session.match_answer` once it lands.

### Ryan (rls494) — terminal + integration

- [x] Main menu, prompt, feedback, results, stats/bank scaffolds.
- [x] Scriptable `Terminal.io` and OUnit screen + scripted-game tests.
- [x] Temporary `Driver` so the binary runs before other modules exist.
- [ ] Wire real pack / matcher / scoring / session into `App` (drop stub driver).
- [x] Stats screen backed by real history aggregates (not placeholder).
- [ ] Custom bank flow once Gavin’s importer exists.
- [x] Timed-round UX: the prompt shows the limit; "Time's up!" then Enter to
      continue (`Timer.play`, written by Karan for MS3).
- [ ] Optional: richer TUI later (not required for MVP).

## Shared polish (anyone / after core modules)

- [ ] Persist every completed game immediately after results.
- [ ] Show achievements on results or stats when Colin unlocks them.
- [ ] End-to-end tests that use **real** modules with fixed seed + answers,
      keeping the scripted-`io` pattern from `test/test_terminal.ml`.
- [ ] Announce `.mli` changes in the team chat before merge (team contract).
