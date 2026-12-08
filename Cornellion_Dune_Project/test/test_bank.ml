(** OUnit tests for the Question bank menu: choosing the default pack and
    loading a custom pack file, played through [App.run] with scripted input.

    Owner: Gavin (gl568). Expected outputs are worked out by hand from the
    small packs written below. *)

open OUnit2
open Cornellion_Dune_Project

(** [contains s sub] is whether [sub] occurs in [s]. *)
let contains s sub =
  let n = String.length sub and h = String.length s in
  let rec loop i = i + n <= h && (String.sub s i n = sub || loop (i + 1)) in
  loop 0

(** [count s sub] is how many times [sub] occurs in [s] (non-overlapping). *)
let count s sub =
  let n = String.length sub and h = String.length s in
  let rec loop i acc =
    if i + n > h then acc
    else if String.sub s i n = sub then loop (i + n) (acc + 1)
    else loop (i + 1) acc
  in
  loop 0 0

(** [run_script inputs] runs the whole app on [inputs] and returns everything
    it printed. *)
let run_script inputs =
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
  App.run io;
  Buffer.contents out

(** [with_pack_file text f] writes [text] to a temporary file, calls [f] with
    its path, and deletes the file afterwards. *)
let with_pack_file text f =
  let path = Filename.temp_file "cornellion_bank" ".txt" in
  let oc = open_out path in
  output_string oc text;
  close_out oc;
  Fun.protect ~finally:(fun () -> Sys.remove path) (fun () -> f path)

(* Two questions, so a game from this pack has 2 rounds. Each question's
   counts total 10: Carnelian 8/10 = 80% is Tourist (10 points) and Touchdown
   1/10 = 10% is Freshman (30 points), since 10% is the Freshman cutoff. *)
let mini_pack =
  "pack: Mini\n\
   question: color\n\
   prompt: Name a color of the Cornell flag\n\
   answer: Carnelian | 8 | Red, Cornell Red\n\
   answer: White | 2\n\
   question: bird\n\
   prompt: Name the bird on the Big Red logo\n\
   answer: Bear | 9 | Big Red Bear\n\
   answer: Touchdown | 1\n"

(* A count of 0 on line 5 is invalid. *)
let bad_pack =
  "pack: Broken\nquestion: q\nprompt: P\nanswer: A | 3\nanswer: B | 0\n"

let test_custom_pack_used_for_next_game _ =
  with_pack_file mini_pack (fun path ->
      (* The question order comes from Pack.select, so type each question's
         answer in that order: "red" (a nickname of Carnelian) for the flag,
         "touchdown" for the bird. *)
      let order =
        match Pack.of_string mini_pack with
        | Ok p -> List.map (fun (q : Pack.question) -> q.id) (Pack.select ~seed:3 ~count:5 p)
        | Error e -> failwith (Pack.error_to_string e)
      in
      let answers =
        List.map (fun id -> if id = "color" then "red" else "touchdown") order
      in
      (* Bank -> Custom -> path; Play -> seed 3 -> two answers; Quit. *)
      let out = run_script ([ "3"; "2"; path; "1"; "3" ] @ answers @ [ "4" ]) in
      assert_bool "loaded message" (contains out "Loaded \"Mini\" (2 questions)");
      assert_bool "two rounds" (contains out "Round 1 of 2");
      assert_bool "no third round" (not (contains out "Round 3"));
      assert_bool "custom prompt shown" (contains out "Cornell flag");
      assert_bool "nickname matched" (contains out "Understood as: Carnelian");
      assert_bool "rare answer matched" (contains out "Understood as: Touchdown");
      (* Carnelian 8/10 = 80% -> 10; Touchdown 1/10 = 10% -> 30; total 40 pts
         = 400 m. *)
      assert_bool "total depth" (contains out "Total depth: 400"))

let test_bad_pack_keeps_default _ =
  with_pack_file bad_pack (fun path ->
      let out = run_script [ "3"; "2"; path; "1"; "0"; ""; ""; ""; ""; ""; "4" ] in
      assert_bool "line-numbered error"
        (contains out "Could not load that pack. Line 5: count must be at least 1");
      assert_bool "still default"
        (contains out "Still using \"Cornell Basics\" (6 questions)");
      assert_bool "default game has 5 rounds" (contains out "Round 5 of 5"))

let test_missing_file _ =
  let out =
    run_script [ "3"; "2"; "/no/such/dir/pack.txt"; "4" ]
  in
  assert_bool "read error" (contains out "Could not load that pack. cannot read pack file");
  assert_bool "still default" (contains out "Still using \"Cornell Basics\"")

let test_blank_path_cancels _ =
  let out = run_script [ "3"; "2"; "   "; "4" ] in
  assert_bool "cancel message" (contains out "No file given. Still using \"Cornell Basics\"")

let test_default_after_custom _ =
  with_pack_file mini_pack (fun path ->
      (* Load Mini, then switch back to Default before playing. *)
      let out =
        run_script
          [ "3"; "2"; path; "3"; "1"; "1"; "0"; ""; ""; ""; ""; ""; "4" ]
      in
      assert_bool "switched back" (contains out "Using the default pack \"Cornell Basics\"");
      assert_bool "default game" (contains out "Round 5 of 5");
      assert_bool "no mini prompt" (not (contains out "Cornell flag")))

let test_custom_pack_persists_across_games _ =
  with_pack_file mini_pack (fun path ->
      let out =
        run_script
          [ "3"; "2"; path; "1"; "1"; "x"; "y"; "1"; "2"; "x"; "y"; "4" ]
      in
      (* Both games come from Mini, so "Round 1 of 2" is printed twice and the
         default pack's 5 rounds never appear. *)
      assert_equal ~printer:string_of_int 2 (count out "Round 1 of 2");
      assert_bool "never 5 rounds" (not (contains out "of 5")))

let test_back_keeps_pack _ =
  with_pack_file mini_pack (fun path ->
      let out = run_script [ "3"; "2"; path; "3"; "3"; "1"; "0"; "x"; "y"; "4" ] in
      assert_bool "still mini" (contains out "Round 1 of 2"))

let test_example_pack_loads _ =
  (* The example pack shipped for players must stay valid. dune runs tests
     from _build/default/test, so the data folder is one level up. *)
  match Pack.load_file "../data/example_custom_pack.txt" with
  | Ok p ->
      assert_equal "CS 3110 Warm-up" (Pack.name p);
      assert_equal ~printer:string_of_int 3 (Pack.size p)
  | Error e -> assert_failure (Pack.error_to_string e)

(* Gaps found by Bisect: the singular "1 question" message, and input ending
   while the game is waiting for a path. *)
let test_one_question_pack _ =
  with_pack_file "question: q\nprompt: P\nanswer: A | 1\n" (fun path ->
      let out = run_script [ "3"; "2"; path; "4" ] in
      assert_bool "singular" (contains out "Loaded \"Untitled pack\" (1 question)."))

let test_eof_at_path_prompt _ =
  let out = run_script [ "3"; "2" ] in
  assert_bool "asked for a path" (contains out "Path to a question pack file");
  assert_bool "nothing loaded" (not (contains out "Loaded"))

let suite =
  "question bank menu"
  >::: [
         "custom_pack_used_for_next_game" >:: test_custom_pack_used_for_next_game;
         "bad_pack_keeps_default" >:: test_bad_pack_keeps_default;
         "missing_file" >:: test_missing_file;
         "blank_path_cancels" >:: test_blank_path_cancels;
         "default_after_custom" >:: test_default_after_custom;
         "custom_pack_persists_across_games" >:: test_custom_pack_persists_across_games;
         "back_keeps_pack" >:: test_back_keeps_pack;
         "example_pack_loads" >:: test_example_pack_loads;
         "one_question_pack" >:: test_one_question_pack;
         "eof_at_path_prompt" >:: test_eof_at_path_prompt;
       ]

let () = run_test_tt_main suite
