(** Application loop: menus + play-session wiring for Cornell Krillion.

    {2 Ownership}
    - Primary: Ryan (rls494) — terminal + integration
    - Backup: Colin (czt4)

    {2 Status}
    Wires [Terminal] screens to a [Driver.Game_driver]. Currently packs the
    temporary [Driver] implementation.

    {2 Remaining work (by owner)}
    - Ryan: swap [play_with_driver] / [handle_play] to use Karan’s session (or
      an adapter) once it implements [Game_driver]; remove dependence on stub
      pack/match/score inside [Driver].
    - Gavin (done for MS3): Question bank → Default uses [Pack.default];
      Custom asks for a pack file, loads it with [Pack.load_file], prints
      [Pack.error_to_string] on failure and keeps the previous pack. The chosen
      pack is used by every later game until changed.
    - Vinson + Colin: [handle_stats] should render real aggregates from history
      instead of [Driver.placeholder_stats].
    - Karan: timed sessions may require [App] to use an async-aware play loop
      once Lwt timers exist.

    See [docs/FUTURE_WORK.md]. *)

val run : Terminal.io -> unit
(** [run io] runs the interactive menu until Quit or EOF, starting with the
    default pack. *)

val run_with_pack : Terminal.io -> Pack.t -> unit
(** [run_with_pack io p] is [run io], but games use pack [p] until the player
    picks another one from the Question bank menu. *)

val play_with_pack : Terminal.io -> seed:int -> Pack.t -> Terminal.game_results
(** [play_with_pack io ~seed p] plays one game of up to
    [Session.rounds_per_game] questions from [p], prints the results screen and
    returns the results. *)

val play_with_driver :
  Terminal.io ->
  seed:int ->
  (module Driver.Game_driver with type t = 'a) ->
  Terminal.game_results
(** Start a driver session, run the play loop, print results, return them. *)