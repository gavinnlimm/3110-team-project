(** Application loop: menus + play-session wiring for Cornell Krillion.

    {2 Ownership}
    - Primary: Ryan (rls494) — terminal + integration
    - Backup: Colin (czt4)

    {2 Status}
    Wires [Terminal] screens to [Session] via [play_with_pack]. Optional
    [~reader] uses [Timer.play] for timed rounds; optional [~history] loads and
    appends [History] for personal stats through [Profile].

    See [docs/FUTURE_WORK.md]. *)

val run : ?history:string -> ?reader:Timer.reader -> Terminal.io -> unit
(** [run ?history ?reader io] runs the interactive menu until Quit or EOF,
    starting with the default pack. With [~history:path], statistics start
    from the games saved in [path] and every finished game is appended to it;
    without it, statistics cover only this run and nothing is written. With
    [~reader:r], every game's answers are read by [r] (see [Timer]); without
    it, answers are read untimed with [io.read_line]. *)

val run_with_pack :
  ?history:string -> ?reader:Timer.reader -> Terminal.io -> Pack.t -> unit
(** [run_with_pack ?history ?reader io p] is [run ?history ?reader io], but
    games use pack [p] until the player picks another one from the Question
    bank menu. *)

val play_with_pack :
  ?reader:Timer.reader ->
  Terminal.io ->
  seed:int ->
  Pack.t ->
  Terminal.game_results
(** [play_with_pack ?reader io ~seed p] plays one game of up to
    [Session.rounds_per_game] questions from [p] (timed by [Timer.play] when
    [reader] is given), prints the results screen, the bear's depth on the
    slope, and the score breakdown, and returns the results. *)
