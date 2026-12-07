(** Answer normalization and conservative fuzzy matching for Cornell Krillion.
*)

val normalize : string -> string
(** [normalize s] converts [s] to lowercase ASCII, removes punctuation and
    unsupported characters, trims surrounding whitespace, and collapses
    consecutive whitespace into a single space. *)

val matches_alias : string -> string -> bool
(** [matches_alias typed alias] is whether [typed] and [alias] have identical,
    nonempty normalized forms. Does not use fuzzy matching. *)

val edit_distance : string -> string -> int
(** [edit_distance s t] is the Optimal String Alignment distance between [s] and
    [t].

    Insertion, deletion, substitution, and adjacent character transposition each
    cost one edit. Strings are compared as supplied, without normalization.

    Runs in O(mn) time and space, where m and n are the lengths of [s] and [t].
*)

val find_answer : Pack.prompt_entry -> string -> Pack.answer_entry option
(** [find_answer prompt typed] returns the unique best matching answer from the
    legacy [prompt], using exact matching before conservative fuzzy matching.

    Returns [None] if the input is empty, no eligible match exists, or multiple
    distinct answers are equally good matches.

    Retained for compatibility with the temporary [Driver]. *)

val find_question_answer : Pack.question -> string -> Pack.answer option
(** [find_question_answer question typed] returns the unique best matching
    answer from [question], using exact matching before conservative fuzzy
    matching.

    Returns the original answer record, including its canonical name, count,
    aliases, and gem status.

    Returns [None] if the input is empty, no eligible match exists, or multiple
    distinct answers are equally good matches. *)
