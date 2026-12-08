(** OUnit tests for personal statistics: the [History] file and the
    Statistics screen, plus gem answers scoring the top tier.

    Owner: Gavin (gl568). History is Vinson's area; these tests were written
    with the module so he can review both together. Expected values are worked
    out by hand from the small packs below. *)

open OUnit2
open Cornellion_Dune_Project

let contains s sub =
  let n = String.length sub and h = String.length s in
  let rec loop i = i + n <= h && (String.sub s i n = sub || loop (i + 1)) in
  loop 0

let count s sub =
  let n = String.length sub and h = String.length s in
  let rec loop i acc =
    if i + n > h then acc
    else if String.sub s i n = sub then loop (i + n) (acc + 1)
    else loop (i + 1) acc
  in
  loop 0 0

(** [scripted inputs] is an io that reads [inputs] and a function returning
    everything printed so far. *)
let scripted inputs =
  let queue = ref inputs in
  let out = Buffer.create 1024 in
  let io : Terminal.io =
    {
      print_line =
        (fun l ->
          Buffer.add_string out l;
          Buffer.add_char out '\n');
      read_line =
        (fun () ->
          match !queue with
          | [] -> None
          | x :: xs ->
              queue := xs;
              Some x);
    }
  in
  (io, fun () -> Buffer.contents out)

(** [temp_path ()] is a fresh path that does not exist yet. *)
let temp_path () =
  let p = Filename.temp_file "cornellion_history" ".txt" in
  Sys.remove p;
  p

let cleanup p = if Sys.file_exists p then Sys.remove p

let parse_pack text =
  match Pack.of_string text with
  | Ok p -> p
  | Error e -> failwith (Pack.error_to_string e)

(* Two questions, counts out of 10 each. Carnelian 8/10 = 80% -> Tourist 10;
   Touchdown 1/10 = 10% -> Freshman 30; White is the gem -> Ezra 100 even though
   2/10 = 20% would otherwise be Freshman. *)
let mini =
  parse_pack
    "pack: Mini\n\
     question: color\n\
     prompt: Name a color of the Cornell flag\n\
     answer: Carnelian | 8 | Red\n\
     answer: White | 2 | | gem\n\
     question: bird\n\
     prompt: Name the bird on the Big Red logo\n\
     answer: Bear | 9\n\
     answer: Touchdown | 1\n"

(** [answers seed f] is the typed answers for a game of [mini] with [seed],
    choosing [f "color"] or [f "bird"] for each question in play order. *)
let answers seed f =
  List.map
    (fun (q : Pack.question) -> f q.id)
    (Pack.select ~seed ~count:Session.rounds_per_game mini)

(** {1 History file} *)

let sample_games : Terminal.game_results list =
  [
    {
      seed = -7;
      rounds =
        [
          {
            prompt_text = "Tabs\there, a \\ backslash";
            typed = "line one\nline two\r";
            understood_as = Some "Ganędagǫ: Hall";
            points = 85;
            rarity_label = Some "Grad Student";
          };
          {
            prompt_text = "Empty answer";
            typed = "";
            understood_as = None;
            points = 0;
            rarity_label = None;
          };
          {
            prompt_text = "Starts with + and -";
            typed = "+";
            understood_as = Some "-";
            points = 10;
            rarity_label = Some "+";
          };
        ];
      total_depth = 950;
    };
    { seed = 0; rounds = []; total_depth = 0 };
  ]

let test_round_trip _ =
  match History.of_string (History.to_string sample_games) with
  | Ok gs -> assert_bool "same games" (gs = sample_games)
  | Error e -> assert_failure e

let test_empty _ =
  assert_bool "empty" (History.of_string "" = Ok []);
  assert_bool "comments only" (History.of_string "# hi\n\n" = Ok [])

let expect_error text msg =
  match History.of_string text with
  | Ok _ -> assert_failure ("expected an error mentioning " ^ msg)
  | Error e ->
      assert_bool (Printf.sprintf "%S should mention %S" e msg) (contains e msg)

let test_errors _ =
  expect_error "round 10 a\tb\t-\t-\n" "Line 1: round outside a game";
  expect_error "game 1\nround 10 a\tb\t-\t-\n" "Line 1: game is missing its end line";
  expect_error "game 1\ngame 2\nend 0\n" "Line 2: new game before the game on line 1 ended";
  expect_error "game x\nend 0\n" "Line 1: seed \"x\" is not a whole number";
  expect_error "game 1\nround 10 a\tb\t-\nend 0\n" "Line 2: round needs exactly four";
  expect_error "game 1\nround 10 a\\q\tb\t-\t-\nend 0\n" "Line 2: bad escape";
  expect_error "game 1\nround 10 a\tb\tX\t-\nend 0\n" "Line 2: expected - or +text";
  expect_error "end 0\n" "Line 1: end outside a game";
  expect_error "score 5\n" "Line 1: unknown line kind \"score\""

let test_load_missing _ =
  assert_bool "missing file has no games"
    (History.load "/no/such/dir/history.txt" = Ok [])

let test_append_then_load _ =
  let p = temp_path () in
  Fun.protect
    ~finally:(fun () -> cleanup p)
    (fun () ->
      List.iter
        (fun g ->
          match History.append p g with
          | Ok () -> ()
          | Error e -> assert_failure e)
        sample_games;
      match History.load p with
      | Ok gs -> assert_bool "appended in order" (gs = sample_games)
      | Error e -> assert_failure e)

let test_append_unwritable _ =
  match History.append "/no/such/dir/history.txt" (List.hd sample_games) with
  | Ok () -> assert_failure "expected an error"
  | Error e -> assert_bool e (contains e "cannot save game history")

(** {1 Statistics through the app} *)

(* First game, seed 3, answering correctly: "red" (Carnelian, Tourist 10) and
   "touchdown" (Freshman 30). Total 40 points = 400 m. Every answer accepted,
   so First Descent and Clean Run unlock; nothing else does. *)
let first_game_inputs =
  [ "1"; "3" ] @ answers 3 (function "color" -> "red" | _ -> "touchdown")

let test_stats_saved_and_reloaded _ =
  let p = temp_path () in
  Fun.protect
    ~finally:(fun () -> cleanup p)
    (fun () ->
      let io, out = scripted (first_game_inputs @ [ "2"; "4" ]) in
      App.run_with_pack ~history:p io mini;
      let o = out () in
      assert_bool "first descent" (contains o "Achievement unlocked: First Descent");
      assert_bool "clean run" (contains o "Achievement unlocked: Clean Run");
      assert_equal ~printer:string_of_int 2 (count o "Achievement unlocked");
      assert_bool "one game" (contains o "Games played: 1");
      assert_bool "best depth" (contains o "Best depth:   400");
      assert_bool "average" (contains o "Average depth: 400.00");
      (* Run the program again on the same file: the old game is still there.
         A second game with two misses scores 0, so the best stays 400 and the
         average becomes (400 + 0) / 2 = 200. *)
      let io2, out2 = scripted ([ "2"; "1"; "5"; "x"; "y"; "2"; "4" ]) in
      App.run_with_pack ~history:p io2 mini;
      let o2 = out2 () in
      assert_bool "reloaded" (contains o2 "Games played: 1");
      assert_bool "two games" (contains o2 "Games played: 2");
      assert_bool "best kept" (contains o2 "Best depth:   400");
      assert_bool "average" (contains o2 "Average depth: 200.00");
      assert_bool "no repeat unlock" (not (contains o2 "Achievement unlocked: First Descent"));
      match History.load p with
      | Ok gs -> assert_equal ~printer:string_of_int 2 (List.length gs)
      | Error e -> assert_failure e)

let test_no_history_counts_this_run _ =
  let io, out =
    scripted (first_game_inputs @ [ "1"; "4"; "x"; "y"; "2"; "4" ])
  in
  App.run_with_pack io mini;
  assert_bool "two games this run" (contains (out ()) "Games played: 2")

let test_unfinished_game_not_counted _ =
  (* Input ends after the seed, so the game has no rounds: nothing is
     unlocked and nothing is written to the history file. *)
  let p = temp_path () in
  Fun.protect
    ~finally:(fun () -> cleanup p)
    (fun () ->
      let io, out = scripted [ "1"; "3" ] in
      App.run_with_pack ~history:p io mini;
      assert_bool "no achievement" (not (contains (out ()) "Achievement unlocked"));
      assert_bool "nothing saved" (not (Sys.file_exists p)))

let test_bad_history_file _ =
  let p = temp_path () in
  Fun.protect
    ~finally:(fun () -> cleanup p)
    (fun () ->
      Out_channel.with_open_bin p (fun oc -> output_string oc "garbage\n");
      let io, out = scripted [ "2"; "4" ] in
      App.run_with_pack ~history:p io mini;
      let o = out () in
      assert_bool "warning"
        (contains o "Could not read your game history (Line 1: unknown line kind");
      assert_bool "starts from zero" (contains o "Games played: 0"))

(** {1 Gems} *)

let test_gem_scores_ezra _ =
  let io, out =
    scripted ([ "1"; "3" ] @ answers 3 (function "color" -> "white" | _ -> "bear") @ [ "4" ])
  in
  App.run_with_pack io mini;
  let o = out () in
  assert_bool "gem matched" (contains o "Understood as: White");
  assert_bool "top tier" (contains o "Rarity: Ezra");
  assert_bool "100 points" (contains o "Points: 100");
  assert_bool "gem hunter" (contains o "Achievement unlocked: Gem Hunter");
  (* White 100 + Bear 10 (9/10 = 90%, Tourist) = 110 points = 1100 m. *)
  assert_bool "depth" (contains o "Total depth: 1100")

let test_default_gem_in_session _ =
  (* Risley Dining Room is 30 of 300 = 10% (Freshman) by count, but it is the
     dining-hall gem, so it scores Ezra. *)
  let p = Pack.default () in
  let q = Option.get (Pack.find p "dining-hall") in
  match Session.match_answer q "risley" with
  | None -> assert_failure "risley should match"
  | Some a ->
      let s = Session.score q a in
      assert_equal ~printer:string_of_int 100 s.points;
      assert_equal "Ezra" (Scoring.string_of_tier s.tier)

(** {1 Gaps found by Bisect}

    Coverage showed these paths never ran: where the history file lives,
    Windows line endings, a bad trailing backslash, an unreadable file, and the
    app failing to save. *)

let test_default_path _ =
  assert_equal "/tmp/my_history"
    (History.path_for ~override:(Some "/tmp/my_history") ~home:(Some "/home/bear"));
  assert_equal "/home/bear/.cornellion_history"
    (History.path_for ~override:(Some "  ") ~home:(Some "/home/bear"));
  assert_equal "/home/bear/.cornellion_history"
    (History.path_for ~override:None ~home:(Some "/home/bear"));
  assert_equal "cornellion_history.txt"
    (History.path_for ~override:None ~home:(Some ""));
  assert_equal "cornellion_history.txt" (History.path_for ~override:None ~home:None);
  (* default_path is path_for on the real environment. *)
  assert_equal
    (History.path_for
       ~override:(Sys.getenv_opt "CORNELLION_HISTORY")
       ~home:(Sys.getenv_opt "HOME"))
    (History.default_path ())

let test_crlf_history _ =
  let windows = "game 4\r\nround 30 P\tt\t+A\t+Freshman\r\nend 300\r\n" in
  match History.of_string windows with
  | Ok [ g ] ->
      assert_equal ~printer:string_of_int 4 g.seed;
      assert_equal (Some "Freshman") (List.hd g.rounds).rarity_label
  | Ok _ -> assert_failure "expected one game"
  | Error e -> assert_failure e

let test_trailing_backslash _ =
  expect_error "game 1\nround 10 a\\\tb\t-\t-\nend 0\n" "Line 2: bad escape";
  expect_error "game 1\nround 10\nend 0\n" "Line 2: round needs points and four fields"

let test_load_unreadable _ =
  (* A directory exists but can't be read as a file. *)
  match History.load (Filename.get_temp_dir_name ()) with
  | Ok _ -> assert_failure "expected an error"
  | Error e -> assert_bool e (contains e "cannot read history file")

let test_app_cannot_save _ =
  (* The folder doesn't exist, so loading finds no games but saving fails; the
     game still finishes and the stats still count it. *)
  let io, out = scripted (first_game_inputs @ [ "2"; "4" ]) in
  App.run_with_pack ~history:"/no/such/dir/history.txt" io mini;
  let o = out () in
  assert_bool "warning" (contains o "Could not save this game: cannot save game history");
  assert_bool "still counted" (contains o "Games played: 1")

let suite =
  "personal stats, history and gems"
  >::: [
         "round_trip" >:: test_round_trip;
         "empty" >:: test_empty;
         "errors" >:: test_errors;
         "load_missing" >:: test_load_missing;
         "append_then_load" >:: test_append_then_load;
         "append_unwritable" >:: test_append_unwritable;
         "stats_saved_and_reloaded" >:: test_stats_saved_and_reloaded;
         "no_history_counts_this_run" >:: test_no_history_counts_this_run;
         "unfinished_game_not_counted" >:: test_unfinished_game_not_counted;
         "bad_history_file" >:: test_bad_history_file;
         "gem_scores_ezra" >:: test_gem_scores_ezra;
         "default_gem_in_session" >:: test_default_gem_in_session;
         "default_path" >:: test_default_path;
         "crlf_history" >:: test_crlf_history;
         "trailing_backslash" >:: test_trailing_backslash;
         "load_unreadable" >:: test_load_unreadable;
         "app_cannot_save" >:: test_app_cannot_save;
       ]

let () = run_test_tt_main suite
