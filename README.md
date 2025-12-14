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
## State Persistence

The Fighter Formation Management DSL maintains state across program runs by persisting formation data to a file (`state.txt`). This section explains how the in-memory state is mapped to CLI commands for persistence.

### State Structure

The application tracks all registered formations with their metadata:
- **Formation Name**: Unique identifier for each formation
- **Formation Type**: Aircraft type (e.g., "F-16", "F-35", "Merged")
- **Units**: Number of aircraft in the formation

### State-to-Command Mapping

When saving state, each formation is converted to a `create formation` command. This approach ensures:
1. **Simplicity**: Only one command type needed for persistence
2. **Efficiency**: Each formation = one command line
3. **Idempotency**: Re-executing the saved commands recreates the exact same state

#### Commands Included in Persistence
-  `create formation` - Directly saved as-is
- `inspect formation` - Read-only operation, not persisted
- `merge formations` - Creates a new formation, which is saved as `create formation`
- `shuffle formation` - Modifies existing formation type, updates the corresponding `create formation` command
- `dump examples` - Utility command, not state-modifying

### State Persistence Examples

#### Example 1: Basic Formation Management

**User Session:**
```
>>> create formation "Alpha Wing" "F-16" 4
>>> create formation "Beta Squadron" "F-35" 6
>>> shuffle formation "Alpha Wing"
```

**Resulting state.txt:**
```
create formation "Beta Squadron" "F-35" 6
create formation "Alpha Wing" "F-16 (shuffled)" 4
```

**Explanation:**
- Two formations created
- "Alpha Wing" was shuffled, so its type changed to "F-16 (shuffled)"
- Both formations saved as `create formation` commands

#### Example 2: Complex Formation with Merging

**User Session:**
```
>>> create formation "Wing A" "F-16" 4
>>> create formation "Wing B" "F-35" 3
>>> merge wing "Wing A" and wing "Wing B" to "Combined Force"
>>> create formation "Wing C" "Su-57" 5
```

**Resulting state.txt:**
```
create formation "Wing C" "Su-57" 5
create formation "Combined Force" "Merged" 0
create formation "Wing B" "F-35" 3
create formation "Wing A" "F-16" 4
```

### Loading State

When the program starts:
1. Reads `state.txt` line by line
2. Parses each line as a command using the same parser used for user input
3. Applies each parsed command to initially empty state
4. Results in the same state as before program exit

### State File Format

- **Format**: Plain text, one command per line
- **Location**: `state.txt` in the project root
- **Structure**: Each line is a DSL command that can be parsed and executed

### State Persistence Demonstration

The following demonstrates state persistence across program restarts:

1. **First Session** - Create formations:

<img width="747" height="361" alt="image" src="https://github.com/user-attachments/assets/32878db3-13a7-49a9-8504-a2b9b48c0953" />

2. **Check State File**:

<img width="571" height="102" alt="image" src="https://github.com/user-attachments/assets/5668f0d4-1c47-4865-a358-99a80fb2ce42" />

3. **Second Session** - State automatically restored:
<img width="672" height="197" alt="image" src="https://github.com/user-attachments/assets/2105cde1-b41c-4acf-be62-ee7286eee6c9" />


4. **Updated State File**:
<img width="591" height="361" alt="image" src="https://github.com/user-attachments/assets/0df7f0c9-2bb6-42d9-8ddb-4d61d3fc0883" />
