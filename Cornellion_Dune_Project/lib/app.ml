(** Application loop: menus + play-session wiring for Cornell Krillion.

    See [app.mli] and [docs/FUTURE_WORK.md] for ownership and remaining
    integration work. Keep screen code in [Terminal]; keep temporary game logic
    out of this file—swap the packed [Driver] module when real engines land. *)

let play_with_driver (type a) (io : Terminal.io) ~seed
    (module D : Driver.Game_driver with type t = a) =
  let session = D.start ~seed in
  let module S = struct
    type t = a

    let current_prompt = D.current_prompt
    let submit = D.submit
    let results = D.results
  end in
  let results =
    Terminal.run_play_session io (module S : Terminal.Session with type t = a)
      session
  in
  Terminal.print_screen io (Terminal.render_results results);
  results

(** [describe p] is a one-line summary of pack [p] for the bank screens. *)
let describe p =
  let n = Pack.size p in
  Printf.sprintf "\"%s\" (%d question%s)" (Pack.name p) n
    (if n = 1 then "" else "s")

(** [load_custom io current] asks for a pack file and returns the pack to use
    from now on: the loaded pack, or [current] if the player gives no path or
    the file cannot be loaded (in which case the reason is printed). *)
let load_custom (io : Terminal.io) current =
  io.Terminal.print_line
    "Path to a question pack file (see docs/PACK_FORMAT.md), or blank to \
     cancel:";
  match io.read_line () with
  | None -> current
  | Some raw -> (
      let path = String.trim raw in
      if path = "" then (
        io.print_line ("No file given. Still using " ^ describe current ^ ".");
        io.print_line "";
        current)
      else
        match Pack.load_file path with
        | Ok p ->
            io.print_line ("Loaded " ^ describe p ^ ". Your next game uses it.");
            io.print_line "";
            p
        | Error e ->
            io.print_line ("Could not load that pack. " ^ Pack.error_to_string e);
            io.print_line ("Still using " ^ describe current ^ ".");
            io.print_line "";
            current)

(** [handle_bank io current] runs the question-bank menu and returns the pack
    that later games should use. *)
let handle_bank (io : Terminal.io) current =
  match Terminal.read_bank_choice io with
  | Terminal.Default_bank ->
      let p = Pack.default () in
      io.Terminal.print_line ("Using the default pack " ^ describe p ^ ".");
      io.print_line "";
      p
  | Terminal.Custom_bank -> load_custom io current
  | Terminal.Back -> current

(** What the menu loop carries between choices. *)
type state = {
  pack : Pack.t;  (** pack used by the next game *)
  profile : Profile.t;  (** stats from saved history plus this run's games *)
  history : string option;  (** history file, or [None] to keep nothing *)
  reader : Timer.reader option;
      (** how answers are read: [None] means untimed through [io] *)
}

let handle_stats (io : Terminal.io) st =
  Terminal.print_screen io (Terminal.render_stats (Profile.to_stats_view st.profile))

let play_with_pack ?reader (io : Terminal.io) ~seed pack =
  let session = Session.start_with ~seed ~rounds:Session.rounds_per_game pack in
  let results =
    match reader with
    | Some r -> Timer.play io r session
    | None ->
        Terminal.run_play_session io
          (module Session : Terminal.Session with type t = Session.t)
          session
  in
  Terminal.print_screen io (Terminal.render_results results);
  results

(** [record io st g] adds finished game [g] to the profile, announces any
    achievements it unlocked, and saves it to the history file. A game with no
    rounds (input ended early) is not recorded. *)
let record (io : Terminal.io) st (g : Terminal.game_results) =
  if g.rounds = [] then st
  else
    let profile, unlocked = Profile.update st.profile g in
    List.iter
      (fun a ->
        io.Terminal.print_line
          (Printf.sprintf "Achievement unlocked: %s - %s" (Profile.name a)
             (Profile.description a)))
      unlocked;
    if unlocked <> [] then io.print_line "";
    (match st.history with
    | None -> ()
    | Some path -> (
        match History.append path g with
        | Ok () -> ()
        | Error e ->
            io.print_line ("Could not save this game: " ^ e);
            io.print_line ""));
    { st with profile }

let handle_play (io : Terminal.io) st =
  let seed = Terminal.read_seed io in
  record io st (play_with_pack ?reader:st.reader io ~seed st.pack)

(** [load_profile io history] is the profile rebuilt from the saved games in
    [history]. If the file cannot be read, it says so and starts from an empty
    profile; new games are still appended to the file. *)
let load_profile (io : Terminal.io) = function
  | None -> Profile.empty
  | Some path -> (
      match History.load path with
      | Ok games -> Profile.of_history games
      | Error e ->
          io.Terminal.print_line
            ("Could not read your game history (" ^ e
           ^ "). Statistics start from zero this time.");
          io.print_line "";
          Profile.empty)

let run_with_pack ?history ?reader (io : Terminal.io) start_pack =
  let rec loop st =
    match Terminal.read_menu_choice io with
    | Terminal.Play -> loop (handle_play io st)
    | Terminal.Stats ->
        handle_stats io st;
        loop st
    | Terminal.Bank -> loop { st with pack = handle_bank io st.pack }
    | Terminal.Quit -> io.print_line "Goodbye!"
  in
  loop { pack = start_pack; profile = load_profile io history; history; reader }

let run ?history ?reader (io : Terminal.io) =
  run_with_pack ?history ?reader io (Pack.default ())
