(** OUnit tests for timed rounds: the time-limit rules in [Session] and the
    timed play loop in [Timer], including a timed game played through [App]'s
    menus.

    {2 Ownership}
    - Primary: Karan (km2253)
    - Backup: Ryan (rls494)

    {2 How the expected values were found}
    Tests never use a real clock. A scripted [Timer.reader] says what the
    player did in each round (answered after some seconds, or let the time run
    out), so every expected value is worked out by hand from the small packs
    below and the tier cutoffs in [scoring.mli] (Tourist at least 30% of the
    crowd, Freshman at least 10%). The real terminal reader, which waits on the
    keyboard with [Unix.select], is checked by hand in a terminal; see the MS3
    report. *)

open OUnit2
open Cornellion_Dune_Project

(** {1 Fixtures} *)

(* color (total 10): Red 9/10 = 90% Tourist 10; Blue 1/10 = exactly 10%
   Freshman 30. *)
let color_text =
  {|question: color
prompt: Name a color
answer: Red | 9
answer: Blue | 1 | Navy Blue
|}

(* Three questions with the same answers, so a game's points do not depend on
   the order the seed picks: Alpha 9/10 = 90% Tourist 10; Beta 1/10 = exactly
   10% Freshman 30. *)
let same_answers_text =
  {|question: first
prompt: Pick one (first)
answer: Alpha | 9
answer: Beta | 1

question: second
prompt: Pick one (second)
answer: Alpha | 9
answer: Beta | 1

question: third
prompt: Pick one (third)
answer: Alpha | 9
answer: Beta | 1
|}

let pack_of text =
  match Pack.of_string text with
  | Ok p -> p
  | Error e -> failwith ("bad test pack: " ^ Pack.error_to_string e)

let color_pack = pack_of color_text
let same_pack = pack_of same_answers_text
let one_color () = Session.start_with ~seed:0 ~rounds:1 color_pack
let three_rounds () = Session.start_with ~seed:4 ~rounds:3 same_pack

(** [scripted lines] is an io that reads [lines] in order and records what is
    printed, and a function returning everything printed so far. *)
let scripted lines =
  let queue = ref lines in
  let out = Buffer.create 256 in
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

(** [reader replies] is a timed reader that gives [replies] in order, then
    [Ended]. *)
let reader replies : Timer.reader =
  let queue = ref replies in
  {
    timed = true;
    read =
      (fun () ->
        match !queue with
        | [] -> Timer.Ended
        | r :: rs ->
            queue := rs;
            r);
  }

(** [reader_on io steps] reads answers from [io], the same input the "Press
    Enter" line comes from, as the real terminal reader does. [`Wait secs]
    reads the next line from [io] and reports it took [secs] seconds; [`Out]
    lets the time run out. *)
let reader_on (io : Terminal.io) steps : Timer.reader =
  let queue = ref steps in
  {
    timed = true;
    read =
      (fun () ->
        match !queue with
        | [] -> Timer.Ended
        | step :: rest -> (
            queue := rest;
            match step with
            | `Out -> Timer.Timed_out
            | `Wait secs -> (
                match io.read_line () with
                | None -> Timer.Ended
                | Some line -> Timer.Answered (line, secs))));
  }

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

let points_of (r : Terminal.game_results) =
  List.map (fun (x : Terminal.round_result) -> x.points) r.rounds

let typed_of (r : Terminal.game_results) =
  List.map (fun (x : Terminal.round_result) -> x.typed) r.rounds

(** Short names for scripted replies. *)
let ans typed secs = Timer.Answered (typed, secs)

let no_answer = Timer.Timed_out

let pr_ints l = "[" ^ String.concat "; " (List.map string_of_int l) ^ "]"

(** {1 Time-limit rules in Session} *)

let test_time_limit _ =
  assert_equal ~printer:string_of_float 20.0 Session.time_limit

let test_in_time_boundaries _ =
  assert_bool "instant answer counts" (Session.in_time 0.);
  assert_bool "19.9 s counts" (Session.in_time 19.9);
  assert_bool "exactly 20 s still counts" (Session.in_time 20.0);
  assert_bool "20.1 s is too late" (not (Session.in_time 20.1))

let test_time_out_scores_zero _ =
  let fb, s = Session.time_out (one_color ()) in
  assert_bool "not accepted" (not fb.accepted);
  assert_equal 0 fb.points;
  assert_equal ~printer:Fun.id "(time ran out)" fb.typed;
  assert_bool "game moves on" (Session.is_over s);
  let r = Session.results s in
  assert_equal 0 r.total_depth;
  assert_equal
    [
      {
        Terminal.prompt_text = "Name a color";
        typed = "(time ran out)";
        understood_as = None;
        points = 0;
        rarity_label = None;
      };
    ]
    r.rounds

let test_submit_timed_in_time _ =
  let fb, _ = Session.submit_timed (one_color ()) ~elapsed:5. "navy blue" in
  assert_bool "accepted" fb.accepted;
  assert_equal (Some "Blue") fb.understood_as;
  assert_equal ~printer:string_of_int 30 fb.points

let test_submit_timed_at_limit _ =
  let fb, _ = Session.submit_timed (one_color ()) ~elapsed:20.0 "Blue" in
  assert_equal ~printer:string_of_int 30 fb.points

let test_submit_timed_late _ =
  (* A right answer that comes too late is worth nothing. *)
  let fb, s = Session.submit_timed (one_color ()) ~elapsed:20.5 "Blue" in
  assert_bool "not accepted" (not fb.accepted);
  assert_equal 0 fb.points;
  assert_bool "game moves on" (Session.is_over s);
  assert_equal [ "(time ran out)" ] (typed_of (Session.results s))

let test_time_out_after_game_over _ =
  let _, over = Session.submit (one_color ()) "red" in
  let fb, over' = Session.time_out over in
  assert_bool "rejected" (not fb.accepted);
  assert_equal (Session.results over) (Session.results over')

let test_time_out_keeps_old_state _ =
  let s = three_rounds () in
  let first = Session.current_prompt s in
  let _ = Session.time_out s in
  assert_equal first (Session.current_prompt s);
  assert_equal [] (Session.results s).rounds

(** {1 The timed play loop} *)

let test_play_timed_game _ =
  (* Beta in 3 s (30), no answer (0), Beta after 25 s (too late, 0):
     30 points, 300 m. One Enter is needed after the timeout. *)
  let io, out = scripted [ "" ] in
  let r =
    Timer.play io
      (reader [ ans "beta" 3.; no_answer; ans "BETA" 25. ])
      (three_rounds ())
  in
  assert_equal ~printer:pr_ints [ 30; 0; 0 ] (points_of r);
  assert_equal [ "beta"; "(time ran out)"; "(time ran out)" ] (typed_of r);
  assert_equal ~printer:string_of_int 300 r.total_depth;
  let o = out () in
  assert_equal ~printer:string_of_int 3 (count o "Your answer: (20 seconds)");
  assert_equal 1 (count o "Time's up! No answer within 20 seconds.");
  assert_equal 1 (count o "Too late! That answer took 25.0 seconds");
  assert_equal 1 (count o "Press Enter to continue.");
  assert_equal 1 (count o "Accepted!")

let test_enter_after_timeout_not_scored _ =
  (* The player half-typed "beta" when time ran out, then pressed Enter to
     continue. That line must not count as the next answer (it would be worth
     30): the next two answers are Alpha, 10 each. *)
  let io, _ = scripted [ "beta"; "alpha"; "alpha" ] in
  let r =
    Timer.play io (reader_on io [ `Out; `Wait 2.; `Wait 2. ]) (three_rounds ())
  in
  assert_equal ~printer:pr_ints [ 0; 10; 10 ] (points_of r)

let test_play_untimed _ =
  (* Alpha 10 + Beta 30 + a miss 0 = 40 points, 400 m, and no time limit is
     shown. *)
  let io, out = scripted [ "alpha"; "beta"; "gamma" ] in
  let r = Timer.play io (Timer.untimed io) (three_rounds ()) in
  assert_equal ~printer:pr_ints [ 10; 30; 0 ] (points_of r);
  assert_equal ~printer:string_of_int 400 r.total_depth;
  assert_bool "no time limit shown" (not (contains (out ()) "seconds"))

let test_untimed_reader _ =
  let io, _ = scripted [ "x" ] in
  let u = Timer.untimed io in
  assert_bool "not timed" (not u.timed);
  assert_equal (Timer.Answered ("x", 0.)) (u.read ());
  assert_equal Timer.Ended (u.read ())

let test_play_stops_when_input_ends _ =
  let io, _ = scripted [] in
  let r =
    Timer.play io (reader [ ans "alpha" 1.; Timer.Ended ]) (three_rounds ())
  in
  assert_equal ~printer:pr_ints [ 10 ] (points_of r)

let test_input_ends_after_timeout _ =
  (* No Enter arrives after the timeout: the timed-out round is still kept. *)
  let io, out = scripted [] in
  let r = Timer.play io (reader [ no_answer ]) (three_rounds ()) in
  assert_equal [ "(time ran out)" ] (typed_of r);
  assert_bool "time's up shown" (contains (out ()) "Time's up!")

(** {1 Connected to the rest of the game} *)

let test_timed_game_through_app _ =
  (* Menu: Play, seed 0; answers Beta (30), timeout (0, then Enter), Alpha
     (10) = 40 points, 400 m; then Statistics and Quit. The game should be
     counted, shown, and saved with its timed-out round. *)
  let path = Filename.temp_file "cornellion_timer" ".txt" in
  Fun.protect
    ~finally:(fun () -> Sys.remove path)
    (fun () ->
      let io, out = scripted [ "1"; "0"; ""; "2"; "4" ] in
      App.run_with_pack ~history:path
        ~reader:(reader [ ans "beta" 3.; no_answer; ans "alpha" 4. ])
        io same_pack;
      let o = out () in
      assert_bool "depth shown" (contains o "Total depth: 400");
      assert_bool "stats count the game" (contains o "Games played: 1");
      assert_bool "stats best depth" (contains o "Best depth:   400");
      assert_bool "goodbye" (contains o "Goodbye!");
      match History.load path with
      | Ok [ g ] ->
          assert_equal ~printer:pr_ints [ 30; 0; 10 ] (points_of g);
          assert_equal "(time ran out)" (List.nth (typed_of g) 1);
          assert_equal 400 g.total_depth
      | Ok gs ->
          assert_failure
            (Printf.sprintf "expected 1 saved game, got %d" (List.length gs))
      | Error e -> assert_failure e)

let test_timeout_breaks_clean_run _ =
  (* Clean Run needs every answer accepted, so a timed-out round loses it;
     the same game answered in time earns it. *)
  let play replies =
    let io, _ = scripted [ "" ] in
    Timer.play io (reader replies) (three_rounds ())
  in
  let with_timeout = play [ ans "beta" 1.; no_answer; ans "beta" 1. ] in
  let in_time = play [ ans "beta" 1.; ans "beta" 1.; ans "beta" 1. ] in
  let _, lost = Profile.update Profile.empty with_timeout in
  let _, won = Profile.update Profile.empty in_time in
  assert_bool "first descent either way" (List.mem Profile.First_descent lost);
  assert_bool "timeout loses Clean Run" (not (List.mem Profile.Clean_run lost));
  assert_bool "in time earns Clean Run" (List.mem Profile.Clean_run won)

let suite =
  "timer tests"
  >::: [
         "time_limit" >:: test_time_limit;
         "in_time_boundaries" >:: test_in_time_boundaries;
         "time_out_scores_zero" >:: test_time_out_scores_zero;
         "submit_timed_in_time" >:: test_submit_timed_in_time;
         "submit_timed_at_limit" >:: test_submit_timed_at_limit;
         "submit_timed_late" >:: test_submit_timed_late;
         "time_out_after_game_over" >:: test_time_out_after_game_over;
         "time_out_keeps_old_state" >:: test_time_out_keeps_old_state;
         "play_timed_game" >:: test_play_timed_game;
         "enter_after_timeout_not_scored"
         >:: test_enter_after_timeout_not_scored;
         "play_untimed" >:: test_play_untimed;
         "untimed_reader" >:: test_untimed_reader;
         "play_stops_when_input_ends" >:: test_play_stops_when_input_ends;
         "input_ends_after_timeout" >:: test_input_ends_after_timeout;
         "timed_game_through_app" >:: test_timed_game_through_app;
         "timeout_breaks_clean_run" >:: test_timeout_breaks_clean_run;
       ]

let () = run_test_tt_main suite
