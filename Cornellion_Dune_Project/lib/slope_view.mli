(** Screens for the bear sliding down Libe Slope: the slope picture, the score
    breakdown, achievement pop-ups, and the profile screen.

    {2 Ownership}
    - Primary: Colin (czt4) — scoring, achievements, and stats
    - Backup: Ryan (rls494) — terminal

    {2 Status}
    Pure string renderers in the same style as [Terminal]: no I/O, ASCII only,
    so output lines up in any terminal and can be checked in tests. Callers
    print them with [Terminal.print_screen].

    See [docs/FUTURE_WORK.md]. *)

val slope_rows : int
(** [slope_rows] is how many steps the slope picture has: 8. *)

val bear_row : depth:int -> max_depth:int -> int
(** [bear_row ~depth ~max_depth] is the step (0 at the top, [slope_rows - 1] at
    the bottom) where the bear is drawn. A depth of 0 or less is the top, and
    [max_depth] or more is the bottom. If [max_depth <= 0] it is the top. *)

val render_slope : depth:int -> max_depth:int -> string
(** [render_slope ~depth ~max_depth] is a picture of the slope from McGraw
    Tower to West Campus with the bear at [bear_row ~depth ~max_depth] and
    [depth] in meters next to it. *)

val render_breakdown : Terminal.game_results -> string
(** [render_breakdown g] counts [g]'s answers in each tier from Ezra down to
    Tourist plus misses, then shows the total score, depth, the game's rating
    from [Scoring.band], and the best answer. *)

val render_popup : ?width:int -> Profile.achievement -> string
(** [render_popup a] is a box announcing that [a] was unlocked, with its name
    and description, pushed right so its right edge is at column [width]
    (default 72). If the box is wider than [width] it starts at column 0. *)

val render_profile : Profile.t -> string
(** [render_profile p] shows [p]'s games played, high score, best and average
    depth, average score, and a checklist of every achievement. *)
