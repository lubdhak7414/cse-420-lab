# CSE-420 Compiler Design Lab — BRAC University

Four labs for CSE-420 at BRAC University, Spring 2026. Starts from a basic lexer and parser in Lab1, then adds a symbol table, semantic analysis, and by Lab4 you're generating three-address intermediate code from an AST.

Source files (Flex + Bison) live in `src/`, sample inputs and expected outputs are in `InputOutput/`, and there's an `explanation.md` write-up in each lab folder.

## Labs

| Lab | Topic | New Files |
|-----|-------|-----------|
| Lab1 | Lexical + Syntax Analysis | `symbol_info.h` |
| Lab2 | Symbol Table | `symbol_table.h`, `scope_table.h` |
| Lab3 | Semantic Analysis | — |
| Lab4 | Intermediate Code (AST) | `ast.h`, `three_addr_code.h` |

## Run

```bash
cd Lab1 && bash src/script.sh
# same for Lab2, Lab3, Lab4
```

Builds the lexer and parser, then runs on the sample input.

## Requirements

- `flex`
- `bison`
- `g++`

If something doesn't compile, check your `flex` and `bison` versions — older versions sometimes choke on these grammar files.

---
CSE-420, BRAC University — Spring 2026
