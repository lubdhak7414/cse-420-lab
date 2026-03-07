# Lab 4 — Deep Dive: Intermediate Code Generation (AST + Three-Address Code)

## Overview

Lab 4 adds a two-pass compilation architecture on top of Lab 3. Think of this project as a small pipeline program that takes C-like code and turns it into something easier for a compiler to work with:

```
Input source → Lexer → Parser → AST → Three-Address Code
```

**Pass 1 (Parsing + AST Building):** As the parser reads the source code, it builds an Abstract Syntax Tree (AST) — a tree representation of the program where operators are parent nodes and operands are children.

**Pass 2 (Traversal + Code Generation):** Once the entire AST is built, `ThreeAddrCodeGenerator` walks it from the root. As it visits each node, it generates simple, assembly-like instructions called Three-Address Code (TAC). The full program structure is known before a single line of output is emitted.

All semantic checks from Lab 3 are still active — the compiler still produces `error.txt` alongside `log.txt`. Lab 4 adds `code.txt` as a third output.

---

## The AST (`ast.h`)

### What an AST Is

Instead of remembering the source program as text, the AST remembers it as a tree of connected objects. The parser creates these objects while it reads the code. Later, the TAC generator walks them recursively to produce output.

For `b + 5`, the AST is:

```
BinaryOpNode("+")
├── VarNode("b")
└── ConstNode("5")
```

### Node Hierarchy

Every node inherits from `ASTNode` and implements:

```cpp
virtual string generate_code(ofstream& outcode, map<string,string>& symbol_to_temp,
                              int& temp_count, int& label_count) const = 0;
```

Expression nodes (they return a temporary name like `"t3"`):

| Node | Represents |
|------|------------|
| `VarNode` | Variable access (`x`) or array access (`arr[i]`) |
| `ConstNode` | Literal constants (`5`, `3.14`) |
| `BinaryOpNode` | Binary operations (`a + b`, `x < y`, `p && q`) |
| `UnaryOpNode` | Unary operations (`-x`, `!flag`) |
| `AssignNode` | Assignment (`x = expr`) |
| `FuncCallNode` | Function calls (`f(a, b)`) |

Statement nodes (they emit lines to the output file and return `""`):

| Node | Represents |
|------|------------|
| `ExprStmtNode` | Expression used as a statement |
| `BlockNode` | Compound statement `{ ... }` |
| `IfNode` | `if`/`if-else` |
| `WhileNode`, `ForNode` | Loops |
| `ReturnNode` | `return expr` |
| `DeclNode` | Variable declarations (emits a comment) |
| `FuncDeclNode` | Function definition header + body |
| `ProgramNode` | Root of the entire AST |

### How Nodes Are Created by the Parser

The parser creates AST nodes inside grammar actions and attaches them to the `symbol_info` result using `set_ast_node()`:

```cpp
// expression : variable ASSIGNOP logic_expression
AssignNode* assignNode = new AssignNode(
    (VarNode*)$1->get_ast_node(),
    (ExprNode*)$3->get_ast_node(),
    $$->get_data_type()
);
$$->set_ast_node(assignNode);
```

Higher-level grammar rules retrieve the node with `get_ast_node()` and pass it to their own node constructor. The tree grows bottom-up as Bison reduces productions.

---

## Three-Address Code (`three_addr_code.h`)

### What TAC Is

Three-address code is an intermediate representation where each instruction has at most three operands — usually two sources and one destination:

```
t0 = a + b      // Valid TAC
t1 = a + b * c  // Invalid TAC — must be broken into two instructions
```

Complex expressions are flattened into a sequence of simple steps. Control flow (`if`/`while`) becomes explicit labels and `goto` instructions.

### The ThreeAddrCodeGenerator Class

`ThreeAddrCodeGenerator` is a coordinator, not the place where individual TAC instructions are decided. It holds:

- `ProgramNode* ast_root` — the root of the built AST
- `ofstream& outcode` — where TAC is written
- `map<string, string> symbol_to_temp` — cache from variable name to current temporary
- `int temp_count` — counter for `t0`, `t1`, `t2`, ...
- `int label_count` — counter for `L0`, `L1`, `L2`, ...

The `generate()` method does three things: write a header, call `ast_root->generate_code(...)`, write a footer. All the actual TAC lines come from the node methods in `ast.h`.

---

## How They Connect

### The Golden Rules of TAC Generation

1. **Temporaries (`t0`, `t1`, ...)**: every time you calculate something, put the result in a fresh temporary variable. `temp_count` is passed by reference so all nodes share one counter.

2. **Labels (`L0`, `L1`, ...)**: there are no `if` blocks or `while` loops in TAC. Instead, use `goto` instructions jumping to labels. `label_count` is similarly shared.

3. **Symbol caching (`symbol_to_temp`)**: to avoid repeatedly loading the same variable, keep a map from variable name to temp. When a variable is assigned a new value, clear its cache entry — the old temporary is now stale.

### Concrete Examples

**Variables and constants:**

```
// Source: arr[i + 1]
t1 = i
t2 = 1
t3 = t1 + t2
t4 = arr[t3]
```

**Assignment:**

```
// Source: x = y + 1;
t1 = y
t2 = 1
t3 = t1 + t2
x = t3         // cache for 'x' must be cleared!
```

**Function call:**

```
// Source: result = add(a, 5);
t1 = a
param t1
t2 = 5
param t2
t3 = call add, 2
result = t3
```

**If-else:**

```
// Source: if (x < 10) { a = 1; } else { a = 2; }
t1 = x
t2 = 10
t3 = t1 < t2
if t3 goto L1    // condition true -> L1
goto L2          // condition false -> L2

L1:
t4 = 1
a = t4
goto L3          // done, jump to end

L2:
t5 = 2
a = t5

L3:
```

**While loop:**

```
// Source: while (i < 5) i = i + 1;
L1:              // start of loop
t1 = i
t2 = 5
t3 = t1 < t2
if t3 goto L2    // enter body
goto L3          // exit loop

L2:
t4 = i
t5 = 1
t6 = t4 + t5
i = t6
goto L1          // back to start

L3:
```

### Scoping of Temporaries

`BlockNode`, `IfNode`, `WhileNode`, and `ForNode` pass a **copy** of `symbol_to_temp` into their child code generation. This prevents temp mappings from leaking across scopes — changes inside a block don't permanently overwrite the outer map.

`ProgramNode` **clears** the map between top-level units (functions). This prevents `t1` loading `x` in `main()` from being confused with `x` in a completely different function.

### Declarations Don't Emit Code

Variable declarations (`DeclNode`) just emit a comment:

```
// Declaration: int x
```

The variable is entered in the symbol table during parsing, but it doesn't need a TAC instruction — there is no value to compute yet. The cache entry for `x` is also cleared in case it was shadowed by an earlier function.

---

## FAQ

**Q1. What is this system implementing?**

An AST-based Three-Address Code generator — the frontend/middle-end of a compiler. It reads C-like source, validates it semantically, builds an in-memory tree of the program, and walks that tree to emit simplified instructions.

**Q2. Why use an AST instead of generating code directly during parsing?**

- Separation of concerns: syntax validation is separate from code generation.
- An AST can be traversed multiple times — once for semantic analysis, again for optimisation, again for code generation.
- Portability: multiple target formats can be generated from the same tree.
- The full program structure is known before code emission begins, enabling forward references and cross-function analysis.

**Q3. What is Three-Address Code?**

An intermediate representation where each instruction has at most three operands (two sources + one destination). Complex expressions are broken into multiple instructions, each doing one small operation. TAC is simpler than source code and closer to assembly, making it a good stepping stone for later compiler stages.
