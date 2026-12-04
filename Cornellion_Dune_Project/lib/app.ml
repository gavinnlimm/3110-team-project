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

let handle_stats (io : Terminal.io) =
  Terminal.print_screen io (Terminal.render_stats Scoring.placeholder_stats)

let play_with_pack (io : Terminal.io) ~seed pack =
  let session = Session.start_with ~seed ~rounds:Session.rounds_per_game pack in
  let results =
    Terminal.run_play_session io
      (module Session : Terminal.Session with type t = Session.t)
      session
  in
  Terminal.print_screen io (Terminal.render_results results);
  results

let handle_play (io : Terminal.io) pack =
  let seed = Terminal.read_seed io in
  ignore (play_with_pack io ~seed pack)

let run_with_pack (io : Terminal.io) start_pack =
  let rec loop pack =
    match Terminal.read_menu_choice io with
    | Terminal.Play ->
        handle_play io pack;
        loop pack
    | Terminal.Stats ->
        handle_stats io;
        loop pack
    | Terminal.Bank -> loop (handle_bank io pack)
    | Terminal.Quit -> io.print_line "Goodbye!"
  in
  loop start_pack

let run (io : Terminal.io) = run_with_pack io (Pack.default ())