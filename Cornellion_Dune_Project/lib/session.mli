(** Game sessions for Cornell Krillion: one game from the first prompt to the
    results screen.

    {2 Ownership}
    - Primary: Karan (km2253) — game sessions
    - Backup: Ryan (rls494)

    {2 Status}
    Implements [Game_driver], so [App.play_with_pack] / [Terminal.run_play_session]
    can drive real games. A game draws its questions with [Pack.select], matches
    each typed answer against the question's names and nicknames using
    [Matcher]'s normalization, scores accepted answers with
    [Scoring.rate_prompt], and records every round for the results screen and
    [Profile]. MS3 adds the time limit: [time_out] and [submit_timed] decide
    what a round is worth when time runs out, and [Timer] does the waiting.
    Tested in [test/test_session.ml] and [test/test_timer.ml].
    

    {2 Rules}
    - A game has [min rounds (Pack.size pack)] rounds, asked in the order
      [Pack.select ~seed] gives, with no question repeated.
    - Every submission ends the current round. A valid answer earns its rarity
      tier's points; an invalid or empty answer earns 0.
    - In a timed game each round allows [time_limit] seconds. An answer given at
      exactly the limit still counts; a later answer, or none at all, earns 0
      and is recorded as [timeout_text].
    - [results] reports [total_depth] in meters, [Scoring.depth] of the rounds
      played (total points * [Scoring.meters_per_point]), the same unit that
      [Profile] uses for best depth.

    See [docs/FUTURE_WORK.md]. *)

(** Shared shape used by [App] and [Terminal.run_play_session]. *)
module type Game_driver = sig
  type t

  val start : seed:int -> t
  val current_prompt : t -> Terminal.prompt_view option
  val submit : t -> string -> Terminal.feedback_view * t
  val results : t -> Terminal.game_results
end

include Game_driver
(** [start ~seed] begins a game of [rounds_per_game] rounds from the default
    pack. [current_prompt s] is the prompt to answer now, or [None] once the
    game is over. [submit s typed] scores [typed] for the current prompt and
    moves to the next one; after the game is over it changes nothing and returns
    rejected feedback. [results s] summarizes the rounds played so far, oldest
    first. *)

val rounds_per_game : int
(** [rounds_per_game] is how many questions [start] asks: 5. *)

val start_with : seed:int -> rounds:int -> Pack.t -> t
(** [start_with ~seed ~rounds pack] begins a game of [min rounds (Pack.size
    pack)] questions from [pack]. Used by tests and custom packs.
    Raises [Invalid_argument] if [rounds < 0]. *)

val is_over : t -> bool
(** [is_over s] is whether every question in [s] has been answered. *)

val match_answer : Pack.question -> string -> Pack.answer option
(** [match_answer q typed] returns the unique best matching answer of [q] using
    [Matcher.find_question_answer].

    Exact normalized matches take priority over fuzzy matches. Returns [None] if
    the input is empty, no eligible match exists, or multiple distinct answers
    are equally good matches. *)

val score : Pack.question -> Pack.answer -> Scoring.scored_answer
(** [score q a] is [a]'s rarity tier and points, rated against the counts of all
    of [q]'s answers. Requires: [a] is one of [q]'s answers. *)

(** {1 Time limit} *)

val time_limit : float
(** [time_limit] is how many seconds the player has to answer each round in a
    timed game: 20. *)

val timeout_text : string
(** [timeout_text] is what a round records as typed when its time ran out:
    ["(time ran out)"]. *)

val in_time : float -> bool
(** [in_time elapsed] is whether an answer given [elapsed] seconds after its
    prompt appeared still counts, i.e. [elapsed <= time_limit]. *)

val time_out : t -> Terminal.feedback_view * t
(** [time_out s] ends the current round with no answer: it scores 0, records
    [timeout_text] as typed, and moves to the next question. After the game is
    over it changes nothing and returns rejected feedback. *)

val submit_timed : t -> elapsed:float -> string -> Terminal.feedback_view * t
(** [submit_timed s ~elapsed typed] is [submit s typed] if [in_time elapsed],
    and [time_out s] otherwise. *)
