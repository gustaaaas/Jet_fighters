# Fighter Formation Management DSL

## Domain Description

This Domain Specific Language (DSL) is designed for managing military fighter formations and tactical arrangements. The main entities in this domain are individual jets and formations (collections of jets and other formations).

## Main Entities

- **Jets**: Individual aircraft (with name and type)
- **Wings**: Basic formation units
- **Formations**: Complex combinations of wings and other formations

## BNF Grammar
```bnf
<program> ::= <command>*

<command> ::= <create_formation>
            | <inspect_formation>
            | <merge_formations>
            | <shuffle_formation>
            | <dump_command>

<create_formation> ::= "create" <ws> "formation" <ws> <string> <ws> "type" <ws> <string> <ws> "units" <ws> <integer>

<inspect_formation> ::= "inspect" <ws> "formation" <ws> <formation_ref>

<merge_formations> ::= "merge" <ws> <formation_expr> <ws> "to" <ws> "formation" <ws> <string>

<formation_expr> ::= <formation_term>
                  | <formation_expr> <ws> "and" <ws> <formation_term>

<formation_term> ::= <formation_ref>
                  | "(" <ws> <formation_expr> <ws> ")"

<formation_ref> ::= <jet_ref>
                 | <wing_ref>

<jet_ref> ::= "jet" <ws> <string>

<wing_ref> ::= "wing" <ws> <string>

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

<ws> ::= (" " | "\n" | "\t" | "\r")+
```

## Example Commands

1. Create basic formations:
```
create formation "Alpha Wing" type "F-16" units 4
create formation "Beta Wing" type "MiG-29" units 3
```

2. Create more formations for nesting:
```
create formation "Delta Wing" type "Su-27" units 2
create formation "Gamma Wing" type "F-35" units 3
```

3. Inspect a single formation:
```
inspect formation jet "MiG-29"
```

4. Merge formations (first level recursion):
```
merge wing "Alpha Wing" and wing "Beta Wing" to formation "SuperWing"
```
(changed)
5. Complex merge (multi-level recursion):
```
merge ( wing "Alpha Wing" and wing "Beta Wing" ) and ( wing "Delta Wing" and wing "Gamma Wing" ) to formation "MegaWing"
```

6. Shuffle a formation:
```
shuffle formation "SuperWing"
```

7. View examples:
```
dump examples
```
