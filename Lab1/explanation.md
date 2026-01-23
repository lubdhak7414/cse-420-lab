# Lab 1 — Deep Dive: Lexical Analysis & Syntax Analysis

## Overview

Lab 1 implements the first two stages of a compiler pipeline: a Flex lexer that breaks C-like source code into tokens, and a Bison parser that checks those tokens against a grammar and logs every reduction.

```
Input source → Lexer → Token stream → Parser → Log output
```

The lexer fires first and emits lines like `Token <IF> Lexeme if found`. Once the parser accumulates enough tokens, it reduces them through the grammar rules and logs the rule name — e.g., `At line no: 3 factor : variable`. These two streams are interleaved in the same output file.

**Key insight**: there is no symbol table or type checking yet. The parser logs reductions but does not insert symbols anywhere — that begins in Lab 2.

---

## The Lexer (`22299129.l`)

### How Tokens Are Defined

The lexer uses Flex's **longest-match** rule: when multiple patterns match the same input, the longest one wins. When two patterns match the same length, the one listed first wins.

Keywords like `if`, `else`, `int` are listed before the generic `ID` pattern (which matches `{letter}({letter}|{digit})*`). Because Flex tries keywords first (they appear earlier in the file), `if` is recognized as the `IF` token, not as an identifier named `if`.

```flex
"if"        { return IF; }       // keyword — matches first
"else"      { return ELSE; }
{id}        { return ID; }       // generic identifier — matches later
```

### Regular Expressions

| Pattern | Definition | Recognizes |
|---------|-----------|------------|
| `{id}` | `{letter_}({letter_}|{digit})*` | Identifiers like `foo`, `_temp`, `x1` |
| `{digit}+` | One or more digits | Integer constants (`42`) |
| `{float}` | `({digit}+\.{digit}*|\.{digit}+)([Ee][+-]?{digit}+)?` | Floats like `3.14`, `.5`, `1e10` |
| `"+"\|"-"` | Literal alternation | `ADDOP` tokens |
| `"*"\|"/"\|"%"` | Literal alternation | `MULOP` tokens |

### How Semantic Values Are Passed

`YYSTYPE` is typed as `symbol_info*` in both the `.l` and `.y` files. The lexer allocates a new `symbol_info` object and passes it via `yylval`:

```cpp
#define YYSTYPE symbol_info*
// In the lexer:
symbol_info *s = new symbol_info((string)yytext, "ID");
yylval = (YYSTYPE)s;
return ID;
```

The parser receives this object as `$1` in the corresponding grammar rule. For operators like `+` and `-`, the lexeme string and a category tag (e.g., `"ADDOP"`) are both stored in the `symbol_info`.

### Token Types

| Category | Tokens |
|----------|--------|
| Keywords | `IF`, `ELSE`, `FOR`, `WHILE`, `INT`, `FLOAT`, `VOID`, `RETURN`, `PRINTLN`, `SWITCH`, `CASE`, `DEFAULT`, `BREAK`, `CONTINUE`, `DO`, `GOTO` |
| Identifiers & Literals | `ID`, `CONST_INT`, `CONST_FLOAT` |
| Operators | `ADDOP` (`+`/`-`), `MULOP` (`*`/`/`/`%`), `RELOP` (`<`/`>`/`<=`/`>=`/`==`/`!=`), `LOGICOP` (`&&`/`||`), `ASSIGNOP` (`=`), `INCOP` (`++`), `DECOP` (`--`), `NOT` (`!`) |
| Delimiters | `LPAREN`, `RPAREN`, `LCURL`, `RCURL`, `LTHIRD`, `RTHIRD`, `COMMA`, `SEMICOLON`, `COLON` |

---

## The Parser (`22299129.y`)

### Grammar Hierarchy

The grammar defines a C-subset with expressions, control flow, and function definitions:

```
start → program
program → program unit | unit
unit → var_declaration | func_definition

Expression layers (increasing binding power):
  expression → logic_expression
  logic_expression → rel_expression LOGICOP rel_expression
  rel_expression → simple_expression RELOP simple_expression
  simple_expression → simple_expression ADDOP term
  term → term MULOP unary_expression
  unary_expression → ADDOP unary_expression | NOT unary_expression | factor
  factor → variable | ID(...) | CONST_INT | CONST_FLOAT | ... 
```

Each layer adds one operator class. `factor` is the tightest binding (literals, function calls, parenthesized expressions).

### How Reductions Are Logged

Every grammar rule has a semantic action that writes to `outlog`:

```yacc
simple_expression : simple_expression ADDOP term
{
    outlog << "At line no: " << lines << " simple_expression : simple_expression ADDOP term" << endl << endl;
    outlog << $1->getname() << $2->getname() << $3->getname() << endl << endl;
    $$ = new symbol_info($1->getname() + $2->getname() + $3->getname(), "simple_expr");
}
```

The parser also reconstructs the source fragment by concatenating the `getname()` values of child symbols — this is what produces lines like `a + b` in the log.

### Operator Precedence & Associativity

Bison's default LALR(1) parser would have shift/reduce conflicts without precedence declarations. These are resolved with `%left`/`%right`/`%nonassoc`:

```yacc
%nonassoc LOWER_THAN_ELSE
%nonassoc ELSE
%left LOGICOP
%left RELOP
%left ADDOP
%left MULOP
%right NOT
%left INCOP DECOP
```

Lower declarations bind tighter. `MULOP` (`*`, `/`, `%`) binds tighter than `ADDOP` (`+`, `-`), which matches C semantics.

### Dangling-Else Fix

The classic ambiguity: `if (x) if (y) a; else b;` — which `if` does `else` belong to? Bison's default resolution (shift) associates `else` with the innermost `if`. This is made explicit with:

```yacc
%nonassoc LOWER_THAN_ELSE
%nonassoc ELSE

statement : IF LPAREN expression RPAREN statement %prec LOWER_THAN_ELSE  // no-else rule
          | IF LPAREN expression RPAREN statement ELSE statement          // else rule
```

---

## How They Connect

### The Build Pipeline

```
yacc -d -y 22299129.y      →  y.tab.c  +  y.tab.h
g++ -w -c y.tab.c          →  y.o
flex 22299129.l            →  lex.yy.c
g++ -w -c lex.yy.c         →  l.o
g++ y.o l.o                →  a.exe
./a.exe InputOutput/input.txt
```

### The `y.tab.h` Bridge

The lexer includes `y.tab.h`, which contains `#define` constants for every token:

```c
#define IF 258
#define ID 259
#define CONST_INT 260
// ...
```

When the lexer says `return IF;`, it returns integer 258. The parser's LALR(1) table uses that integer to decide which grammar rule to apply next. This header is the critical bridge between the two tools — which is why `yacc -d` (the `-d` flag) is essential.

### File Descriptions

| File | Role |
|------|------|
| `src/22299129.l` | Flex lexer — defines tokens with regex rules; logs each recognised token to `outlog` |
| `src/22299129.y` | Bison parser — grammar rules with semantic actions; logs each reduction with line number |
| `src/symbol_info.h` | `symbol_info` class carrying a name and type string; used as `YYSTYPE` so every grammar symbol has an associated value |
| `src/script.sh` | Build script — runs `yacc`, compiles, links, runs `./a.exe InputOutput/input.txt` |

### How to Build and Run

```bash
cd Lab1
bash src/script.sh
```

Reads: `InputOutput/input.txt`
Writes: `22299129_log.txt` (combined token + reduction trace)

---

## Sample Walkthrough

Input (`InputOutput/input.txt`, lines 1–4):

```c
int bar(int a)
{
    return a;
}
```

Corresponding log output:

```
Line no 1: Token <INT> Lexeme int found
At line no: 1 type_specifier : INT
Line no 1: Token <ID> Lexeme bar found
Line no 1: Token <LPAREN> Lexeme ( found
Line no 1: Token <INT> Lexeme int found
At line no: 1 type_specifier : INT
Line no 1: Token <ID> Lexeme a found
At line no: 1 parameter_list : type_specifier ID
```

The lexer sees `int` → emits `Token <INT>`. The parser sees `INT` → reduces to `type_specifier`. The lexer sees `bar` → emits `Token <ID>`. This interleaving continues through the entire file.

---

## Golden Rules

1. **Keywords before identifiers**: list all keywords before `{id}` in the `.l` file so Flex recognizes them first.
2. **Longest-match wins**: Flex always picks the longest matching pattern. For tiebreaks, the first listed pattern wins.
3. **`y.tab.h` is the bridge**: the `-d` flag in `yacc` generates the token constants the lexer needs.
4. **`%prec` for ambiguities**: use `%prec` with dummy associativity declarations to resolve grammar conflicts without rewriting rules.
5. **No semantics yet**: Lab 1 logs reductions but does not insert symbols or check types — that starts in Lab 2.

---

## FAQ

**Q1. Why are `lex.yy.c` and `y.tab.c` not committed to git?**

Because they are generated files. Every build runs `flex` and `yacc` from scratch, producing them fresh. Committing them would clutter git history with machine-generated churn — `.gitignore` excludes them.

**Q2. What does `YYSTYPE` do?**

`#define YYSTYPE symbol_info*` tells both Flex and Bison that every grammar symbol carries a `symbol_info*` value. The lexer allocates the object and sets `yylval`; the parser receives it as `$1`, `$2`, etc. Inside actions, `$$ = $1` passes the value up the tree.

**Q3. How does the parser know which token the lexer returned?**

Through integer constants defined in `y.tab.h`. When the lexer says `return IF;`, it returns the integer `258`. The parser's LALR(1) parse table maps that integer to the shift/reduce action for `IF`. The `y.tab.h` file is the glue between the two tools.

**Q4. What is the difference between `%left`, `%right`, `%nonassoc`?**

- `%left` — left-associative: `a + b + c` parses as `(a + b) + c`
- `%right` — right-associative: `a = b = c` parses as `a = (b = c)`
- `%nonassoc` — non-associative: `a < b < c` is an error

`%nonassoc LOWER_THAN_ELSE` is a special trick: it's never matched by any input. It only exists to give the no-else `if` rule a lower precedence than the `ELSE` token, forcing the shift that associates `else` with the innermost `if`.

**Q5. Where does the output go?**

To `22299129_log.txt` in the working directory (where you ran the build). The parser's `main()` opens this file via `outlog.open("22299129_log.txt", ios::trunc)`.
