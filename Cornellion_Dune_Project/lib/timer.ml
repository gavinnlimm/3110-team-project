(** Timed rounds. See [timer.mli] for when rounds are timed and why we use
    [Unix.select]. *)

type reply =
  | Answered of string * float
  | Timed_out
  | Ended

type reader = {
  timed : bool;
  read : unit -> reply;
}

(** {1 Readers} *)

let untimed (io : Terminal.io) =
  {
    timed = false;
    read =
      (fun () ->
        match io.read_line () with
        | None -> Ended
        | Some line -> Answered (line, 0.));
  }

(** [wait_on_stdin ()] waits up to [Session.time_limit] seconds for a line on
    standard input. [Unix.select] returns as soon as a full line is ready
    (terminals deliver input a line at a time) or the time is up. A signal can
    interrupt it early, so it then waits again for whatever time is left. *)
let wait_on_stdin () =
  let start = Unix.gettimeofday () in
  let rec wait () =
    let left = Session.time_limit -. (Unix.gettimeofday () -. start) in
    if left <= 0. then Timed_out
    else
      match Unix.select [ Unix.stdin ] [] [] left with
      | [], _, _ -> Timed_out
      | _ -> (
          match read_line () with
          | line -> Answered (line, Unix.gettimeofday () -. start)
          | exception End_of_file -> Ended)
      | exception Unix.Unix_error (Unix.EINTR, _, _) -> wait ()
  in
  wait ()

(** [stopwatch io] waits for [io]'s next line with no way to interrupt it, and
    reports how long it took, so [Session] can still refuse a late answer. *)
let stopwatch (io : Terminal.io) () =
  let start = Unix.gettimeofday () in
  match io.read_line () with
  | None -> Ended
  | Some line -> Answered (line, Unix.gettimeofday () -. start)

let terminal (io : Terminal.io) =
  if not (Unix.isatty Unix.stdin) then untimed io
  else if Sys.win32 then { timed = true; read = stopwatch io }
  else { timed = true; read = wait_on_stdin }

(** {1 Playing a game} *)

let show_prompt (io : Terminal.io) r p =
  let screen = Terminal.render_prompt p in
  Terminal.print_screen io
    (if r.timed then
       screen ^ Printf.sprintf " (%.0f seconds)" Session.time_limit
     else screen)

let show_no_points (io : Terminal.io) message =
  Terminal.print_screen io
    (String.concat "\n" [ ""; "  " ^ message; "  Points: 0"; "" ])

let play (io : Terminal.io) r session =
  let rec loop s =
    match Session.current_prompt s with
    | None -> Session.results s
    | Some p -> (
        show_prompt io r p;
        match r.read () with
        | Ended -> Session.results s
        | Answered (typed, elapsed) ->
            let feedback, s' = Session.submit_timed s ~elapsed typed in
            if Session.in_time elapsed then
              Terminal.print_screen io (Terminal.render_feedback feedback)
            else
              show_no_points io
                (Printf.sprintf
                   "Too late! That answer took %.1f seconds; the limit is %.0f."
                   elapsed Session.time_limit);
            loop s'
        | Timed_out -> (
            let _, s' = Session.time_out s in
            show_no_points io
              (Printf.sprintf "Time's up! No answer within %.0f seconds."
                 Session.time_limit);
            io.print_line "Press Enter to continue.";
            match io.read_line () with
            | None -> Session.results s'
            | Some _ -> loop s'))
  in
  loop session
