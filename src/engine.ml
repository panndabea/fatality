(*
  engine.ml
  =========
  Tiny trie-based automaton over game_input.

  What is this file about?
  ------------------------
  We want to recognize moves WHILE the player is typing.
  Some moves share a common prefix (e.g. [BP], [BP][FP], [BP][FP][BK]).
  A trie lets us:
    - Walk one input at a time (step).
    - See immediately if the current prefix already completes one or more moves.
    - See which next inputs would still lead to a valid move.

  Public API (simple and small):
    - build       : Types.rule list -> node
    - step        : node -> Types.game_input -> node option
    - moves_here  : node -> string list
    - next_inputs : node -> Types.game_input list
    - root        : node -> node     (alias for “start state” = the root node)
*)


(* ----------------------------------------------- *)
(* 1) Trie node                                    *)
(* ----------------------------------------------- *)
(*
  Each node represents “where we are” after some prefix of inputs.
  - finals : list of move names that END exactly at this node.
             (One prefix may correspond to multiple homonymous moves.)
  - edges  : labeled transitions to child nodes.
             Each edge is (game_input, child_node).
*)
type node = {
  finals : string list;                    (* move names that end here *)
  edges  : (Types.game_input * node) list; (* outgoing transitions      *)
}

(* A reusable empty node. *)
let empty : node = { finals = []; edges = [] }


(* ----------------------------------------------- *)
(* 2) Internal helpers (small and focused)         *)
(* ----------------------------------------------- *)

(*
  replace_edge gi child edges
  ---------------------------
  Return a new edge list where the edge labeled `gi` points to `child`.
  - If no such edge exists, append a fresh (gi, child).
  - If it exists, replace that one edge.
  This keeps edges unique by label at each node.
*)
let rec replace_edge (gi : Types.game_input) (child : node)
                     (edges : (Types.game_input * node) list)
  : (Types.game_input * node) list =
  match edges with
  | [] -> [ (gi, child) ]
  | (g, n) :: rest when g = gi -> (g, child) :: rest
  | e :: rest -> e :: replace_edge gi child rest


(*
  insert combo move n
  -------------------
  Insert a rule “combo -> move” into the trie rooted at node `n`.
  We walk the combo one element at a time:
    - If the combo is empty, we mark this node as final (push move into finals).
    - Otherwise, we follow/create the edge for the first input, then recurse.
*)
let rec insert (combo : Types.combo) (move : string) (n : node) : node =
  match combo with
  | [] ->
      { n with finals = move :: n.finals }
  | gi :: rest ->
      (* find or create the child for this input *)
      let child =
        match List.assoc_opt gi n.edges with
        | Some c -> c
        | None   -> empty
      in
      let child' = insert rest move child in
      { n with edges = replace_edge gi child' n.edges }


(* ----------------------------------------------- *)
(* 3) Building and walking the automaton           *)
(* ----------------------------------------------- *)

(*
  build rules
  -----------
  Build a trie from a list of rules.
  Complexity: O(total length of all combos).
*)
let build (rules : Types.rule list) : node =
  List.fold_left
    (fun root_node r -> insert r.Types.combo r.Types.move root_node)
    empty
    rules


(*
  step node gi
  ------------
  Follow one input (edge) from the current node.
  - If there is a matching edge labeled `gi`, return the child node.
  - Otherwise, return None (this input is not valid after the current prefix).
*)
let step (n : node) (gi : Types.game_input) : node option =
  List.assoc_opt gi n.edges


(*
  moves_here node
  ---------------
  Which move names are recognized exactly at THIS prefix?
  If you see any strings here, that means “the current sequence already
  completes one or more moves”. (Common-prefix friendly.)
*)
let moves_here (n : node) : string list =
  n.finals


(*
  next_inputs node
  ----------------
  Which inputs would keep us inside the language if pressed next?
  Useful for showing suggestions / hints in the UI.
*)
let next_inputs (n : node) : Types.game_input list =
  List.map fst n.edges


(*
  root t
  ------
  The root node *is* the trie itself in this simple design, so this is
  just an alias. Having a named function makes call sites read nicely:
    let start = Engine.root trie
*)
let root (t : node) : node =
  t

(* How to read this as a beginner

Think of the trie like a map of prefixes:

Each time you press one logical input (e.g., Btn BP), you move to a deeper node.

At each node:

finals tells you “you already completed these moves”.

next_inputs tells you “these keys can continue to valid moves”.

This is exactly how we handle common prefixes (shorter moves that are also the start of longer ones). *)