(** Timed rounds for Cornell Krillion: waiting for an answer with a time limit,
    and playing a whole game that way.

    {2 Ownership}
    - Primary: Karan (km2253) — game sessions
    - Backup: Ryan (rls494)

    {2 Status}
    MS3. [Session] decides what a late or missing answer is worth; this module
    only waits for input and prints what happened. Waiting is behind the
    [reader] record, so tests replace the clock and the keyboard with a fixed
    list of replies. The real terminal reader uses [Unix.select] on standard
    input, so a round ends when its time runs out even if the player never
    presses Enter. We planned Lwt at MS2, but the timer only ever waits on one
    input at a time, and [Unix] ships with OCaml, so nobody has to install an
    extra package.

    {2 When rounds are timed}
    - Standard input is a terminal (not Windows): fully timed. The prompt shows
      the limit, and when it passes the round scores 0 and the player presses
      Enter to go on. That Enter also clears anything half-typed, so a late
      answer can't land on the next question.
    - Standard input is a terminal on Windows, where [Unix.select] cannot wait
      on it: the prompt still waits for Enter, but an answer that took longer
      than the limit scores 0.
    - Standard input is a file or pipe: untimed, so scripted and piped games
      play exactly as before.

    See [docs/FUTURE_WORK.md]. *)

(** What happened while waiting for one answer. *)
type reply =
  | Answered of string * float
      (** the line the player typed, and how many seconds it took *)
  | Timed_out  (** [Session.time_limit] seconds passed with no answer *)
  | Ended  (** input ended (EOF) before an answer *)

(** A way to wait for answers. *)
type reader = {
  timed : bool;  (** whether prompts show and enforce the time limit *)
  read : unit -> reply;  (** waits for the answer to the current prompt *)
}

val untimed : Terminal.io -> reader
(** [untimed io] reads answers with [io.read_line] and never times out: every
    answer is reported as taking 0 seconds. *)

val terminal : Terminal.io -> reader
(** [terminal io] is the reader for a real player, chosen as described under
    "When rounds are timed". Requires: [io] reads from the process's standard
    input, as [Terminal.stdio] does. *)

val play : Terminal.io -> reader -> Session.t -> Terminal.game_results
(** [play io r s] plays the rest of game [s], printing each prompt (with the
    time limit when [r.timed]) and the feedback for each answer, and returns
    the results. A timed-out round prints a "Time's up!" message and waits for
    one line from [io] before the next prompt. The game stops early if input
    ends. It does not print the results screen. *)
