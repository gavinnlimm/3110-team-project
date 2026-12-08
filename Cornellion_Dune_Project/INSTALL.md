# Installing and running Cornellion

Cornellion (Cornell Krillion) is a terminal word game written in OCaml. These
steps take you from downloading the code to playing a game.

## Supported setup

- **Operating systems:** macOS and Linux. On Windows, use WSL (Ubuntu); the
  timed rounds read the keyboard with `Unix.select`, which does not work in a
  native Windows terminal.
- **OCaml:** 5.3.0 (any OCaml 5.x should work).
- **Build tool:** dune 3.24 or newer (the project declares `(lang dune 3.24)`).
- **Libraries:** `ounit2` for the tests. The game also uses OCaml's built-in
  `unix` library, which comes with OCaml. There are no other system
  dependencies, data downloads, or external services.

**Tested by:** Gavin Lim (gl568), on macOS 26.6.2, with OCaml 5.3.0 and dune
3.24.2, using a fresh clone and a fresh OPAM switch, on December 7, 2026. Every
step worked as written: all 200 tests passed and the example in section 6
matched exactly. No changes were needed.

## 1. Install OPAM

If you don't have OPAM yet:

- macOS: `brew install opam`
- Ubuntu / WSL: `sudo apt update && sudo apt install opam`

Then initialize it once:

```bash
opam init -y
eval $(opam env)
```

## 2. Create a fresh switch and install packages

```bash
opam switch create cornellion 5.3.0
eval $(opam env --switch=cornellion)
opam install -y dune ounit2
```

Check that dune is new enough (it must print 3.24 or higher):

```bash
dune --version
```

If it is older, run `opam update && opam upgrade -y dune`.

## 3. Get the code

Unzip the submitted `source.zip`, or clone the repository:

```bash
git clone https://github.com/gavinnlimm/3110-team-project.git
```

**Run every command below from the `Cornellion_Dune_Project/` folder** (the
folder that contains `dune-project`). The question data in `data/` is included;
nothing else needs to be downloaded.

## 4. Build and test

```bash
dune build
dune test
```

`dune test` runs 200 tests in 8 suites. Each suite prints a line like
`Ran: 30 tests` followed by `OK`.

## 5. Play

```bash
dune exec Cornellion_Dune_Project
```

(`dune exec ./bin/main.exe` also works.) The main menu has four choices:
1) Play, 2) Statistics, 3) Question bank, 4) Quit. Each round gives you 20
seconds to type an answer and press Enter. Rarer answers score more points.

Finished games are saved to `~/.cornellion_history`. To keep a separate history
while trying the game, set a different file first, for example:

```bash
CORNELLION_HISTORY=/tmp/cornellion_try dune exec Cornellion_Dune_Project
```

## 6. A short example to try

This plays a game on the small example pack in `data/example_custom_pack.txt`,
so the answers and scores are known in advance. Type each line below when the
game asks for input:

| Type | What it does |
|---|---|
| `3` | Opens the Question bank menu |
| `2` | Chooses Custom bank |
| `data/example_custom_pack.txt` | Loads the example pack. It prints: `Loaded "CS 3110 Warm-up" (3 questions).` |
| `1` | Play |
| `5` | Seed 5 |
| `lazy` | Round 1, "Name an OCaml keyword": Grad Student, 85 points |
| `unit` | Round 2, "Name a built-in OCaml type": Upperclassman, 60 points |
| `red black tree` | Round 3, "Name a data structure from CS 3110": Upperclassman, 60 points |
| `2` | Statistics |
| `4` | Quit |

**What should happen:** the results screen lists the three rounds with
85 + 60 + 60 = 205 points and `Total depth: 2050`. Next, the slope picture
shows the bear part way down Libe Slope, followed by a breakdown of the answers
by tier. Statistics then shows `Games played: 1` and `Best depth: 2050`.

The same seed always gives the same questions in the same order, so you can
repeat this exactly. To try the default Cornell questions instead, choose Play
straight from the main menu and enter any seed. For example, answer a dining
hall prompt with `okies` (a nickname for Okenshields).
