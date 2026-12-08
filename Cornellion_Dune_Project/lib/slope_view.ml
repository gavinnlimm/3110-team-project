let slope_rows = 8
let bear = "@(o.o)@"

let bear_row ~depth ~max_depth =
  if max_depth <= 0 || depth <= 0 then 0
  else if depth >= max_depth then slope_rows - 1
  else depth * (slope_rows - 1) / max_depth

let render_slope ~depth ~max_depth =
  let row = bear_row ~depth ~max_depth in
  (* [step r] is step [r] of the slope, three columns further right than the
     step above it, with the bear on it if [r] is the bear's row. *)
  let step r =
    let ground = String.make (2 + (r * 3)) ' ' ^ "\\__" in
    if r = row then ground ^ "  " ^ bear ^ "  " ^ string_of_int depth ^ " m"
    else ground
  in
  String.concat "\n"
    ([ "  McGraw Tower"; "  |" ]
    @ List.init slope_rows step
    @ [ String.make (2 + (slope_rows * 3)) ' ' ^ "West Campus" ])

let render_breakdown (g : Terminal.game_results) =
  let rounds = g.rounds in
  (* [count_tier t] is how many rounds landed in tier [t]. *)
  let count_tier t =
    List.length
      (List.filter
         (fun (r : Terminal.round_result) ->
           Scoring.tier_of_points r.points = Some t)
         rounds)
  in
  let misses =
    List.length
      (List.filter
         (fun (r : Terminal.round_result) ->
           Scoring.tier_of_points r.points = None)
         rounds)
  in
  let tier_lines =
    List.map
      (fun t ->
        Printf.sprintf "    %-14s %d" (Scoring.string_of_tier t ^ ":")
          (count_tier t))
      (List.rev Scoring.all_tiers)
  in
  let rating =
    match Scoring.band rounds with
    | Some t -> Scoring.string_of_tier t
    | None -> "(no rounds)"
  in
  (* [better best r] keeps whichever of [best] and [r] scored more, the
     earlier one on ties. *)
  let better best (r : Terminal.round_result) =
    match best with
    | Some (b : Terminal.round_result) when b.points >= r.points -> best
    | _ -> if r.points > 0 then Some r else best
  in
  let best_line =
    match List.fold_left better None rounds with
    | Some r ->
        let name =
          match r.understood_as with
          | Some s -> s
          | None -> r.typed
        in
        let label =
          match Scoring.tier_of_points r.points with
          | Some t -> Scoring.string_of_tier t
          | None -> "?"
        in
        Printf.sprintf "  Best answer: %s (%s, %d pts)" name label r.points
    | None -> "  Best answer: none accepted"
  in
  String.concat "\n"
    ([ "  Score breakdown" ]
    @ tier_lines
    @ [
        Printf.sprintf "    %-14s %d" "Misses:" misses;
        "";
        Printf.sprintf "  Total score: %d   Depth: %d m   Rating: %s"
          (Scoring.total_score rounds) (Scoring.depth rounds) rating;
        best_line;
      ])

let render_popup ?(width = 72) a =
  let lines =
    [ "* ACHIEVEMENT UNLOCKED *"; Profile.name a; Profile.description a ]
  in
  let inner = List.fold_left (fun m s -> max m (String.length s)) 0 lines in
  let box_width = inner + 4 in
  let indent = String.make (max 0 (width - box_width)) ' ' in
  let border = indent ^ "+" ^ String.make (inner + 2) '-' ^ "+" in
  (* [boxed s] is [s] padded to the box's inside width, between side bars. *)
  let boxed s =
    indent ^ "| " ^ s ^ String.make (inner - String.length s) ' ' ^ " |"
  in
  String.concat "\n" ((border :: List.map boxed lines) @ [ border ])

let render_profile (p : Profile.t) =
  let checklist =
    List.map
      (fun a ->
        let mark = if List.mem a p.achievements then "[x]" else "[ ]" in
        Printf.sprintf "  %s %-20s %s" mark (Profile.name a)
          (Profile.description a))
      Profile.all_achievements
  in
  String.concat "\n"
    ([
       "========================================";
       "            Your Profile";
       "========================================";
       "";
       Printf.sprintf "  Games played:  %d" p.games_played;
       Printf.sprintf "  High score:    %d" p.high_score;
       Printf.sprintf "  Average score: %.2f" (Profile.average_score p);
       Printf.sprintf "  Best depth:    %d m" p.best_depth;
       Printf.sprintf "  Average depth: %.2f m" (Profile.average_depth p);
       "";
       Printf.sprintf "  Achievements (%d of %d)"
         (List.length p.achievements)
         (List.length Profile.all_achievements);
     ]
    @ checklist
    @ [ "========================================" ])
