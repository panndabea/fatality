(*
  keymap.ml
  =========

  Purpose
  -------
  This module manages the "keymap" layer:
    - It knows how to translate between physical keys (typed by the user)
      and logical game inputs (from the grammar).
    - It also provides small helpers for parsing user input lines,
      rendering combos back into readable strings, and printing tables.

  Important distinction:
    - Grammar side = game_input (e.g. Btn BP, Dir Left).
    - User side    = physical_key (e.g. "d", "left").

  The job of this module is to connect those two.
*)


(* ------------------------------------------------------------------ *)
(* 0) A default table (for now).                                      *)
(* ------------------------------------------------------------------ *)
(*
  This table is currently static: it pairs logical game_inputs with
  hardcoded physical keys. In the final project, we will compute
  this table automatically from the grammar (see keymap_auto.ml).
*)
let table : Types.keymap = [
  (* Buttons *)
  (Types.Btn Types.Block,      "q");
  (Types.Btn Types.FlipStance, "w");
  (Types.Btn Types.Tag,        "e");
  (Types.Btn Types.Throw,      "a");
  (Types.Btn Types.BK,         "s");
  (Types.Btn Types.BP,         "d");
  (Types.Btn Types.FK,         "z");
  (Types.Btn Types.FP,         "x");
  (* Directions *)
  (Types.Dir Types.Up,         "up");
  (Types.Dir Types.Down,       "down");
  (Types.Dir Types.Left,       "left");
  (Types.Dir Types.Right,      "right");
]


(* ------------------------------------------------------------------ *)
(* 1) Lexing: split a line into raw tokens                            *)
(* ------------------------------------------------------------------ *)
(*
  When the user types something like:
    "d x left"
  we need to split this into tokens:
    ["d"; "x"; "left"]

  This is done by skipping spaces and extracting words.
*)

let is_space_char (c : char) =
  c = ' ' || c = '\t' || c = '\n' || c = '\r'

let rec skip_spaces s i =
  if i < String.length s && is_space_char s.[i]
  then skip_spaces s (i + 1)
  else i

let read_token s i =
  if i >= String.length s then None
  else
    let rec span j =
      if j < String.length s && not (is_space_char s.[j])
      then span (j + 1)
      else j
    in
    let j = span i in
    Some (String.sub s i (j - i), j)

let next_token_from s i =
  let i' = skip_spaces s i in
  read_token s i'

let tokenize_by_whitespace s =
  let rec loop i acc =
    match next_token_from s i with
    | None -> List.rev acc
    | Some (tok, j) -> loop j (tok :: acc)
  in
  loop 0 []


(* ------------------------------------------------------------------ *)
(* 2) Lookup: physical -> game_input                                  *)
(* ------------------------------------------------------------------ *)
(*
  Given a physical key (like "d"), find the corresponding game_input
  (like Btn BP), if it exists.
*)
let rec game_input_of_key (km : Types.keymap) (k : Types.physical_key)
  : Types.game_input option =
  match km with
  | [] -> None
  | (gi, pk) :: rest ->
      if pk = k then Some gi else game_input_of_key rest k


(* ------------------------------------------------------------------ *)
(* 3) Conversion: tokens -> combo                                     *)
(* ------------------------------------------------------------------ *)
(*
  map_single_key : check one token
    - If known, return Ok game_input
    - If unknown, return Error "badtoken"

  keys_to_combo : check all tokens
    - Collect successes in one list
    - Collect failures in another list
    - Return Ok combo if no errors, otherwise Error [bad tokens]

  line_to_combo : helper for directly handling a string line.
*)

let map_single_key (km : Types.keymap) (k : string)
  : (Types.game_input, string) result =
  match game_input_of_key km k with
  | Some gi -> Ok gi
  | None    -> Error k

let keys_to_combo (km : Types.keymap) (keys : string list)
  : (Types.combo, string list) result =
  let step (oks, errs) k =
    match map_single_key km k with
    | Ok gi   -> (gi :: oks, errs)
    | Error u -> (oks, u  :: errs)
  in
  let oks_rev, errs_rev = List.fold_left step ([], []) keys in
  if errs_rev = [] then Ok (List.rev oks_rev)
  else Error (List.rev errs_rev)

let line_to_combo (km : Types.keymap) (line : string)
  : (Types.combo, string list) result =
  tokenize_by_whitespace line |> keys_to_combo km


(* ------------------------------------------------------------------ *)
(* 4) Pretty-printing: render logical inputs as strings               *)
(* ------------------------------------------------------------------ *)
(*
  These helpers turn our typed values back into human-readable labels.
  Example:
    combo [Btn BP; Dir Left]
    becomes "[BP] Left"
*)

let label_direction = function
  | Types.Up    -> "Up"
  | Types.Down  -> "Down"
  | Types.Left  -> "Left"
  | Types.Right -> "Right"

let label_button = function
  | Types.FP -> "[FP]"
  | Types.BP -> "[BP]"
  | Types.FK -> "[FK]"
  | Types.BK -> "[BK]"
  | Types.Block      -> "Block"
  | Types.Tag        -> "Tag"
  | Types.Throw      -> "Throw"
  | Types.FlipStance -> "Flip Stance"

let label_game_input = function
  | Types.Dir d -> label_direction d
  | Types.Btn b -> label_button b

let render_combo (c : Types.combo) : string =
  c |> List.map label_game_input |> String.concat " "


(* ------------------------------------------------------------------ *)
(* 5) Help / Printing tables and examples                             *)
(* ------------------------------------------------------------------ *)
(*
  These are helpers for showing the user which physical keys exist
  and how they map to logical grammar inputs.
*)

let sort_by_physical (km : Types.keymap) : Types.keymap =
  List.sort (fun (_,a) (_,b) -> String.compare a b) km

let print_keymap_table (km : Types.keymap) : unit =
  print_endline "Available physical keys:";
  sort_by_physical km
  |> List.iter (fun (gi, pk) ->
       Printf.printf "  %-8s -> %s\n" pk (label_game_input gi));
  print_endline ""


(* ------------------------------------------------------------------ *)
(* Example helpers (optional)                                         *)
(* ------------------------------------------------------------------ *)
(*
  physical_of_game_input: reverse lookup (logical -> physical)
  physical_example_for_rule: try to produce a physical-key example
                             for one rule (if fully mappable)
  print_rule_examples: show a few example mappings
*)

let rec physical_of_game_input (km : Types.keymap) (gi : Types.game_input)
  : Types.physical_key option =
  match km with
  | [] -> None
  | (g, pk) :: xs ->
      if g = gi then Some pk else physical_of_game_input xs gi

let physical_example_for_rule (km : Types.keymap) (r : Types.rule)
  : string option =
  let step acc gi =
    match acc, physical_of_game_input km gi with
    | None, _ -> None
    | Some ws, None -> None
    | Some ws, Some pk -> Some (ws @ [pk])
  in
  match List.fold_left step (Some []) r.Types.combo with
  | None -> None
  | Some ws -> Some (String.concat " " ws)

let print_rule_examples ?(limit=8) (km : Types.keymap) (rules : Types.rule list) =
  print_endline "Examples (physical) -> (Grammar):";
  let take_first n lst =
    let rec aux i acc = function
      | [] -> List.rev acc
      | x::xs -> if i = 0 then List.rev acc else aux (i-1) (x::acc) xs
    in aux n [] lst
  in
  rules
  |> take_first limit
  |> List.iter (fun r ->
       match physical_example_for_rule km r with
       | None ->
           Printf.printf "  (no physical mapping)  -> %s\n"
             (render_combo r.Types.combo ^ " -> " ^ r.Types.move)
       | Some phys ->
           Printf.printf "  %-18s => %s -> %s\n"
             phys (render_combo r.Types.combo) r.Types.move);
  print_endline ""

  (* ✨ Beginner takeaway:

Parsing direction: physical key string → game_input → combo → move.

Rendering direction: combo → readable labels.

This file is the translator between the grammar world and the player’s keyboard. *)