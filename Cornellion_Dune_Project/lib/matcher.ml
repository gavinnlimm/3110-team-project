(** Answer normalization and conservative fuzzy matching for Cornell Krillion.
*)

(** [normalize s] is [s] converted to lowercase ASCII, with punctuation and
    unsupported characters removed, surrounding whitespace trimmed, and
    consecutive whitespace collapsed into a single space. *)
let normalize s =
  let trimmed = String.trim s |> String.lowercase_ascii in
  let buf = Buffer.create (String.length trimmed) in
  String.iter
    (fun c ->
      match c with
      | 'a' .. 'z' | '0' .. '9' -> Buffer.add_char buf c
      | ' ' | '\t' | '\n' | '\r' ->
          if
            Buffer.length buf > 0
            && Buffer.nth buf (Buffer.length buf - 1) <> ' '
          then Buffer.add_char buf ' '
      | '\'' -> ()
      | _ -> ())
    trimmed;
  Buffer.contents buf |> String.trim

(** [matches_alias typed alias] is whether [typed] and [alias] have identical,
    nonempty normalized forms. *)
let matches_alias typed alias =
  let typed = normalize typed in
  typed <> "" && typed = normalize alias

(** [edit_distance s t] is the Optimal String Alignment distance between [s] and
    [t], where insertion, deletion, substitution, and adjacent character
    transposition each cost one edit.

    Strings are compared without normalization. Runs in O(mn) time and space,
    where [m] and [n] are the lengths of [s] and [t]. *)
let edit_distance s t =
  let m = String.length s in
  let n = String.length t in
  let dp = Array.make_matrix (m + 1) (n + 1) 0 in

  for i = 0 to m do
    dp.(i).(0) <- i
  done;

  for j = 0 to n do
    dp.(0).(j) <- j
  done;

  for i = 1 to m do
    for j = 1 to n do
      let cost = if s.[i - 1] = t.[j - 1] then 0 else 1 in

      dp.(i).(j) <-
        min
          (dp.(i - 1).(j) + 1)
          (min (dp.(i).(j - 1) + 1) (dp.(i - 1).(j - 1) + cost));

      (* Adjacent transpositions count as one edit rather than two
         substitutions. *)
      if i > 1 && j > 1 && s.[i - 1] = t.[j - 2] && s.[i - 2] = t.[j - 1] then
        dp.(i).(j) <- min dp.(i).(j) (dp.(i - 2).(j - 2) + 1)
    done
  done;

  dp.(m).(n)

(** [max_edits s] is the maximum permitted edit distance for the normalized
    answer [s]: zero for lengths 0-4, one for lengths 5-9, and two for lengths
    of at least 10. *)
let max_edits s =
  let len = String.length s in
  if len <= 4 then 0 else if len <= 7 then 1 else 2

(** [is_digit c] is whether [c] is an ASCII digit from '0' to '9'. *)
let is_digit = function
  | '0' .. '9' -> true
  | _ -> false

(** [numeric_parts s] is the list of consecutive digit sequences in [s], in the
    order in which they appear. *)
let numeric_parts s =
  let len = String.length s in

  let rec end_of_number i =
    if i < len && is_digit s.[i] then end_of_number (i + 1) else i
  in

  let rec collect i acc =
    if i >= len then List.rev acc
    else if is_digit s.[i] then
      let j = end_of_number i in
      let number = String.sub s i (j - i) in
      collect j (number :: acc)
    else collect (i + 1) acc
  in

  collect 0 []

(** Common spelled-out numbers protected from fuzzy matching. *)
let number_words =
  [
    "zero";
    "one";
    "two";
    "three";
    "four";
    "five";
    "six";
    "seven";
    "eight";
    "nine";
    "ten";
    "eleven";
    "twelve";
    "thirteen";
    "fourteen";
    "fifteen";
    "sixteen";
    "seventeen";
    "eighteen";
    "nineteen";
    "twenty";
    "thirty";
    "forty";
    "fifty";
    "sixty";
    "seventy";
    "eighty";
    "ninety";
    "hundred";
    "thousand";
    "million";
  ]

(** [spelled_numbers s] is the list of recognized number words in the normalized
    string [s], in the order in which they appear. *)
let spelled_numbers s =
  String.split_on_char ' ' s
  |> List.filter (fun word -> List.mem word number_words)

(** [same_numbers s t] is whether the normalized strings [s] and [t] contain
    identical sequences of digits and recognized number words, respectively. *)
let same_numbers s t =
  numeric_parts s = numeric_parts t && spelled_numbers s = spelled_numbers t

(** [fuzzy_distance typed alias] is [Some d] if the normalized input [typed] is
    eligible to match the normalized name [alias] with edit distance [d], or
    [None] otherwise.

    Eligibility requires both strings to be nonempty, the alias to permit fuzzy
    matching, the edit distance to be within the alias's permitted threshold,
    and their numeric portions to match. *)
let fuzzy_distance typed alias =
  let allowed = max_edits alias in
  let length_difference = abs (String.length typed - String.length alias) in

  if typed = "" || alias = "" then None
  else if allowed = 0 then None
  else if length_difference > allowed then None
  else if not (same_numbers typed alias) then None
  else
    let distance = edit_distance typed alias in
    if distance <= allowed then Some distance else None

(** [best_distance typed names] is [Some d], where [d] is the smallest eligible
    fuzzy edit distance between the normalized input [typed] and any normalized
    name in [names], or [None] if no name is eligible. *)
let best_distance typed names =
  List.fold_left
    (fun best name ->
      match (best, fuzzy_distance typed name) with
      | None, None -> None
      | Some d, None -> Some d
      | None, Some d -> Some d
      | Some d1, Some d2 -> Some (min d1 d2))
    None names

(** {1 Answer selection} *)

(** [find_match names_of answers typed] is the unique best matching answer in
    [answers] for the input [typed], where [names_of a] is the list of accepted
    names for answer [a].

    Exact normalized matches take priority over fuzzy matches. Each answer is
    considered according to its closest eligible name.

    Returns [None] if the normalized input is empty, no eligible match exists,
    or multiple answers are equally good matches. *)
let find_match names_of answers typed =
  let typed = normalize typed in

  if typed = "" then None
  else
    let candidates =
      List.map
        (fun answer ->
          let names = List.map normalize (names_of answer) in
          (answer, names))
        answers
    in

    let exact_matches =
      List.filter (fun (_, names) -> List.mem typed names) candidates
    in

    match exact_matches with
    | [ (answer, _) ] -> Some answer
    (* Distinct names may become identical after normalization. *)
    | _ :: _ :: _ -> None
    | [] -> (
        let fuzzy_matches =
          List.filter_map
            (fun (answer, names) ->
              match best_distance typed names with
              | None -> None
              | Some distance -> Some (distance, answer))
            candidates
        in

        let ranked =
          List.sort (fun (d1, _) (d2, _) -> Int.compare d1 d2) fuzzy_matches
        in

        match ranked with
        | [] -> None
        | [ (_, answer) ] -> Some answer
        | (d1, answer) :: (d2, _) :: _ -> if d1 < d2 then Some answer else None)

(** {1 Public matching functions} *)

(** [find_answer prompt typed] is the unique best matching answer from the
    legacy [prompt] for the input [typed], with exact normalized matches taking
    priority over fuzzy matches.

    Returns [None] if no unique eligible match exists. *)
let find_answer (prompt : Pack.prompt_entry) typed =
  let names_of (a : Pack.answer_entry) = a.canonical :: a.aliases in
  find_match names_of prompt.answers typed

(** [find_question_answer question typed] is the unique best matching answer
    from [question] for the input [typed], with exact normalized matches taking
    priority over fuzzy matches.

    Returns the original answer record if a match exists, or [None] if no unique
    eligible match exists. *)
let find_question_answer (question : Pack.question) typed =
  let names_of (a : Pack.answer) = a.canonical :: a.aliases in
  find_match names_of question.answers typed
