# Lab 3 — Deep Dive: Semantic Analysis

## Overview

Semantic analysis comes after lexical analysis and syntax analysis in the compiler pipeline. While the parser verifies grammar (is this sentence well-formed?), semantic analysis ensures the program is logically valid — types match, identifiers are declared, functions are called correctly, array indices are valid.

```
Input source → Lexer → Parser → Symbol Table → log.txt
                    ↓                      ↓
              Semantic Checks          error.txt
```

Lab 3 transforms the compiler from syntax-only checking to full semantic validation. The parser now calls into the symbol table for lookups, checks types on every operation, and writes all errors to `error.txt` alongside the existing `log.txt`. The system must report **all errors in one run** — it must not stop at the first one.

Semantic errors detected include:

- Type mismatches in assignment and expressions
- Undeclared identifiers (variables, functions)
- Incorrect function calls (wrong argument count, wrong types)
- Invalid array usage (non-integer index, using array name as scalar)
- Division/modulus by zero and modulus on floats
- Void variable declaration and void in expressions

---

## What Changed from Lab 2

### The Core Design Shift

In Lab 2, `symbol_table` mixed responsibilities: it stored symbols and also printed errors to `cout`. Lab 3 removes all printing from the data-structure layer. The table becomes silent — it returns a boolean or pointer, and the parser handles all error reporting.

| Aspect | Lab 2 | Lab 3 |
|--------|-------|-------|
| Error location | `cout` in symbol_table methods | `outerr` in parser actions |
| Error counting | None | `error_count` maintained accurately |
| Duplicate messages | Possible (table + parser) | Impossible (table is silent) |
| `print_error()` | Does not exist | Central error function |

```cpp
// Lab 2: symbol_table printed its own errors
bool insert(symbol_info* symbol) {
    if (current_scope->insert_in_scope(symbol)) return true;
    else {
        cout << "Error: Symbol " << symbol->get_name() << " already exists." << endl;
        return false;
    }
}

// Lab 3: symbol_table just returns status
bool insert(symbol_info* symbol) {
    return current_scope->insert_in_scope(symbol);
}
```

### New Parser Infrastructure

Three additions to `22299129.y`:

```cpp
ofstream outerr;         // error file stream
int error_count = 0;     // total semantic error counter

void print_error(string msg) {
    outerr << msg << endl << endl;
    error_count++;
}
```

Everything semantic goes through `print_error`. At end of parse, both `outlog` and `outerr` receive `"Total errors: N"`.

### Scope Table and Symbol Table — Unchanged in Structure

`scope_table.h` and `symbol_table.h` retain the same architecture from Lab 2:

- `scope_table`: per-scope hash table with separate chaining, `parent_scope` pointer
- `symbol_table`: scope manager with `enter_scope()`/`exit_scope()`, `lookup()` walks the parent chain

The difference is that `symbol_table::insert()` and `lookup()` now return plain booleans/pointers without printing anything. The parser owns all output.

`symbol_info.h` is unchanged in structure — its `data_type`, `return_type`, and parameter fields are now actively used for type checking rather than just storage.

---

## Scope Management in Detail

### How Scopes Are Created and Destroyed

The parser manages scopes through `symbol_table::enter_scope()` and `exit_scope()`:

```
Global scope (ID 1) — created at startup
  └── Function scope (ID 2) — created on function body entry (LCURL)
        └── Block scope (ID 3) — created on nested block entry (LCURL)
```

```yacc
compound_statement : LCURL statements RCURL
{
    // On LCURL: parser calls table->enter_scope(outlog)
    // Inside statements: all declarations go to the new scope
    // Before RCURL: table->print_all_scopes(outlog);
    // On RCURL: table->exit_scope(outlog);
}
```

### Variable Lookup with Scope Boundaries

When the parser encounters a variable reference like `x = 5;`, it calls `table->lookup("x")`. The lookup walks from the innermost scope outward:

```cpp
symbol_info* lookup(string name) {
    scope_table *temp = current_scope;
    while (temp != NULL) {
        symbol_info *found = temp->lookup_in_scope(name);
        if (found != NULL) return found;
        temp = temp->get_parent_scope();  // walk outward
    }
    return NULL;
}
```

If `x` is declared in both a function body and the global scope, the function-body version shadows the global one. If `x` is nowhere declared, `lookup` returns `NULL` — and the parser reports an "Undeclared variable" error.

---

## Parser Deep Dive: The 7 Semantic Errors

### Error 1 — Void Variable Declaration

```yacc
var_declaration : type_specifier declaration_list SEMICOLON
{
    if($1->get_name() == "void") {
        print_error("At line no: "+to_string(lines)+" variable type can not be void ");
    }
}
```

`void` means "no value" for function returns, not a storage type. A computer cannot allocate memory for "nothing."

Concrete error output:

```
At line no: 3 variable type can not be void 
```

### Error 2 — Array Misuse (three checks from two rules)

**Using an array name with brackets:**

```yacc
variable : ID LTHIRD expression RTHIRD
{
    symbol_info *found = table->lookup($1->get_name());
    if(found == NULL) {
        print_error("Undeclared variable "+$1->get_name());
    } else if(found->get_type() != "array") {
        print_error("variable is not of array type : "+$1->get_name());
    } else {
        if($3->get_data_type() != "int" && $3->get_data_type() != "error") {
            print_error("array index is not of integer type : "+$1->get_name());
        }
    }
}
```

Three errors from one rule: undeclared, not-an-array, non-integer index.

**Using an array name without brackets:**

```yacc
variable : ID
{
    symbol_info *found = table->lookup($1->get_name());
    if(found == NULL) { /* undeclared */ }
    else if(found->get_type() == "array") {
        print_error("variable is of array type : "+$1->get_name());
        $$->set_data_type("error");     // prevent cascading
    }
}
```

This catches the case where `arr` is declared as an array but used as a scalar.

Concrete error output:

```
At line no: 5 variable is not of array type : x
At line no: 7 array index is not of integer type : arr
At line no: 9 variable is of array type : arr
```

### Error 3 — Division and Modulus

```yacc
term : term MULOP unary_expression
{
    string op = $2->get_name();
    if(op == "%") {
        if($3->get_name() == "0") print_error("Modulus by 0 ");
        else if(tt != "int" || ut != "int") print_error("Modulus operator on non integer type ");
    } else if(op == "/") {
        if($3->get_name() == "0") print_error("Division by zero ");
    }
}
```

Concrete error output:

```
At line no: 12 Modulus by 0 
At line no: 15 Division by zero 
At line no: 18 Modulus operator on non integer type 
```

### Error 4 — Assignment Type Warning

```yacc
expression : variable ASSIGNOP logic_expression
{
    string ltype = $1->get_data_type();
    string rtype = $3->get_data_type();
    if(ltype == "int" && rtype == "float") {
        print_error("Warning: Assignment of float value into variable of integer type ");
    }
}
```

Assigning `float` to `int` is legal in C but silently loses the fractional part — the compiler warns rather than errors.

### Error 5 — Duplicate Parameter Names

```yacc
parameter_list : parameter_list COMMA type_specifier ID
{
    bool dup = false;
    for(int i = 0; i < param_names.size(); i++) {
        if(param_names[i] == $4->get_name()) { dup = true; break; }
    }
    if(dup) {
        print_error("Multiple declaration of variable "+$4->get_name()
                     +" in parameter of "+current_func_name);
    } else {
        param_names.push_back($4->get_name());
    }
}
```

This check happens before the symbol table is involved because the function scope hasn't been opened yet. A temporary vector (`param_names`) is scanned manually.

### Error 6 — Void in Expressions

```yacc
simple_expression : simple_expression ADDOP term
{
    string st = $1->get_data_type(), tt = $3->get_data_type();
    if(st == "void" || tt == "void") {
        print_error("operation on void type ");
        res = "error";
    }
}
```

If `printHello()` returns `void`, writing `5 + printHello()` asks the compiler to add 5 to nothing. The result type is set to `"error"` to prevent cascading false errors downstream.

### Error 7 — Function Call Validation (the most complex check)

```yacc
factor : ID LPAREN argument_list RPAREN
{
    symbol_info *func = table->lookup($1->get_name());
    if(func == NULL) { print_error("Undeclared function: "+$1->get_name()); }
    else if(func->get_type() != "func_def") { print_error($1->get_name()+" is not a function"); }
    else {
        // unpack comma-separated argument types via stringstream
        vector<string> call_types;
        stringstream ss($3->get_data_type());
        string tok;
        while(getline(ss, tok, ',')) call_types.push_back(tok);

        // headcount
        if(func->get_no_of_parameters() != (int)call_types.size()) {
            print_error("Inconsistencies in number of arguments in function call: "
                        +$1->get_name());
        } else {
            // type matching
            vector<string> ptypes = func->get_parameter_types();
            for(int i = 0; i < ptypes.size(); i++) {
                if(ptypes[i] == "int" && call_types[i] == "float")
                    print_error("argument "+to_string(i+1)
                                +" type mismatch in function call: "+$1->get_name());
            }
        }
    }
}
```

Argument types are collected during the `argument_list` rule and glued into a comma-separated string (e.g., `"int,float,int"`) because Bison's `$$` can hold a single value. The `stringstream` trick splits them back out for comparison.

Concrete error output:

```
At line no: 22 Undeclared function: foo
At line no: 25 Inconsistencies in number of arguments in function call: bar
At line no: 28 argument 2 type mismatch in function call: baz
```

---

## Type Propagation

Type information is born at the leaves (literals and variables) and climbs up the grammar tree through `set_data_type`:

**Step 1 — Leaves:** `CONST_INT` → `set_data_type("int")`, `CONST_FLOAT` → `set_data_type("float")`

**Step 2 — Pass up through intermediate rules:**

```yacc
term : unary_expression
{
    $$->set_data_type($1->get_data_type());  // copy the child's type up
}
```

**Step 3 — Arithmetic promotion at binary operations:**

```yacc
simple_expression : simple_expression ADDOP term
{
    string res = (st == "float" || tt == "float") ? "float" : "int";
    $$->set_data_type(res);
}
```

`5 + 3.2`: left is `int`, right is `float` → result is `float`. This type climbs up and eventually reaches the assignment rule, where it triggers the float→int warning.

**Step 4 — RELOP/LOGICOP always produce int:**

```yacc
logic_expression : rel_expression LOGICOP rel_expression
{
    string res = "int";  // comparisons always return int (0 or 1) in C
    // ... error checks ...
    $$->set_data_type(res);
}
```

In C there is no boolean type — comparisons return integer 0 or 1. The compiler enforces this by hardcoding `"int"` as the result of any relational or logical expression, regardless of operand types.

---

## Error Handling Design

### Cascading Error Prevention

A critical design detail: when an error occurs, result types are set to `"error"` rather than leaving them undefined:

```yacc
logic_expression : rel_expression LOGICOP rel_expression
{
    string res = "int";  // default
    if(t1 == "void" || t3 == "void") { print_error("operation on void type"); res = "error"; }
    else if(t1 == "error" || t3 == "error") res = "error";  // propagate silently
    $$->set_data_type(res);
}
```

If `undeclared_var + 10` were compiled, the undeclared variable would get type `"error"`. Without this propagation, the `+ 10` would trigger a second spurious error about adding to an unknown type. The `"error"` string silently propagates so only one error is reported for one programmer mistake.

### Why Errors Must Not Stop the Parser

Lab 3 requires reporting all errors in one run. If the parser called `exit()` on the first error, any program with multiple bugs would only ever show the first one — making debugging painful. The parser uses `print_error()` (which never aborts) to keep going through the entire file.

---

## Golden Rules

1. **The parser owns errors**: `symbol_table` is silent — it only returns status. All formatting, counting, and output goes through `print_error()`.
2. **`"error"` propagates silently**: when a subexpression fails type checking, set its type to `"error"`. Parent rules check for `"error"` and skip further complaints.
3. **Types propagate upward**: leaves set their type (`int`, `float`), binary operators promote, results flow up to assignment.
4. **Scopes walk outward**: `lookup()` starts at the innermost scope and follows `parent_scope` pointers — first match wins.
5. **Report all errors**: never call `exit()` on a semantic error. Accumulate them all so the programmer sees every problem in one run.

---

## FAQ

**Q1. Why does `symbol_table` stop printing errors in Lab 3?**

To eliminate duplicate messages. In Lab 2, both the table and the parser could print errors for the same problem. Lab 3 centralizes all error output in the parser, where it can include line numbers, contextual messages, and accurate error counts.

**Q2. What does the `"error"` type string do?**

It prevents cascading errors. If `x` is undeclared and appears in `x + 5`, without the `"error"` type the compiler would report two errors: "Undeclared variable x" and "Type mismatch in addition." With `"error"` propagation, it only reports the first.

**Q3. How does `argument_list` store multiple types in a single `$$`?**

Bison's `$$` holds one `symbol_info*`. The solution is to concatenate types into a comma-separated string (e.g., `"int,float,int"`). The callee splits it back with a `stringstream` and `getline` with `','` delimiter.

**Q4. When does the parser check for duplicate parameter names?**

Before the function scope is created. The check uses a `param_names` vector because the symbol table isn't yet aware of the new function's scope. Once the scope is entered, parameters are inserted normally — the scope table handles duplicates from that point.

**Q5. What files are produced?**

- `22299129_log.txt` — token traces, reduction traces, scope events, symbol table snapshots
- `22299129_error.txt` — all semantic errors with line numbers, plus `"Total errors: N"` at the end
