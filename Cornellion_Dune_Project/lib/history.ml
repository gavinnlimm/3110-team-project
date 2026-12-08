(** Saved game history. See [history.mli] for the file format. *)

let header = "# Cornellion game history. One block per finished game.\n"

let path_for ~override ~home =
  match override with
  | Some p when String.trim p <> "" -> p
  | _ -> (
      match home with
      | Some h when h <> "" -> Filename.concat h ".cornellion_history"
      | _ -> "cornellion_history.txt")

let default_path () =
  path_for
    ~override:(Sys.getenv_opt "CORNELLION_HISTORY")
    ~home:(Sys.getenv_opt "HOME")

(** {1 Escaping} *)

let escape s =
  let b = Buffer.create (String.length s) in
  String.iter
    (function
      | '\\' -> Buffer.add_string b "\\\\"
      | '\t' -> Buffer.add_string b "\\t"
      | '\n' -> Buffer.add_string b "\\n"
      | '\r' -> Buffer.add_string b "\\r"
      | c -> Buffer.add_char b c)
    s;
  Buffer.contents b

(** [unescape s] reverses [escape], or is [None] if [s] has a bad escape. *)
let unescape s =
  let b = Buffer.create (String.length s) in
  let n = String.length s in
  let rec go i =
    if i >= n then Some (Buffer.contents b)
    else if s.[i] <> '\\' then (
      Buffer.add_char b s.[i];
      go (i + 1))
    else if i + 1 >= n then None
    else
      let next =
        match s.[i + 1] with
        | '\\' -> Some '\\'
        | 't' -> Some '\t'
        | 'n' -> Some '\n'
        | 'r' -> Some '\r'
        | _ -> None
      in
      match next with
      | Some c ->
          Buffer.add_char b c;
          go (i + 2)
      | None -> None
  in
  go 0

let opt_to_field = function
  | None -> "-"
  | Some s -> "+" ^ escape s

(** {1 Writing} *)

let round_line (r : Terminal.round_result) =
  Printf.sprintf "round %d %s\t%s\t%s\t%s\n" r.points (escape r.prompt_text)
    (escape r.typed)
    (opt_to_field r.understood_as)
    (opt_to_field r.rarity_label)

let game_block (g : Terminal.game_results) =
  Printf.sprintf "game %d\n" g.seed
  ^ String.concat "" (List.map round_line g.rounds)
  ^ Printf.sprintf "end %d\n" g.total_depth

let to_string games = header ^ String.concat "" (List.map game_block games)

(** {1 Reading} *)

exception Bad of int * string

let bad n msg = raise (Bad (n, msg))

let int_field n what s =
  match int_of_string_opt s with
  | Some i -> i
  | None -> bad n (Printf.sprintf "%s %S is not a whole number" what s)

let text_field n s =
  match unescape s with
  | Some t -> t
  | None -> bad n "bad escape sequence"

let opt_field n s =
  if s = "-" then None
  else if String.length s >= 1 && s.[0] = '+' then
    Some (text_field n (String.sub s 1 (String.length s - 1)))
  else bad n (Printf.sprintf "expected - or +text but got %S" s)

let parse_round n rest : Terminal.round_result =
  match String.index_opt rest ' ' with
  | None -> bad n "round needs points and four fields"
  | Some i -> (
      let points = int_field n "points" (String.sub rest 0 i) in
      let fields =
        String.split_on_char '\t'
          (String.sub rest (i + 1) (String.length rest - i - 1))
      in
      match fields with
      | [ prompt; typed; understood; rarity ] ->
          {
            prompt_text = text_field n prompt;
            typed = text_field n typed;
            understood_as = opt_field n understood;
            points;
            rarity_label = opt_field n rarity;
          }
      | _ -> bad n "round needs exactly four tab-separated fields")

(** [split_kind line] is the first word of [line] and the rest after one
    space. *)
let split_kind line =
  match String.index_opt line ' ' with
  | None -> (line, "")
  | Some i -> (String.sub line 0 i, String.sub line (i + 1) (String.length line - i - 1))

let of_string s =
  let lines = String.split_on_char '\n' s in
  (* [cur] is the game being read: its seed, start line, and reversed rounds. *)
  let step (games, cur) (n, raw) =
    let line =
      if String.length raw > 0 && raw.[String.length raw - 1] = '\r' then
        String.sub raw 0 (String.length raw - 1)
      else raw
    in
    if String.trim line = "" || line.[0] = '#' then (games, cur)
    else
      match (split_kind line, cur) with
      | ("game", rest), None -> (games, Some (int_field n "seed" rest, n, []))
      | ("game", _), Some (_, start, _) ->
          bad n (Printf.sprintf "new game before the game on line %d ended" start)
      | ("round", rest), Some (seed, start, rounds) ->
          (games, Some (seed, start, parse_round n rest :: rounds))
      | ("round", _), None -> bad n "round outside a game"
      | ("end", rest), Some (seed, _, rounds) ->
          let total_depth = int_field n "total depth" rest in
          ( { Terminal.seed; rounds = List.rev rounds; total_depth } :: games,
            None )
      | ("end", _), None -> bad n "end outside a game"
      | (k, _), _ -> bad n (Printf.sprintf "unknown line kind %S" k)
  in
  try
    let numbered = List.mapi (fun i l -> (i + 1, l)) lines in
    match List.fold_left step ([], None) numbered with
    | games, None -> Ok (List.rev games)
    | _, Some (_, start, _) ->
        Error (Printf.sprintf "Line %d: game is missing its end line" start)
  with Bad (n, msg) -> Error (Printf.sprintf "Line %d: %s" n msg)

let load path =
  if not (Sys.file_exists path) then Ok []
  else
    match In_channel.with_open_bin path In_channel.input_all with
    | text -> of_string text
    | exception Sys_error e -> Error ("cannot read history file: " ^ e)

let append path g =
  try
    let fresh = not (Sys.file_exists path) in
    Out_channel.with_open_gen
      [ Open_append; Open_creat; Open_binary ]
      0o644 path
      (fun oc ->
        if fresh then Out_channel.output_string oc header;
        Out_channel.output_string oc (game_block g));
    Ok ()
  with Sys_error e -> Error ("cannot save game history: " ^ e)
