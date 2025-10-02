(*
  main.ml
  =======

  What does this file do?
  -----------------------
  This is the entry point of the program. It:

    1) Reads a grammar file (.gmr) from the command line (or a default).
    2) Parses that grammar into typed rules (see Grammar.parse_file).
    3) Computes a physical key mapping *from the grammar* (Keymap_auto).
    4) Shows a short help / cheat sheet so the user knows which keys exist.
    5) Starts an interactive loop (REPL) that:
         - reads ONE key per line,
         - walks a trie automaton (Engine) step by step,
         - immediately prints any moves recognized at the current prefix,
         - prints suggestions for possible next keys,
         - supports ? (help), ! (reset), and Enter (quit).

  Beginner tip
  ------------
  - Keep this file “glue-only”: it wires together the modules (Types, Grammar,
    Keymap_auto, Keymap, Engine), and keeps each function short and focused.
  - If something prints or UI-behaves differently than you want,
    change *only* the small helpers here, not the core modules.
*)

(* ------------------------------------------------------------ *)
(* 0) Small CLI helper: which grammar file should we load?      *)
(* ------------------------------------------------------------ *)
(*
  If the user runs:   ./ft_ality grammars/ft_ality.gmr
  we take Sys.argv.(1). Otherwise we fall back to grammars/learning.gmr.
*)
let grammar_path_from_argv () : string =
  if Array.length Sys.argv > 1 then Sys.argv.(1)
  else "grammars/learning.gmr"  (* fallback so new users can run it easily *)


(* ------------------------------------------------------------ *)
(* 1) Tiny display helpers                                      *)
(* ------------------------------------------------------------ *)

(* Render one rule like:  "[BP] [FP] -> Saibot Blast (Noob Saibot)" *)
let show_rule (r : Types.rule) : string =
  Keymap.render_combo r.Types.combo ^ " -> " ^ r.Types.move

(* Print a list of rules (one per line) *)
let print_rules (rs : Types.rule list) : unit =
  List.iter (fun r -> print_endline (show_rule r)) rs

(* Nice header so the user knows what was loaded *)
let print_header (path : string) (n : int) : unit =
  Printf.printf "Loaded: %s (%d rules)\n\n" path n

(* Print exact-match results for the classic line-based REPL *)
let print_moves (ms : string list) : unit =
  match ms with
  | [] ->
      print_endline "No exact match.\n"
  | _  ->
      print_endline "Moves:";
      List.iter (fun m -> Printf.printf "  - %s\n" m) ms;
      print_newline ()

(* Show the cheat sheet: the physical keys available and basic instructions *)
let print_help (km : Types.keymap) (rules : Types.rule list) : unit =
  (* key table: e.g. "d -> [BP]", "left -> Left" *)
  Keymap.print_keymap_table km;
  (* Keep the instructions short and friendly *)
  print_endline "Examples you can type:";
  print_endline "  - d x";
  print_endline "  - left left x";
  print_endline "";
  print_endline "Live mode controls:";
  print_endline "  - Type ONE key per line";
  print_endline "  - ?  : show this help";
  print_endline "  - !  : reset current input";
  print_endline "  - Enter (empty line): quit\n"

(* When we’re in the live automaton, show which next inputs would keep us valid *)
let print_suggestions (km : Types.keymap) (choices : Types.game_input list) : unit =
  match choices with
  | [] -> ()  (* no suggestions = dead end after this step *)
  | _  ->
      print_endline "Next possible inputs:";
      choices
      |> List.map Keymap.label_game_input
      |> List.iter (fun s -> Printf.printf "  - %s\n" s);
      print_newline ()


(* ------------------------------------------------------------ *)
(* 2) Exact matching for the classic line-based REPL            *)
(* ------------------------------------------------------------ *)
(*
  This is the “old-school” mode: the user types a whole line like "d x left",
  we convert it to a combo, and we print exact matches only.
  It's still useful to keep around for testing.
*)
let moves_for_combo (rules : Types.rule list) (c : Types.combo) : string list =
  rules
  |> List.filter (fun r -> r.Types.combo = c)
  |> List.map (fun r -> r.Types.move)


(* ------------------------------------------------------------ *)
(* 3) Live REPL (automaton / trie mode)                         *)
(* ------------------------------------------------------------ *)
(*
  Live mode:
  - We build a trie from rules (Engine.build).
  - We keep a current node and a “buffer” of inputs pressed so far.
  - Each line, the user enters ONE physical key (like "d" or "left").
  - We map it to a logical game_input (Keymap.game_input_of_key).
  - We step the trie (Engine.step). If there is no edge => reset.
  - At each node:
      * Print the current combo buffer.
      * Print any moves recognized *right now* (Engine.moves_here) — this is
        how we support common prefixes naturally.
      * Print suggestions for next inputs (Engine.next_inputs).
  - ? shows help, ! resets the buffer, empty line quits.
*)
let rec live_repl (km : Types.keymap) (rules : Types.rule list) : unit =
  let trie = Engine.build rules in
  let rec loop (node : Engine.node) (buffer : Types.combo) =
    print_endline "Key (one per line; ?=help, !=reset, Enter=quit):";
    match read_line () with
    | "" ->
        print_endline "Bye."
    | "?" ->
        print_help km rules;
        loop node buffer
    | "!" ->
        print_endline "(reset)";
        loop (Engine.root trie) []
    | key ->
        begin match Keymap.game_input_of_key km key with
        | None ->
            Printf.printf "Unknown key: %s  (reset)\n\n" key;
            loop (Engine.root trie) []
        | Some gi ->
            begin match Engine.step node gi with
            | None ->
                Printf.printf "No transition on %s  (reset)\n\n"
                  (Keymap.label_game_input gi);
                loop (Engine.root trie) []
            | Some node' ->
                let buf' = buffer @ [gi] in
                Printf.printf "→ combo: %s\n" (Keymap.render_combo buf');
                (* Common prefixes: print moves recognized at this exact prefix *)
                let finals = Engine.moves_here node' in
                List.iter (fun m -> Printf.printf "%s !!\n" m) finals;
                (* Show possible next inputs to continue a longer move *)
                Engine.next_inputs node' |> print_suggestions km;
                loop node' buf'
            end
        end
  in
  loop (Engine.root trie) []


(* ------------------------------------------------------------ *)
(* 4) Classic line-based REPL (optional/testing)                 *)
(* ------------------------------------------------------------ *)
(*
  This is the older mode where you type many keys on one line,
  then press Enter. We keep it as a small utility for debugging.
*)
let rec repl (km : Types.keymap) (rules : Types.rule list) : unit =
  print_endline "Input (e.g. \"d x left\"; ?=help, Enter=quit):";
  match read_line () with
  | "" -> print_endline "Bye."
  | "?" -> print_help km rules; repl km rules
  | line ->
      begin match Keymap.line_to_combo km line with
      | Error unknowns ->
          Printf.printf "Unknown physical keys: %s\n\n"
            (String.concat ", " unknowns);
          repl km rules
      | Ok combo ->
          Printf.printf "→ combo: %s\n" (Keymap.render_combo combo);
          rules
          |> List.filter (fun r -> r.Types.combo = combo)
          |> List.map (fun r -> r.Types.move)
          |> (fun ms -> print_moves ms);
          repl km rules
      end


(* ------------------------------------------------------------ *)
(* 5) Program entry point                                       *)
(* ------------------------------------------------------------ *)
(*
  1) Decide which grammar file to load.
  2) Parse it to typed rules.
  3) Compute the keymap automatically from the rules (subject requirement).
  4) Show a short help.
  5) Start the LIVE automaton REPL.
*)
let () =
  let path  = grammar_path_from_argv () in
  let rules = Grammar.parse_file path in

  print_header path (List.length rules);
  print_rules rules;
  print_newline ();

  (* Keymap: compute from the grammar (no hardcoding per file) *)
  let km = Keymap_auto.compute_keymap rules in

  (* Cheat sheet (what to type, and how to control the REPL) *)
  print_help km rules;

  (* Start live mode (automaton). If you prefer the old line-based mode,
     comment the next line and uncomment:  repl km rules *)
  live_repl km rules
  (* repl km rules *)

  (* Quick mental model for reading

Grammar.parse_file: turns text lines like [BP] [FP] -> Saibot Blast into typed rules.

Keymap_auto.compute_keymap: looks at which logical inputs appear in the rules and assigns physical keys (e.g., [BP] → "d"). No hardcoding per grammar file.

Engine.build: builds a trie so we can recognize moves as you type.

live_repl: read one key, walk one trie step, show what’s completed (!!) and what can come next. *)