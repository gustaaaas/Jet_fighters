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
- ✅ `create formation` - Directly saved as-is
- ❌ `inspect formation` - Read-only operation, not persisted
- ✅ `merge formations` - Creates a new formation, which is saved as `create formation`
- ✅ `shuffle formation` - Modifies existing formation type, updates the corresponding `create formation` command
- ❌ `dump examples` - Utility command, not state-modifying

#### Why Some Commands Are Not Persisted
- **inspect formation**: Does not modify state, only displays information
- **merge formations**: The result is a new formation that gets saved as a `create formation` command with type "Merged"
- **shuffle formation**: Modifies an existing formation's type by appending " (shuffled)", which updates the saved `create formation` command
- **dump examples**: System command that displays examples, not related to user state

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

**Explanation:**
- Three original formations created
- Merge operation created a new formation "Combined Force" with type "Merged"
- All formations persisted individually
- Order may vary (formations stored as a list)

### Loading State

When the program starts:
1. Reads `state.txt` line by line
2. Parses each line as a command using the same parser used for user input
3. Applies each parsed command to initially empty state
4. Results in the same state as before program exit

### State File Format

- **Format**: Plain text, one command per line
- **Location**: `state.txt` in the project root
- **Encoding**: UTF-8
- **Structure**: Each line is a valid DSL command that can be parsed and executed

### Viewing Persisted State

To manually inspect the saved state:

```bash
cat state.txt
```

Example output:
```
create formation "Gamma Force" "Su-57" 3
create formation "Alpha Wing" "F-16" 4
create formation "Beta Squadron" "F-35" 6
```

### State Persistence Demonstration

The following demonstrates state persistence across program restarts:

1. **First Session** - Create formations:
```
$ stack run fp2025-three
>>> create formation "Alpha Wing" "F-16" 4
Created formation: Alpha Wing
>>> create formation "Beta Squadron" "F-35" 6
Created formation: Beta Squadron
>>> inspect formation wing "Alpha Wing"
Formation: Wing "Alpha Wing"
Registered formations:
  Beta Squadron (F-35, 6 units)
  Alpha Wing (F-16, 4 units)
>>> [Ctrl+D]
Goodbye!
```

2. **Check State File**:
```
$ cat state.txt
create formation "Beta Squadron" "F-35" 6
create formation "Alpha Wing" "F-16" 4
```

3. **Second Session** - State automatically restored:
```
$ stack run fp2025-three
>>> inspect formation wing "Alpha Wing"
Formation: Wing "Alpha Wing"
Registered formations:
  Alpha Wing (F-16, 4 units)
  Beta Squadron (F-35, 6 units)
>>> create formation "Gamma Force" "Su-57" 3
Created formation: Gamma Force
>>> [Ctrl+D]
Goodbye!
```

4. **Updated State File**:
```
$ cat state.txt
create formation "Gamma Force" "Su-57" 3
create formation "Alpha Wing" "F-16" 4
create formation "Beta Squadron" "F-35" 6
```

As shown, formations persist across program restarts, and the state file always reflects the current registered formations.