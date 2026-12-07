(** Unit tests for answer normalization, edit distance, exact matching, and
    conservative fuzzy matching. *)

open OUnit2
open Cornellion_Dune_Project

(** {1 Fixtures and helpers} *)

let prompt : Pack.prompt_entry =
  {
    text = "Name a Cornell dining hall";
    answers =
      [
        {
          canonical = "Okenshields";
          aliases = [ "Okies" ];
          points = 5;
          rarity_label = "Common";
        };
      ];
  }

let pack_of text =
  match Pack.of_string text with
  | Ok p -> p
  | Error e -> assert_failure ("Invalid test pack: " ^ Pack.error_to_string e)

let question pack id =
  match Pack.find pack id with
  | Some q -> q
  | None -> assert_failure ("Missing question: " ^ id)

let default_question id = question (Pack.default ()) id

let canonical_of q typed =
  Option.map
    (fun (a : Pack.answer) -> a.canonical)
    (Matcher.find_question_answer q typed)

let legacy_canonical typed =
  Option.map
    (fun (a : Pack.answer_entry) -> a.canonical)
    (Matcher.find_answer prompt typed)

let assert_match expected q typed =
  assert_equal
    ~msg:("Matching input: " ^ typed)
    ~printer:(function
      | None -> "None"
      | Some s -> "Some " ^ s)
    expected (canonical_of q typed)

let assert_distance expected s t =
  assert_equal
    ~msg:(Printf.sprintf "Distance between %S and %S" s t)
    ~printer:string_of_int expected
    (Matcher.edit_distance s t)

(** {1 Original matching tests} *)

let test_valid _ =
  assert_equal (Some "Okenshields") (legacy_canonical "Okenshields")

let test_invalid _ = assert_equal None (legacy_canonical "McDonalds")

let test_capitalization _ =
  assert_equal (Some "Okenshields") (legacy_canonical "oKeNsHiElDs")

let test_whitespace _ =
  assert_bool "Extra whitespace should be ignored"
    (Matcher.matches_alias "  UPSON   Hall  " "Upson Hall")

let test_alias _ = assert_equal (Some "Okenshields") (legacy_canonical "okies")

let test_whitespace_answer _ =
  assert_equal (Some "Okenshields") (legacy_canonical "  Okenshields  ")

let test_empty _ = assert_equal None (legacy_canonical "")

let test_punctuation _ =
  assert_bool "Punctuation should be ignored"
    (Matcher.matches_alias "O'kenshields" "Okenshields")

(** {1 Normalization edge cases} *)

let test_normalize _ =
  assert_equal "upson hall" (Matcher.normalize "  UPSON \t Hall  ");

  assert_equal "zincks night" (Matcher.normalize "Zinck's Night");

  assert_equal "104west" (Matcher.normalize "104West!")

let test_empty_normalized_input _ =
  let q = default_question "dining-hall" in
  List.iter (assert_match None q) [ ""; "   "; "!!!"; "\t\n" ]

let test_empty_alias _ =
  assert_bool "Empty strings should not match"
    (not (Matcher.matches_alias "" ""))

(** {1 Edit distance} *)

let test_distance_identical _ = assert_distance 0 "becker" "becker"
let test_distance_insertion _ = assert_distance 1 "becker" "beckerr"
let test_distance_deletion _ = assert_distance 1 "becker" "beckr"
let test_distance_substitution _ = assert_distance 1 "becker" "beckir"
let test_distance_transposition _ = assert_distance 1 "becker" "bekcer"
let test_distance_two_edits _ = assert_distance 2 "becker" "baker"

let test_distance_empty _ =
  assert_distance 0 "" "";
  assert_distance 3 "" "abc";
  assert_distance 3 "abc" ""

let test_distance_symmetry _ =
  assert_equal
    (Matcher.edit_distance "becker" "baker")
    (Matcher.edit_distance "baker" "becker")

(** {1 Fuzzy matching against the real question bank} *)

let test_becker_typos _ =
  let q = default_question "dining-hall" in
  List.iter
    (assert_match (Some "Becker House Dining") q)
    [ "Bekcer"; "Beckr"; "Beckerr"; "Beckir" ]

let test_baker_not_becker _ =
  let q = default_question "dining-hall" in
  assert_match None q "Baker"

let test_okenshields_typos _ =
  let q = default_question "dining-hall" in
  List.iter
    (assert_match (Some "Okenshields") q)
    [ "Okensheilds"; "Okenshilds"; "Okenshildz" ]

let test_morrison_typo _ =
  let q = default_question "dining-hall" in
  assert_match (Some "Morrison Dining") q "Morrsion";
  assert_match (Some "Morrison Dining") q "Morisson"

let test_upson_typo _ =
  let q = default_question "engineering-quad" in
  assert_match (Some "Upson Hall") q "Uposn"

let test_short_names_are_strict _ =
  let q = default_question "dining-hall" in
  assert_match (Some "Cook House Dining") q "Cook";
  assert_match None q "Colk";

  let q = default_question "college" in
  assert_match None q "CIB";
  assert_match None q "AAB";
  assert_match None q "ILP"

let test_numeric_mismatch _ =
  let q = default_question "north-campus-dorm" in
  List.iter (assert_match None q)
    [ "Low Rise 8"; "Low Rise 9"; "LR8"; "High Rise 6" ]

let test_number_word_mismatch _ =
  let q = default_question "north-campus-dorm" in
  assert_match None q "Low Rise Nine";
  assert_match None q "Low Rise Five";
  assert_match None q "High Rise Six"

let test_numeric_exact_match _ =
  let q = default_question "north-campus-dorm" in
  assert_match (Some "Low Rise 7") q "Low Rise 7";
  assert_match (Some "Low Rise 7") q "LR7";
  assert_match (Some "Low Rise 7") q "Low Rise Seven"

let test_numeric_typo_same_number _ =
  let q = default_question "north-campus-dorm" in
  assert_match (Some "Low Rise 7") q "Low Rize 7"

(** {1 Custom packs for isolated matching behavior} *)

let similar_names_pack =
  pack_of
    {|pack: Similar names

question: names
prompt: Name a person
answer: Becker | 10 | Beck
answer: Baker | 5
|}

let test_exact_match_priority _ =
  let q = question similar_names_pack "names" in
  assert_match (Some "Becker") q "Becker";
  assert_match (Some "Baker") q "Baker";

  (* An exact short alias must win over any approximate match. *)
  assert_match (Some "Becker") q "Beck"

let test_ambiguous_fuzzy_match _ =
  let q = question similar_names_pack "names" in
  assert_match None q "Beaker"

let test_unique_fuzzy_match _ =
  let q = question similar_names_pack "names" in
  assert_match (Some "Becker") q "Bekcer";
  assert_match (Some "Baker") q "Bakre"

let test_same_answer_aliases_not_ambiguous _ =
  let p =
    pack_of
      {|question: dining
prompt: Name a dining hall
answer: Okenshields | 10 | Okenshield, Okenshield's
|}
  in
  let q = question p "dining" in
  assert_match (Some "Okenshields") q "Okensheild"

let test_normalized_exact_collision _ =
  let p =
    pack_of
      {|question: names
prompt: Name a person
answer: O'Neil | 10
answer: ONeil | 5
|}
  in
  let q = question p "names" in
  assert_match None q "oneil"

(** [test_length_thresholds ctx] verifies that names of length 1-4 permit no
    edits, names of length 5-7 permit one edit, and names of length 8 or greater
    permit two edits. *)
let test_length_thresholds _ =
  let p =
    pack_of
      {|question: words
prompt: Name a word
answer: Cook | 10
answer: Becker | 10
answer: Morrison | 10
answer: Okenshields | 10
|}
  in
  let q = question p "words" in

  (* Four characters: no edits allowed. *)
  assert_match None q "Colk";

  (* Six characters: one edit allowed, not two. *)
  assert_match (Some "Becker") q "Bekcer";
  assert_match None q "Baker";

  (* Eight characters: two edits allowed, not three. *)
  assert_match (Some "Morrison") q "Morrsion";
  assert_match (Some "Morrison") q "Morisson";
  assert_match None q "Morxyzson";

  (* Eleven characters: two edits allowed, not three. *)
  assert_match (Some "Okenshields") q "Okenshildz";
  assert_match None q "Okenshildxyz"

let test_exact_beats_fuzzy _ =
  let p =
    pack_of
      {|question: names
prompt: Name a person
answer: Becker | 10
answer: Becket | 5
|}
  in
  let q = question p "names" in

  (* Becker occurs first but Becket is the exact answer. *)
  assert_match (Some "Becket") q "Becket"

let test_legacy_fuzzy_matching _ =
  assert_equal (Some "Okenshields") (legacy_canonical "Okensheilds")

(** {1 Test suite} *)

let suite =
  "matcher"
  >::: [
         "valid" >:: test_valid;
         "invalid" >:: test_invalid;
         "capitalization" >:: test_capitalization;
         "whitespace" >:: test_whitespace;
         "alias" >:: test_alias;
         "whitespace_answer" >:: test_whitespace_answer;
         "empty" >:: test_empty;
         "punctuation" >:: test_punctuation;
         "normalize" >:: test_normalize;
         "empty_normalized_input" >:: test_empty_normalized_input;
         "empty_alias" >:: test_empty_alias;
         "distance_identical" >:: test_distance_identical;
         "distance_insertion" >:: test_distance_insertion;
         "distance_deletion" >:: test_distance_deletion;
         "distance_substitution" >:: test_distance_substitution;
         "distance_transposition" >:: test_distance_transposition;
         "distance_two_edits" >:: test_distance_two_edits;
         "distance_empty" >:: test_distance_empty;
         "distance_symmetry" >:: test_distance_symmetry;
         "becker_typos" >:: test_becker_typos;
         "baker_not_becker" >:: test_baker_not_becker;
         "okenshields_typos" >:: test_okenshields_typos;
         "morrison_typo" >:: test_morrison_typo;
         "upson_typo" >:: test_upson_typo;
         "short_names_are_strict" >:: test_short_names_are_strict;
         "numeric_mismatch" >:: test_numeric_mismatch;
         "number_word_mismatch" >:: test_number_word_mismatch;
         "numeric_exact_match" >:: test_numeric_exact_match;
         "numeric_typo_same_number" >:: test_numeric_typo_same_number;
         "exact_match_priority" >:: test_exact_match_priority;
         "ambiguous_fuzzy_match" >:: test_ambiguous_fuzzy_match;
         "unique_fuzzy_match" >:: test_unique_fuzzy_match;
         "same_answer_aliases_not_ambiguous"
         >:: test_same_answer_aliases_not_ambiguous;
         "normalized_exact_collision" >:: test_normalized_exact_collision;
         "length_thresholds" >:: test_length_thresholds;
         "exact_beats_fuzzy" >:: test_exact_beats_fuzzy;
         "legacy_fuzzy_matching" >:: test_legacy_fuzzy_matching;
       ]

let () = run_test_tt_main suite
