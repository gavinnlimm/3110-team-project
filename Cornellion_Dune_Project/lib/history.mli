(** Saved game history: every finished game, kept in a small text file so
    personal statistics survive between runs of the program.

    {2 Ownership}
    - Primary: Vinson (vc377) — game history I/O
    - Backup: Gavin (gl568)
    - Written by Gavin for MS3 because personal statistics needed it; Vinson
      reviews it.

    {2 Format}
    One block per game, oldest first. Lines starting with [#] and blank lines
    are ignored.
    {v
game <seed>
round <points>\t<prompt>\t<typed>\t<understood>\t<rarity>
...
end <total depth>
    v}
    The last two round fields are [-] when absent and [+text] when present.
    Backslashes, tabs, carriage returns and newlines inside fields are written
    as [\\], [\t], [\r] and [\n], so any typed text round-trips exactly. *)

val default_path : unit -> string
(** [default_path ()] is where the game keeps its history:
    [path_for ~override ~home] with the [CORNELLION_HISTORY] and [HOME]
    environment variables. *)

val path_for : override:string option -> home:string option -> string
(** [path_for ~override ~home] is [override] if it is present and not blank,
    otherwise [.cornellion_history] in directory [home], or
    [cornellion_history.txt] in the current directory if [home] is absent or
    empty. *)

val to_string : Terminal.game_results list -> string
(** [to_string games] is [games] in the history file format. *)

val of_string : string -> (Terminal.game_results list, string) result
(** [of_string s] is the games stored in [s], oldest first, or [Error msg]
    naming the first bad line, e.g. ["Line 3: round outside a game"].
    [of_string (to_string gs) = Ok gs] for every list [gs]. *)

val load : string -> (Terminal.game_results list, string) result
(** [load path] is the games saved in file [path]. A file that does not exist
    yet holds no games, so it is [Ok []]. *)

val append : string -> Terminal.game_results -> (unit, string) result
(** [append path g] adds game [g] to the end of file [path], creating the file
    if needed. [Error msg] if the file cannot be written. *)
