(** Cornell Krillion executable entry point.

    {2 Ownership}
    - Primary: Ryan (rls494) — terminal + integration
    - Backup: Colin (czt4)

    {2 Status}
    Starts the interactive [App] loop on real stdin/stdout, saving finished
    games to [History.default_path ()] (override with the [CORNELLION_HISTORY]
    environment variable). Rounds are timed by [Timer.terminal] when stdin is a
    terminal.

    Keep this file thin; optional CLI flags (seed, pack path, history path)
    can be added later without putting game logic here.

    See [docs/FUTURE_WORK.md]. *)

open Cornellion_Dune_Project

let () =
  App.run ~history:(History.default_path ())
    ~reader:(Timer.terminal Terminal.stdio)
    Terminal.stdio
