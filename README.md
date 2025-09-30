# Fighter Formation Management DSL

## Domain Description

This Domain Specific Language (DSL) is designed for managing military fighter formations and tactical arrangements. The main entities in this domain are individual jets and formations (collections of jets and other formations).

## Main Entities

- **Jets**: Individual aircraft (with name and type)
- **Wings**: Basic formation units
- **Formations**: Complex combinations of wings and other formations

## Supported Operations (Commands)

Operations in formation management system:

1. **Create Formation**: `create formation "Alpha Wing" "F-16" 4`
2. **Inspect Formation**: `inspect formation "MiG-29"`
3. **Merge Formations**: `merge formation "Alpha" "Beta" to "SuperWing"`
4. **Add Formation to Formation**: Add a formation to another formation (recursive case)
5. **Merge Complex Formations**: Merge multiple nested formations into a bigger formation
6. **Shuffle Formation**: `shuffle formation "Alpha Wing"`
7. **View Examples**: `dump examples`

## BNF Grammar

```bnf
<program> ::= <command>*

<command> ::= <create_formation>
            | <inspect_formation>
            | <merge_formations>
            | <shuffle_formation>
            | <dump_command>

<create_formation> ::= "create" <ws> "formation" <ws> <string> <ws> "type" <ws> <string> <ws> "units" <ws> <integer>

<inspect_formation> ::= "inspect" <ws> "formation" <ws> <formation_item>

<merge_formations> ::= "merge" <ws> <formation_item> <ws> "to" <ws> "formation" <ws> <string>

<formation_item> ::= <jet_ref>
                  | <wing_ref>
                  | <merge_formations_ref>

<jet_ref> ::= "jet" <ws> <string>

<wing_ref> ::= "wing" <ws> <string>

<merge_formations_ref> ::= "merge" <ws> <formation_item> <ws> "and" <ws> <formation_item>

<shuffle_formation> ::= "shuffle" <ws> "formation" <ws> <string>

<dump_command> ::= "dump" <ws> <dumpable>

<dumpable> ::= "examples"

<string> ::= "\"" <string_content> "\""

<string_content> ::= <char>*

<char> ::= <letter> | <digit> | <ws> | <special_char>

<letter> ::= "a" | "b" | "c" | "d" | "e" | "f" | "g" | "h" | "i" | "j" | "k" | "l" | "m" 
          | "n" | "o" | "p" | "q" | "r" | "s" | "t" | "u" | "v" | "w" | "x" | "y" | "z"
          | "A" | "B" | "C" | "D" | "E" | "F" | "G" | "H" | "I" | "J" | "K" | "L" | "M"
          | "N" | "O" | "P" | "Q" | "R" | "S" | "T" | "U" | "V" | "W" | "X" | "Y" | "Z"

<digit> ::= "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9"

<integer> ::= <digit>+

<special_char> ::= "." | "," | "'" | "-" | "_" | "!" | "?" | "(" | ")" | "[" | "]" | "{" | "}"

<ws> ::= " "
```

## Haskell ADT Implementation

```haskell
data Formation 
  = SingleJet String
  | Wing String
  | Merge Formation Formation
  deriving Show

data Command 
  = Dump Dumpable
  | CreateFormation String String Int
  | InspectFormation Formation
  | MergeFormations Formation Formation String
  | ShuffleFormation String
  deriving Show
```

## Example Commands

Here are example commands demonstrating the DSL capabilities:

1. Create a basic formation:
```haskell
CreateFormation "Alpha Wing" "F-16" 4
```

2. Inspect a single jet:
```haskell
InspectFormation (SingleJet "MiG-29")
```

3. Merge formations (recursive case):
```haskell
MergeFormations (Merge (Wing "Alpha") (Wing "Beta"))
                (Merge (Wing "Delta") (Wing "Gamma"))
                "SuperWing"
```

4. Shuffle an existing formation:
```haskell
ShuffleFormation "Alpha Wing"
```
