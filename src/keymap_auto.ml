(*
  keymap_auto.ml
  ==============

  Purpose:
  --------
  Compute a deterministic keymap *automatically* from the actual
  game inputs that appear in the grammar rules.

  Why is this important?
  ----------------------
  - The subject forbids hardcoding keymaps.
  - We must detect which logical inputs (Dir/Btn) are *actually used*,
    then assign them to physical keys in a consistent, predictable way.
  - If a grammar never uses [FK], we don’t assign a physical key for it.

  Policy for mapping:
  -------------------
  - Directions: fixed mapping
      Up    -> "up"
      Down  -> "down"
      Left  -> "left"
      Right -> "right"
  - Buttons: fixed preference order
      Block -> "q"
      FlipStance -> "w"
      Tag   -> "e"
      Throw -> "a"
      BK    -> "s"
      BP    -> "d"
      FK    -> "z"
      FP    -> "x"

  In other words: we only create entries for game inputs that
  actually appear in the loaded rules, and we map them according
  to these tables.
*)


(* ------------------------------------------------------------ *)
(* 1) Helper: add_unique                                        *)
(* ------------------------------------------------------------ *)
(*
  Add x to list xs only if it isn’t already there
  (according to equality function `eq`).
  Useful for collecting unique game inputs.
*)
let add_unique eq x xs =
  if List.exists (fun y -> eq x y) xs then xs else x :: xs


(* ------------------------------------------------------------ *)
(* 2) Collect all game_inputs used in the rules                 *)
(* ------------------------------------------------------------ *)
(*
  For each rule’s combo, collect all game_input elements.
  We return a flat list with duplicates removed.
*)
let collect_game_inputs (rules : Types.rule list) : Types.game_input list =
  let add_combo acc (c : Types.combo) =
    List.fold_left (fun a gi -> add_unique (=) gi a) acc c
  in
  List.fold_left (fun acc r -> add_combo acc r.Types.combo) [] rules


(* ------------------------------------------------------------ *)
(* 3) Separate directions vs. buttons                           *)
(* ------------------------------------------------------------ *)
(*
  These make it easier to apply different preference lists.
*)
let dirs_present inputs =
  List.filter (function Types.Dir _ -> true | _ -> false) inputs

let btns_present inputs =
  List.filter (function Types.Btn _ -> true | _ -> false) inputs


(* ------------------------------------------------------------ *)
(* 4) Fixed preference tables                                   *)
(* ------------------------------------------------------------ *)
(*
  These are the canonical assignments of game_inputs to
  physical keys. Only inputs that are present will be kept.
*)
let dir_pref : Types.keymap = [
  (Types.Dir Types.Up,    "up");
  (Types.Dir Types.Down,  "down");
  (Types.Dir Types.Left,  "left");
  (Types.Dir Types.Right, "right");
]

let btn_pref : Types.keymap = [
  (Types.Btn Types.Block,      "q");
  (Types.Btn Types.FlipStance, "w");
  (Types.Btn Types.Tag,        "e");
  (Types.Btn Types.Throw,      "a");
  (Types.Btn Types.BK,         "s");
  (Types.Btn Types.BP,         "d");
  (Types.Btn Types.FK,         "z");
  (Types.Btn Types.FP,         "x");
]


(* ------------------------------------------------------------ *)
(* 5) pick : filter preference list by presence                 *)
(* ------------------------------------------------------------ *)
(*
  pick pref present
  -----------------
  Given a preference list (dir_pref or btn_pref) and a set of
  actually present game_inputs, return only the pairs (gi, pk)
  where gi is present.
  Order is preserved by reversing at the end (since we fold_left).
*)
let pick (pref : Types.keymap) (present : Types.game_input list) : Types.keymap =
  pref
  |> List.fold_left (fun acc (gi, pk) ->
       if List.exists ((=) gi) present then (gi, pk) :: acc else acc)
       []
  |> List.rev


(* ------------------------------------------------------------ *)
(* 6) Public API: compute_keymap                                *)
(* ------------------------------------------------------------ *)
(*
  Input:  rules (list of grammar rules)
  Output: a Types.keymap mapping only the game_inputs that appear

  Algorithm:
    1. Collect all game_inputs from all rules.
    2. Split them into directions and buttons.
    3. For each group, filter the preference table accordingly.
    4. Concatenate both results.
*)
let compute_keymap (rules : Types.rule list) : Types.keymap =
  let inputs   = collect_game_inputs rules in
  let km_dirs  = pick dir_pref (dirs_present inputs) in
  let km_btns  = pick btn_pref (btns_present inputs) in
  km_dirs @ km_btns

  (* ✨ Beginner takeaway:

This module does not know about parsing or playing.

It just ensures: “These logical inputs exist in the grammar → assign them consistent physical keys.”

That way, the rest of the code can trust that every used game_input has a valid physical_key. *)