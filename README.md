# ft_ality 🔥🥋

*A modular OCaml project that recognizes fighting game combos from grammar files—built to teach functional programming the friendly way.*

---

## 🎯 What’s the Subject?

We need to build a program that:

- Reads a grammar file (`.gmr`) describing **combos → move names**.  
- Maps **physical keys** (typed by the player) to **logical game inputs** (from the grammar).  
- Recognizes **moves as you type** (one key per line).  
- Supports **common prefixes**: if `[BP]` is a move and `[BP] [FP]` is another, pressing just `d` (→ `[BP]`) should already trigger the short move.  
- **Computes key mappings automatically** from the grammar (no hardcoding per file).  

**Example grammar line:**

```
[BP] [FP] -> Saibot Blast (Noob Saibot)
```

---

## 🧩 The Big Picture (Types → Parser → Keymap → Engine → REPL)

We start with **types** (our vocabulary), then **parse** the grammar into typed rules, **derive** a keymap from those rules, build a **trie automaton** (engine) to recognize combos, and finally wire it all together in a **live REPL**.

### System Flow

```mermaid
flowchart LR
  subgraph Grammar
    A[.gmr Grammar File]
    B[Grammar Parser]
    C[Typed Rules]
  end
  subgraph Keymap
    D[Auto Keymap]
    E["Keymap (game_input → key)"]
  end
  subgraph Engine
    F[Trie Engine]
  end
  subgraph REPL
    G[Live REPL]
  end

  A --> B --> C
  C --> D --> E
  C --> F
  E --> G
  F --> G

```

---

## 🧠 Types First (Our Vocabulary)

We define what exists in our world.

```ocaml
type direction = Up | Down | Left | Right

type attack_button =
  | FP | BP | FK | BK
  | Block | Tag | Throw | FlipStance

type game_input = Dir of direction | Btn of attack_button

type combo_step = game_input
type combo = combo_step list
type move_title = string

type rule = { combo : combo; move : move_title }

type physical_key = string
type keymap = (game_input * physical_key) list
```

### Type Map

```mermaid
classDiagram
  direction <|-- game_input
  attack_button <|-- game_input
  game_input *-- combo
  combo *-- rule
  game_input *-- keymap

  class direction {
    Up
    Down
    Left
    Right
  }
  class attack_button {
    FP
    BP
    FK
    BK
    Block
    Tag
    Throw
    FlipStance
  }
  class game_input {
    Dir(direction)
    Btn(attack_button)
  }
  class combo {
    list of game_input
  }
  class rule {
    combo : combo
    move : string
  }
  class keymap {
    list of (game_input * physical_key)
  }
```

> 👉 With this, we can express **any move in the grammar** in a **type-safe** way. No random strings floating around.

---

## 📜 Parsing the Grammar (`src/grammar.ml`)

We convert text like:

```
Down Left [FP] -> Shadow Strike (Noob Saibot)
```

into a typed rule:

```ocaml
{
  combo = [ Dir Down; Dir Left; Btn FP ];
  move  = "Shadow Strike (Noob Saibot)";
}
```

**Tiny, focused helpers:**

- `split_rule`: split "lhs -> rhs"  
- `tokenize_symbols`: whitespace tokens  
- `game_input_of_symbol`: decode `[FP]`, `LEFT`, `BLOCK`, …  
- `combo_of_symbols`: strings → combo  
- `parse_file`: keep only valid rules  

**Why types help:** once parsed, rules are strongly typed—no string guessing later.

---

## 🎹 Auto Keymap (`src/keymap_auto.ml`) + User Mapping (`src/keymap.ml`)

**Subject requirement:** Key mappings must be computed from the grammar.

We:

1. Collect all `game_input`s used in rules,  
2. Split into directions/buttons,  
3. Assign physical keys using a deterministic policy (only for those that appear).  

**Policy (example):**

- Directions → `"up"`, `"down"`, `"left"`, `"right"`  
- Buttons → `"q"`, `"w"`, `"e"`, `"a"`, `"s"`, `"d"`, `"z"`, `"x"` (in a fixed preference order)  

`keymap.ml` then:

- maps physical → logical (`"d"` → `Btn BP`)  
- turns input lines into combos,  
- pretty-prints combos (`[BP] Left`).  

### Key Mapping Pipeline

```mermaid
flowchart TB
  A["Rules (typed)"] --> B["Collect distinct game_inputs"]
  B --> C{Split}
  C --> D["Directions"]
  C --> E["Buttons"]
  D --> F["Assign up/down/left/right"]
  E --> G["Assign q/w/e/a/s/d/z/x"]
  F --> H["Keymap"]
  G --> H

```

---

## ⚙️ Engine: Trie Automaton (`src/engine.ml`)

We recognize **as you type**.  
A trie node represents a **prefix**:

- **finals**: move names that end here (may be multiple—homonyms).  
- **edges**: which `game_input` can come next.  

```ocaml
type node = {
  finals : string list;
  edges  : (Types.game_input * node) list;
}
```

We support **common prefixes** naturally:

> If `[BP]` is a move and `[BP] [FP]` is another, pressing `d` (→ `[BP]`) immediately shows the short move, and you can continue to `x` for the longer one.

### Trie Concept

```mermaid
graph TD
  R((Root))
  R --> BP[[BP]]
  BP --> FP[[FP]]
  BP --> M1["Claw Slam !!"]
  BP --> M2["Knockdown !!"]
  BP --> M3["Fist of Death !!"]
  FP --> M4["Saibot Blast !!"]
  FP --> M5["Active Duty !!"]
```

---

## 🖥️ The Live REPL (`src/main.ml`)

- Load grammar → rules  
- Compute keymap from rules  
- Build trie  
- **Live mode**: one key per line  
  - `?` help, `!` reset, Enter quit  
  - After each key:  
    - print the current combo,  
    - print moves that finish here (`!!`),  
    - print next possible inputs.  

**Snippet (core idea):**

```ocaml
let rec live_repl (km : Types.keymap) (rules : Types.rule list) : unit =
  let trie = Engine.build rules in
  let rec loop node buffer =
    match read_line () with
    | ""   -> print_endline "Bye."
    | "?"  -> (* help *) loop node buffer
    | "!"  -> (* reset *) loop trie []
    | key ->
      match Keymap.game_input_of_key km key with
      | None -> (* unknown → reset *) loop trie []
      | Some gi ->
        match Engine.step node gi with
        | None     -> (* dead edge → reset *) loop trie []
        | Some n'  ->
          let buffer' = buffer @ [gi] in
          print_endline ("→ " ^ Keymap.render_combo buffer');
          Engine.moves_here n' |> List.iter (fun m -> print_endline (m ^ " !!"));
          Engine.next_inputs n' |> (* show suggestions *);
          loop n' buffer'
  in
  loop trie []
```

---

## 🧑‍💻 Example Session

```shell
$ ./ft_ality grammars/ft_ality.gmr
Loaded: grammars/ft_ality.gmr (19 rules)

Available physical keys:
  a        -> Throw
  d        -> [BP]
  x        -> [FP]
  z        -> [FK]
  s        -> [BK]
  q        -> Block
  w        -> Flip Stance
  e        -> Tag
  up       -> Up
  down     -> Down
  left     -> Left
  right    -> Right

Key (one per line; ?=help, !=reset, Enter=quit):
d
→ combo: [BP]
Claw Slam (Freddy Krueger) !!
Knockdown (Sonya) !!
Fist of Death (Liu Kang) !!
Next possible inputs:
  - [FP]

x
→ combo: [BP] [FP]
Saibot Blast (Noob Saibot) !!
Active Duty (Jax) !!
```

---

## 🧭 Module Map

Each module has one job:

- `types.ml` — the vocabulary (directions, buttons, inputs, combos, rules, keymaps).  
- `grammar.ml` — text → typed rules.  
- `keymap_auto.ml` — compute the physical keymap from rules.  
- `keymap.ml` — user input parsing, mapping, pretty-printing.  
- `engine.ml` — trie construction + stepping + finals + next-inputs.  
- `main.ml` — glue: load, compute, build, REPL.  

### Dependencies

```mermaid
flowchart LR
  Types --> Grammar
  Types --> Keymap_auto
  Types --> Keymap
  Types --> Engine

  Grammar --> Main
  Keymap_auto --> Main
  Keymap --> Main
  Engine --> Main
```

---

## 🛠️ Build & Run

```shell
make
./ft_ality grammars/learning.gmr
# or
./ft_ality grammars/ft_ality.gmr
```

Optional convenience:

```shell
make run
make clean
make re
```

---

## 🏆 Key Takeaways for Beginners

- **Types are your friends.** They make invalid states unrepresentable and guide your design.  
- **Small functions.** Each helper does one thing. Easy to test. Easy to change.  
- **Separation of concerns.** Parsing, mapping, recognition, and UI are split across modules.  
- **Tries rock.** Common prefixes and homonyms are solved structurally, not by if-else spaghetti.  
- **Auto keymaps.** The program adapts to any grammar—no manual remapping required.  

---

## 🌱 Stretch Ideas

- Add input windows (timing) for more realistic fighting-game behavior.  
- SDL mode: capture keypress events without pressing Enter each time.  
- Better error messages (“did you mean …?”) for mistyped keys.  
- Export recognized sessions to a log / replay format.  

---

Have fun! Once you see how types + small pure functions fit together, OCaml becomes a superpower. 🧠⚡