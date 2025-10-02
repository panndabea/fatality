(*
  grammar.ml
  ==========
  Parse a .gmr grammar file into our typed rules.

  File format (one rule per line):
    LEFT_SIDE -> RIGHT_SIDE

  LEFT_SIDE: a sequence of logical inputs separated by spaces.
             Tokens can be bracketed like "[BP]" or plain like "Block" or "Left".
             Examples:
               [BP] [FP]
               Down Left [FP]
               Block [FP]

  RIGHT_SIDE: a free-form move title (string).
              Example: "Saibot Blast (Noob Saibot)"

  We produce a list of `Types.rule`, where each rule has:
     { combo : Types.combo ; move : string }

  Notes for beginners:
  - We parse text into our *types* so the rest of the program is safe and clear.
  - We keep functions tiny and focused. Each function does exactly one job.
*)


(* ---------------------------------------------------------- *)
(* 1) split_rule : find the "->" and return (lhs, rhs)        *)
(* ---------------------------------------------------------- *)
(*
  Example:
    line = "[BP] [FP] -> Saibot Blast"
    split_rule line = Some ("[BP] [FP]", "Saibot Blast")
*)
let split_rule (line : string) : (string * string) option =
  let needle = "->" in
  let n = String.length line in
  let m = String.length needle in
  let rec find i =
    if i + m > n then None
    else if String.sub line i m = needle then
      let lhs = String.sub line 0 i |> String.trim in
      let rhs = String.sub line (i + m) (n - (i + m)) |> String.trim in
      Some (lhs, rhs)
    else
      find (i + 1)
  in
  find 0


(* ---------------------------------------------------------- *)
(* 2) tokenize_symbols : split LHS into raw symbol strings    *)
(* ---------------------------------------------------------- *)
(*
  Very simple whitespace split. This expects the input to be already
  space-separated, e.g. "[BP] [FP]" or "Down Left [FP]".
  We do NOT strip the brackets here; we keep them, and the next step
  (game_input_of_symbol) understands both "[BP]" and "BP".
*)
let tokenize_symbols (lhs : string) : string list =
  lhs
  |> String.split_on_char ' '
  |> List.filter (fun s -> s <> "")


(* ---------------------------------------------------------- *)
(* 3) game_input_of_symbol : string -> Types.game_input option *)
(* ---------------------------------------------------------- *)
(*
  Map a single LHS token (string) to our typed game_input.

  Supported forms (case-insensitive):
    - Directions: "[UP]" or "UP", "[DOWN]" or "DOWN", etc.
    - Fighting-game aliases: "[BACK]"|"BACK" ~ Left, "[FORWARD]"|"FORWARD" ~ Right
      (Assumption: facing right. If you want P2 facing left later, this is the place to adapt.)
    - Buttons: "[FP]", "[BP]", "[FK]", "[BK]"
    - Words: "Block", "Tag", "Throw", "FlipStance" (and bracketed versions)

  Returns None if the token is unknown.
*)
let game_input_of_symbol (s : string) : Types.game_input option =
  match String.uppercase_ascii (String.trim s) with
  | "[UP]"      | "UP"       -> Some (Types.Dir Types.Up)
  | "[DOWN]"    | "DOWN"     -> Some (Types.Dir Types.Down)
  | "[LEFT]"    | "LEFT"     -> Some (Types.Dir Types.Left)
  | "[RIGHT]"   | "RIGHT"    -> Some (Types.Dir Types.Right)
  | "[BACK]"    | "BACK"     -> Some (Types.Dir Types.Left)   (* Facing-right assumption *)
  | "[FORWARD]" | "FORWARD"  -> Some (Types.Dir Types.Right)  (* Facing-right assumption *)

  | "[FP]" -> Some (Types.Btn Types.FP)
  | "[BP]" -> Some (Types.Btn Types.BP)
  | "[FK]" -> Some (Types.Btn Types.FK)
  | "[BK]" -> Some (Types.Btn Types.BK)

  | "[BLOCK]" | "BLOCK" -> Some (Types.Btn Types.Block)
  | "[TAG]"   | "TAG"   -> Some (Types.Btn Types.Tag)
  | "[THROW]" | "THROW" -> Some (Types.Btn Types.Throw)

  | "[FLIPSTANCE]" | "FLIPSTANCE" | "FLIP" -> Some (Types.Btn Types.FlipStance)
  | _ -> None


(* ---------------------------------------------------------- *)
(* 4) combo_of_symbols : raw tokens -> (combo, errors) result *)
(* ---------------------------------------------------------- *)
(*
  Convert the raw strings from the LHS into a `Types.combo`.
  If ANY token is unknown, we collect all unknowns and return Error [ .. ].
*)
let combo_of_symbols (syms : string list)
  : (Types.combo, string list) result =
  let step (oks, errs) s =
    match game_input_of_symbol s with
    | Some gi -> (gi :: oks, errs)
    | None    -> (oks, s :: errs)
  in
  let oks_rev, errs_rev = List.fold_left step ([], []) syms in
  if errs_rev = [] then Ok (List.rev oks_rev) else Error (List.rev errs_rev)


(* ---------------------------------------------------------- *)
(* 5) parse_line : one text line -> result rule option        *)
(* ---------------------------------------------------------- *)
(*
  Return:
    - None  : for empty lines or comments (we skip them)
    - Some (Ok rule)    : successfully parsed line
    - Some (Error msg)  : structurally valid "lhs -> rhs", but with bad tokens
*)
let parse_line (line : string) : (Types.rule, string) result option =
  match split_rule line with
  | None -> None
  | Some (lhs, rhs) ->
      let symbols = tokenize_symbols lhs in
      match combo_of_symbols symbols with
      | Ok combo -> Some (Ok { Types.combo; move = rhs })
      | Error bad ->
          Some (Error ("Unknown symbols: " ^ String.concat ", " bad))


(* ---------------------------------------------------------- *)
(* 6) parse_file : read .gmr -> rule list                     *)
(* ---------------------------------------------------------- *)
(*
  - Opens the file
  - Reads it line by line
  - Skips blank lines and lines that start with '#'
  - Keeps only successfully parsed rules (Ok)
  - Ignores lines that fail (you could log them if you want)
*)
let parse_file (filename : string) : Types.rule list =
  let ic = open_in filename in
  let rec loop acc =
    match input_line ic with
    | line ->
        let line = String.trim line in
        let is_comment =
          String.length line > 0 && line.[0] = '#'
        in
        if line = "" || is_comment then
          loop acc
        else
          begin match parse_line line with
          | Some (Ok r) -> loop (r :: acc)
          | _           -> loop acc
          end
    | exception End_of_file ->
        close_in ic;
        List.rev acc
  in
  loop []


  (* Reading tips

split_rule only hunts for the exact substring "->". It does not try to be “smart”. That’s intentional: simple ⇒ reliable.

tokenize_symbols uses whitespace. If you ever need commas or tabs, this is the small function to change.

game_input_of_symbol is the dictionary from text tokens to typed inputs. If the subject’s grammar uses a new token, add it here.

combo_of_symbols turns many tokens into a combo. It gathers all unknown tokens and returns them together.

parse_line returns None for comments/empty lines, or a result for real content (Ok rule or Error "Unknown symbols: ...")

parse_file filters to keep only valid rules. If you want to show parse errors to the user, you can collect the messages here. *)