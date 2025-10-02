(*
  types.ml
  =========
  Central type definitions for ft_ality

  Read me first if you're new to OCaml or functional programming!

  Why do we start with types?
  ---------------------------
  - Types are our “vocabulary” for the problem.
  - Once we name things clearly (directions, buttons, inputs, combos, rules),
    the rest of the code becomes simpler and safer, because the compiler
    will help us avoid mismatches.

  Tip for beginners:
  - In OCaml, a `type` does NOT execute anything. It just defines shapes of data.
  - We’ll later write functions that *consume* or *produce* values of these types.
*)

(* ============================= *)
(* 1) Directions (the D-pad)     *)
(* ============================= *)
(*
  A direction is one of four possible values.
  These are logical directions as used in the grammar (“Left”, not
  the literal left-arrow key from your keyboard).

  Example values:
    - Up
    - Left

  You will usually see directions wrapped inside `Dir` (see `game_input` below).
*)
type direction =
  | Up
  | Down
  | Left
  | Right


(* ============================= *)
(* 2) Attack / action buttons    *)
(* ============================= *)
(*
  These are the game actions that are NOT movement:
    - FP / BP / FK / BK are the classic fighting-game buttons.
    - Block, Tag, Throw, FlipStance are utility actions.

  These names match the grammar tokens, e.g. “[FP]”, “[BP]”, “Block”, etc.
*)
type attack_button =
  | FP          (* Front Punch *)
  | BP          (* Back  Punch *)
  | FK          (* Front Kick  *)
  | BK          (* Back  Kick  *)
  | Block
  | Tag
  | Throw
  | FlipStance


(* ============================= *)
(* 3) Game inputs (grammar side) *)
(* ============================= *)
(*
  A *game_input* is exactly one logical input that can appear on the LEFT
  side of a grammar rule. It is either a direction OR a button.

  Examples (values of this type):
    - Dir Left
    - Dir Down
    - Btn FP
    - Btn Block
*)
type game_input =
  | Dir of direction
  | Btn of attack_button


(* ============================= *)
(* 4) Grammar structure          *)
(* ============================= *)
(*
  A combo is a sequence of game inputs. The RIGHT side of a rule is a
  human-readable move title.

  Example grammar line (as text):
    [BP] [FP] -> Saibot Blast (Noob Saibot)

  In our types, the LEFT side would be:
    [BP] [FP]  ~>  [ Btn BP; Btn FP ]  : combo

  And the RIGHT side would be:
    "Saibot Blast (Noob Saibot)"      : move_title
*)

(* One step in a combo (alias for readability). *)
type combo_step = game_input

(* A combo is an ordered list of steps. *)
type combo = combo_step list

(* The descriptive name shown for a matched rule. *)
type move_title = string

(* A grammar rule: when `combo` is entered, we recognize `move`. *)
type rule = {
  combo : combo;
  move  : move_title;
}


(* ============================= *)
(* 5) Physical inputs (real keys) *)
(* ============================= *)
(*
  IMPORTANT distinction:
  - `game_input` (above) is WHAT the grammar means (Left, [FP], …).
  - `physical_key` (here) is HOW the player actually types it (“left”, “d”, …).
    We keep them separate on purpose:
      - Grammar stays clean and platform-independent.
      - Key mapping can be computed automatically from the grammar and may vary.

  Example physical keys (strings):
    "left", "right", "up", "down", "d", "x", "q", "a", ...
*)
type physical_key = string

(*
  A keymap connects a logical game input to the concrete physical key string.

  Example pair:
    (Btn BP, "d")

  A full keymap is just a list of such pairs:
    [
      (Btn BP, "d");
      (Btn FP, "x");
      (Dir Left, "left");
      ...
    ]

  Later in the project, we will *compute* this keymap from the grammar rules,
  as required by the subject (no hardcoding per grammar file).
*)
type keymap = (game_input * physical_key) list
