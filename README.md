# CSE-420 Compiler Design Lab — BRAC University

A 4-lab compiler design course at BRAC University (BRACU) that builds a complete C-like language front-end using Flex (lexical analyzer), Bison (parser), and symbol tables — from tokenization to three-address intermediate code generation.

Each lab is a direct extension of the previous one, so by Lab4 you have a working compiler pipeline: tokens → parse tree → symbol table → semantic checks → intermediate code.

## Quick Start

Build and run any lab from its directory:

```bash
cd Lab1 && bash script.sh
cd Lab2 && bash script.sh
cd Lab3 && bash script.sh
cd Lab4 && bash script.sh
```

Each `script.sh` compiles the Flex lexer and Bison parser, links them, and runs the compiler on a sample input from `InputOutput/`.

## What You'll Learn

- How a **lexical analyzer** (Flex) breaks source text into tokens
- How a **Bison parser** applies context-free grammar rules to those tokens
- How a **scope-aware symbol table** tracks variable declarations and types
- How **semantic analysis** catches type errors and undeclared identifiers
- How an **AST** maps to **three-address intermediate code** (two-pass generation)

## Compiler Pipeline

```
Input C-like source
       |
  [Lab1] Lexer (Flex) + Parser (Bison)
       |  tokens, grammar reductions → log.txt
       |
  [Lab2] Symbol Table Generation
       |  scope-aware symbol storage → log.txt
       |
  [Lab3] Semantic Analysis
       |  type checking, error recovery → log.txt + error.txt
       |
  [Lab4] AST + Three-Address Code
         tree build (pass 1), code emit (pass 2) → log.txt + error.txt + code.txt
```

## Lab Breakdown

| Lab | Topic | Key New Files | Output |
|-----|-------|---------------|--------|
| Lab1 | Lexical + Syntax Analysis | `symbol_info.h` | `<id>_log.txt` |
| Lab2 | Symbol Table Generation | `symbol_table.h`, `scope_table.h` | `log.txt` |
| Lab3 | Semantic Analysis | — (refactored `.y`) | `log.txt`, `error.txt` |
| Lab4 | Intermediate Code Generation | `ast.h`, `three_addr_code.h` | `log.txt`, `error.txt`, `code.txt` |

## Repository Layout

Every lab follows the same structure:

```
LabN/
├── explanation.md    ← detailed write-up of the lab
├── src/              ← Flex/Bison sources and headers
├── spec/             ← assignment PDF and plain-text version
├── InputOutput/      ← sample inputs and expected outputs
└── script.sh         ← build + run script
```

## Prerequisites

- `flex`
- `bison` / `yacc`
- `g++` with C++17

## FAQ

**What is Flex used for here?**  
Flex generates the lexical analyzer — it reads raw source characters and produces a stream of tokens (identifiers, keywords, operators, literals).

**What does Bison do?**  
Bison generates the parser. It takes the token stream from Flex and checks it against a context-free grammar, triggering semantic actions as rules reduce.

**Why a symbol table?**  
The symbol table stores every declared variable, function, and type alongside its scope. Without it, the compiler can't check whether a name is declared before use or whether types match across an assignment.

**What's three-address code?**  
An intermediate representation where each instruction has at most one operator and three operands (e.g., `t1 = a + b`). It's easier to optimize and translate to assembly than the original source.

**How does Lab4 generate intermediate code?**  
Two passes over the AST: the first pass builds the tree from parser reductions; the second traverses it to emit three-address instructions in order.

**Can I run this on Linux without modification?**  
Yes. The `script.sh` in each lab handles the full build pipeline — no Makefile or IDE needed.

**Is this for CSE420 at BRACU?**  
Yes — this repo covers all four CSE420 lab assignments at BRAC University, Spring 2026.

---

Student ID: 22299129 | Course: CSE-420, BRAC University, Spring 2026
