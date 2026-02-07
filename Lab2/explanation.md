# Lab 2 — Deep Dive: Symbol Table Generation

## Overview

Lab 2 extends the lexical/syntax analysis from Lab 1 by introducing a working symbol table subsystem with scope handling. Instead of only recognising grammar productions, the system now records program symbols (variables, arrays, functions), tracks visibility by scope, and prints scope-table states during parsing.

```
Input source → Lexer → Parser → Symbol Table → Log output
                                (insert/lookup/scope)
```

The parser actions call into `symbol_table` at key points: when a variable is declared, when a function is defined, when entering or exiting a block. The log file interleaves token traces, reduction traces, scope creation/destruction events, and full symbol table snapshots.

The core idea in one sentence: represent each block with a small hash table (`scope_table`), push a new table when entering a block and pop it when leaving; store each symbol's full metadata in `symbol_info` and make `symbol_table` walk the chain of scopes for lookups.

---

## Symbol Info (`symbol_info.h`)

`symbol_info.h` defines the symbol abstraction used throughout parser semantic actions and symbol table storage. Every identifier, function, and array entry is represented as a `symbol_info` object.

### Data Members

- `string name` — lexeme/symbol name (e.g. `x`, `sum`, `arr`)
- `string type` — category: `var`, `array`, `func_def`, or token tags like `ID`
- `string data_type` — variable/array data type (`int`, `float`, etc.)
- `string return_type` — function return type
- `vector<string> parameter_types` — function parameter types list
- `vector<string> parameter_names` — function parameter names list
- `int no_of_parameters` — number of function parameters
- `int array_size` — size of array symbols

### How the Class Is Used

The constructor takes only `name` and `type`, so the object is created immediately when parsing encounters a name. Semantic metadata is filled in later via setters:

- Variable declarations: `set_data_type("int")`
- Arrays: `set_data_type(...)` + `set_array_size(...)`
- Functions: `set_return_type(...)`, `set_parameter_names(...)`, `set_parameter_types(...)`, `set_no_of_parameters(...)`

Because all table APIs operate with `symbol_info*`, this class is the common semantic payload across the lexer, parser, and symbol-table layers.

---

## Scope Table (`scope_table.h`)

`scope_table` represents a single lexical scope — global scope, function body, or block scope. It is responsible for storing and retrieving symbols declared only in that scope.

### Hash Table Implementation

Internal storage is `vector<list<symbol_info*>> table`. The hash function sums the ASCII values of the identifier's characters and takes modulo `bucket_count`:

```cpp
int hash_function(string name) {
    int hash_value = 0;
    for (char c : name) hash_value += c;
    return hash_value % bucket_count;
}
```

Example with `bucket_count = 5`: `'A'` (ASCII 65) → bucket 0; `'f'` (ASCII 102) → bucket 2; `'a'` (ASCII 97) → bucket 2 — a collision. Both `a` and `f` end up in bucket 2's linked list. Collisions are resolved by separate chaining.

The `table.resize(bucket_count)` call in the constructor is critical. A `vector<list<T>>` starts with size 0; without the resize, any attempt to access `table[i]` would cause a segmentation fault.

### Insert, Lookup, Delete

- `insert_in_scope(symbol_info*)`: compute bucket, scan the list to prevent a duplicate name in the same scope, append if new. Returns `false` on duplicate.
- `lookup_in_scope(string name)`: hash the name, scan the bucket, return the pointer or `NULL`.
- `delete_from_scope(symbol_info*)`: find by name in the bucket list and `.erase()` it.

### Printing and Destruction

`print_scope_table(ofstream&)` iterates every bucket and prints symbol details. For `func_def` symbols it prints return type and parameter details; for `array` it prints the size.

The destructor loops through all buckets and calls `delete` on every `symbol_info*`. This is important: the table owns the symbol objects it contains, so destroying a scope frees the symbols inside it. Skipping `delete` here would cause a memory leak — the pointers would be gone but the heap objects would persist.

---

## Symbol Table (`symbol_table.h`)

`symbol_table` is the scope manager over multiple `scope_table` objects. It is the API the parser calls for all scope transitions and visibility-aware lookups.

### Architecture

The "stack" is implicit: `current_scope` always points to the innermost active scope; each `scope_table` holds a `parent_scope` pointer to the one outside it:

```
global (ID 1) ← function (ID 2) ← nested block (ID 3) ← deeper block (ID 4)
```

The three private members are `scope_table* current_scope`, `int bucket_count`, and `int current_scope_id`.

### enter_scope / exit_scope

```cpp
// enter_scope
current_scope_id++;
scope_table *new_scope = new scope_table(bucket_count, current_scope_id, current_scope);
current_scope = new_scope;
outlog << "New ScopeTable with ID " + to_string(current_scope_id) + " created";

// exit_scope
scope_table *temp = current_scope;
current_scope = current_scope->get_parent_scope();
delete temp;   // destructor fires: prints and frees all symbols in this scope
outlog << "Scopetable with ID " + to_string(removed_scope_id) + " removed";
```

Deleting `temp` triggers `~scope_table()`, which prints the scope contents and frees memory. This is why you see the scope dump in the log immediately before the "removed" message.

### Lookup — the most important method

```cpp
symbol_info* lookup(string name) {
    scope_table *temp = current_scope;
    while (temp != NULL) {
        symbol_info *found = temp->lookup_in_scope(name);
        if (found != NULL) return found;
        temp = temp->get_parent_scope();
    }
    return NULL;
}
```

This implements lexical scoping. The nearest declaration in the innermost scope is found first. If `x` is declared in both a function body and the global scope, the function-body version shadows the global one. A variable declared nowhere returns `NULL`.

### print_all_scopes

`print_all_scopes` uses the same `while (temp != NULL)` traversal, calling `print_scope_table` at each level. When called from the parser, it shows the full stack from the current innermost scope out to the global scope — a snapshot of everything the compiler holds in memory at that moment.

---

## Parser Integration (`22299129.y`)

### Global State

```cpp
symbol_table *table;
vector<string> var_list;
vector<string> param_names;
vector<string> param_types;
int no__of_params = 0;
```

`var_list` temporarily holds variable names declared in the current `declaration_list` so `var_declaration` can assign their type all at once after the full type specifier is known. `param_names`/`param_types` do the same for function parameters.

### Variable Declarations — a two-step process

Names are inserted immediately (so duplicates are caught right away):

```cpp
// declaration_list: ID found
symbol_info *var = new symbol_info(name, "var");
table->insert(var);
var_list.push_back(name);
```

Types are assigned after the full declaration is reduced:

```cpp
// var_declaration: type_specifier known
for (auto &n : var_list) {
    symbol_info *v = table->lookup(n);
    v->set_data_type(current_type);
}
var_list.clear();
```

This separation ensures duplicate names are detected at insertion time, before the type is known.

### Function Definitions

```cpp
symbol_info *func = new symbol_info(func_name, "func_def");
func->set_return_type(ret_type);
func->set_parameter_names(param_names);
func->set_parameter_types(param_types);
func->set_no_of_parameters(no_of_params);
table->insert(func);
```

The function symbol is inserted into the current (outer) scope before the body's compound statement opens a new scope. This means the function name is visible inside its own body (enabling recursion).

### Scope Management in compound_statement

```cpp
// on LCURL
table->enter_scope(outlog);
for (int i = 0; i < param_names.size(); i++) {
    symbol_info *param = new symbol_info(param_names[i], "var");
    param->set_data_type(param_types[i]);
    table->insert(param);
}

// before RCURL
table->print_all_scopes(outlog);
table->exit_scope(outlog);
```

Parameters are pushed into the function-local scope right after scope creation — this is why the parameter symbols appear in the innermost scope of the dump rather than the outer scope.

### main() Startup

```cpp
table = new symbol_table(10);  // 10 buckets per scope
table->enter_scope(outlog);    // create the global scope
yyparse();
```

---

## What the Output Shows

The log file interleaves four kinds of lines:

1. **Grammar reduction traces**: `At line no: 1 parameter_list : type_specifier ID`
2. **Reconstructed source fragments**: `int a` (the concatenated `getname()` values)
3. **Scope events**: `New ScopeTable with ID 2 created` / `Scopetable with ID 2 removed`
4. **Symbol-table snapshots**: printed by `table->print_all_scopes(outlog)` at the `start : program` reduction

### Concrete Example

For this input:

```c
int sum(int a, int b) {
    int t;
    t = a + b;
    return t;
}
```

The log output includes:

```
Line no 1: Token <INT> Lexeme int found
At line no: 1 type_specifier : INT
Line no 1: Token <ID> Lexeme sum found
... (parameter reductions) ...
New ScopeTable with ID 2 created
ScopeTable # 2
0 --> 
< a : ID >
Variable
Type: int

1 --> 
< b : ID >
Variable
Type: int

... (expression reductions) ...
Scopetable with ID 2 removed
```

- Global scope (ID 1) is created at startup.
- Parser reduces the parameter list, pushing `"a"` and `"b"` into `param_names`.
- Function symbol `sum` (type `func_def`, return `int`, 2 params) is inserted into scope 1.
- `{` triggers `enter_scope` → scope 2 created.
- Parameters `a` and `b` are inserted into scope 2 as `var` symbols with `data_type = "int"`.
- `int t;` — `t` is inserted into scope 2.
- `}` triggers `print_all_scopes` (showing scopes 2 and 1) then `exit_scope` (scope 2 deleted).
- At end of parse, scope 1 remains and is dumped in the final symbol table snapshot.

---

## Golden Rules

1. **Separate insertion from typing**: insert names immediately to catch duplicates; assign types later once the full declaration is known.
2. **Insert function before body scope**: the function name must be in the outer scope so it is visible inside its own body (recursion).
3. **Scope chain for lexical scoping**: `lookup()` walks from innermost scope outward — the first match wins, implementing shadowing.
4. **Destructor owns symbols**: `~scope_table()` deletes every `symbol_info*` it holds. When a scope is exited, all its symbols are freed.
5. **`table.resize` prevents segfaults**: a `vector` starts empty; `resize(bucket_count)` is required before any bucket access.

---

## FAQ

**Q1. Why not use a real stack for scopes?**

The `parent_scope` pointer chain is a linked list, which works like a stack. The pointer representation makes it easy to print all scopes from innermost to outermost by following the chain. A `std::stack` wouldn't offer this traversal.

**Q2. What happens if a variable is declared twice in the same scope?**

`insert_in_scope` scans the bucket for duplicates and returns `false` if the name already exists. In Lab 2, the parser logs this to `cout` but does not stop parsing. In Lab 3, error reporting moves to `error.txt` with proper error counting.

**Q3. Why are parameters added *after* `enter_scope`?**

Because parameters belong to the function body's scope, not the outer (global) scope. Entering the function scope first, then inserting parameters, means they appear in the correct scope table in the log output.

**Q4. How does `print_all_scopes` show the full state?**

It starts at `current_scope` (innermost) and follows `parent_scope` pointers to the global scope. Called just before `exit_scope`, it captures the complete snapshot of every active scope at that moment.

**Q5. Why 10 buckets per scope?**

The bucket count is an arbitrary choice. A larger count reduces collisions but uses more memory. For a teaching compiler, 10 is small enough to produce readable log output while still demonstrating hash collisions (e.g., `'a'` and `'f'` collide at bucket 2).
