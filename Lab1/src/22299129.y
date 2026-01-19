%{

#include "symbol_info.h"

#define YYSTYPE symbol_info*

int yyparse(void);
int yylex(void);

extern FILE *yyin;

ofstream outlog;

int lines = 1;

// declare any other variables or functions needed here
void yyerror(char *msg);

%}

%token ID CONST_INT CONST_FLOAT
%token IF ELSE FOR WHILE DO BREAK CONTINUE
%token INT CHAR FLOAT DOUBLE VOID RETURN SWITCH CASE DEFAULT GOTO PRINTLN
%token ADDOP MULOP INCOP DECOP RELOP ASSIGNOP LOGICOP NOT
%token LPAREN RPAREN LCURL RCURL LTHIRD RTHIRD COMMA COLON SEMICOLON
%token ERROR

// nicher egula dewa bhul hoise
%nonassoc LOWER_THAN_ELSE
%nonassoc ELSE
%left LOGICOP
%left RELOP
%left ADDOP
%left MULOP
%right NOT
%left INCOP DECOP

%start start

%%

start
    : program
    {
        outlog << "At line no: " << lines << " start : program" << endl << endl;
        $$ = $1;
    }
    ;

program
    : program unit
    {
        outlog << "At line no: " << lines << " program : program unit" << endl << endl;
        outlog << $1->getname() << "\n" << $2->getname() << endl << endl;
        $$ = new symbol_info($1->getname() + "\n" + $2->getname(), "program");
    }
    | unit
    {
        outlog << "At line no: " << lines << " program : unit" << endl << endl;
        $$ = $1;
    }
    ;

unit
    : var_declaration
    {
        $$ = $1;
    }
    | func_definition
    {
        $$ = $1;
    }
    ;

func_definition
    : type_specifier ID LPAREN parameter_list RPAREN compound_statement
    {
        outlog << "At line no: " << lines << " func_definition : type_specifier ID LPAREN parameter_list RPAREN compound_statement" << endl << endl;
        outlog << $1->getname() << " " << $2->getname() << "(" << $4->getname() << ")\n" << $6->getname() << endl << endl;
        $$ = new symbol_info($1->getname() + " " + $2->getname() + "(" + $4->getname() + ")\n" + $6->getname(), "func_def");
    }
    | type_specifier ID LPAREN RPAREN compound_statement
    {
        outlog << "At line no: " << lines << " func_definition : type_specifier ID LPAREN RPAREN compound_statement" << endl << endl;
        outlog << $1->getname() << " " << $2->getname() << "()\n" << $5->getname() << endl << endl;
        $$ = new symbol_info($1->getname() + " " + $2->getname() + "()\n" + $5->getname(), "func_def");
    }
    ;

parameter_list
    : parameter_list COMMA type_specifier ID
    {
        $$ = new symbol_info($1->getname() + ", " + $3->getname() + " " + $4->getname(), "param_list");
    }
    | parameter_list COMMA type_specifier
    {
        $$ = new symbol_info($1->getname() + ", " + $3->getname(), "param_list");
    }
    | type_specifier ID
    {
        $$ = new symbol_info($1->getname() + " " + $2->getname(), "param");
    }
    | type_specifier
    {
        $$ = new symbol_info($1->getname(), "param");
    }
    ;

compound_statement
    : LCURL statements RCURL
    {
        outlog << "At line no: " << lines << " compound_statement : LCURL statements RCURL" << endl << endl;
        $$ = new symbol_info("{\n" + $2->getname() + "}\n", "compound");
    }
    | LCURL RCURL
    {
        outlog << "At line no: " << lines << " compound_statement : LCURL RCURL" << endl << endl;
        $$ = new symbol_info("{ }", "compound");
    }
    ;

var_declaration
    : type_specifier declaration_list SEMICOLON
    {
        outlog << "At line no: " << lines << " var_declaration : type_specifier declaration_list SEMICOLON" << endl << endl;
        $$ = new symbol_info($1->getname() + " " + $2->getname() + ";", "var_declaration");
    }
    ;

type_specifier
    : INT
    {
        $$ = new symbol_info("int", "type");
    }
    | FLOAT
    {
        $$ = new symbol_info("float", "type");
    }
    | VOID
    {
        $$ = new symbol_info("void", "type");
    }
    ;

declaration_list
    : declaration_list COMMA ID
    {
        outlog << "At line no: " << lines << " declaration_list : declaration_list COMMA ID" << endl << endl;
        $$ = new symbol_info($1->getname() + ", " + $3->getname(), "declaration_list");
    }
    | declaration_list COMMA ID LTHIRD CONST_INT RTHIRD
    {
        outlog << "At line no: " << lines << " declaration_list : declaration_list COMMA ID LTHIRD CONST_INT RTHIRD" << endl << endl;
        $$ = new symbol_info($1->getname() + ", " + $3->getname() + "[" + $5->getname() + "]", "declaration_list");
    }
    | ID
    {
        $$ = $1;
    }
    | ID LTHIRD CONST_INT RTHIRD
    {
        outlog << "At line no: " << lines << " declaration_list : ID LTHIRD CONST_INT RTHIRD" << endl << endl;
        $$ = new symbol_info($1->getname() + "[" + $3->getname() + "]", "declaration_list");
    }
    ;

statements
    : statement
    {
        $$ = $1;
    }
    | statements statement
    {
        $$ = new symbol_info($1->getname() + $2->getname(), "stmts");
    }
    ;

statement
    : var_declaration
    {
        $$ = $1;
    }
    | expression_statement
    {
        $$ = $1;
    }
    | compound_statement
    {
        $$ = $1;
    }
    | FOR LPAREN expression_statement expression_statement expression RPAREN statement
    {
        outlog << "At line no: " << lines << " statement : FOR LPAREN expression_statement expression_statement expression RPAREN statement" << endl << endl;
        outlog << "for(" << $3->getname() << $4->getname() << $5->getname() << ")\n" << $7->getname() << endl << endl;
        $$ = new symbol_info("for(" + $3->getname() + $4->getname() + $5->getname() + ")\n" + $7->getname(), "stmnt");
    }
    | IF LPAREN expression RPAREN statement %prec LOWER_THAN_ELSE
    {
        outlog << "At line no: " << lines << " statement : IF LPAREN expression RPAREN statement" << endl << endl;
        $$ = new symbol_info("if(" + $3->getname() + ")\n" + $5->getname(), "stmnt");
    }
    | IF LPAREN expression RPAREN statement ELSE statement
    {
        outlog << "At line no: " << lines << " statement : IF LPAREN expression RPAREN statement ELSE statement" << endl << endl;
        $$ = new symbol_info("if(" + $3->getname() + ")\n" + $5->getname() + "else\n" + $7->getname(), "stmnt");
    }
    | WHILE LPAREN expression RPAREN statement
    {
        outlog << "At line no: " << lines << " statement : WHILE LPAREN expression RPAREN statement" << endl << endl;
        $$ = new symbol_info("while(" + $3->getname() + ")\n" + $5->getname(), "stmnt");
    }
    | PRINTLN LPAREN ID RPAREN SEMICOLON
    {
        outlog << "At line no: " << lines << " statement : PRINTLN LPAREN ID RPAREN SEMICOLON" << endl << endl;
        $$ = new symbol_info("printf(" + $3->getname() + ");", "stmnt");
    }
    | RETURN expression SEMICOLON
    {
        outlog << "At line no: " << lines << " statement : RETURN expression SEMICOLON" << endl << endl;
        $$ = new symbol_info("return " + $2->getname() + ";", "stmnt");
    }
    ;

expression_statement
    : SEMICOLON
    {
        $$ = new symbol_info(";", "expr_stmt");
    }
    | expression SEMICOLON
    {
        $$ = new symbol_info($1->getname() + ";", "expr_stmt");
    }
    ;

variable
    : ID
    {
        $$ = $1;
    }
    | ID LTHIRD expression RTHIRD
    {
        $$ = new symbol_info($1->getname() + "[" + $3->getname() + "]", "variable");
    }
    ;

expression
    : logic_expression
    {
        $$ = $1;
    }
    | variable ASSIGNOP logic_expression
    {
        outlog << "At line no: " << lines << " expression : variable ASSIGNOP logic_expression" << endl << endl;
        $$ = new symbol_info($1->getname() + $2->getname() + $3->getname(), "expr");
    }
    ;

logic_expression
    : rel_expression
    {
        $$ = $1;
    }
    | rel_expression LOGICOP rel_expression
    {
        $$ = new symbol_info($1->getname() + $2->getname() + $3->getname(), "logic_expr");
    }
    ;

rel_expression
    : simple_expression
    {
        $$ = $1;
    }
    | simple_expression RELOP simple_expression
    {
        $$ = new symbol_info($1->getname() + $2->getname() + $3->getname(), "rel_expr");
    }
    ;

simple_expression
    : term
    {
        $$ = $1;
    }
    | simple_expression ADDOP term
    {
        $$ = new symbol_info($1->getname() + $2->getname() + $3->getname(), "simple_expr");
    }
    ;

term
    : unary_expression
    {
        $$ = $1;
    }
    | term MULOP unary_expression
    {
        $$ = new symbol_info($1->getname() + $2->getname() + $3->getname(), "term");
    }
    ;

unary_expression
    : ADDOP unary_expression
    {
        $$ = new symbol_info($1->getname() + $2->getname(), "unary_expr");
    }
    | NOT unary_expression
    {
        $$ = new symbol_info($1->getname() + $2->getname(), "unary_expr");
    }
    | factor
    {
        $$ = $1;
    }
    ;

factor
    : variable
    {
        $$ = $1;
    }
    | ID LPAREN argument_list RPAREN
    {
        $$ = new symbol_info($1->getname() + "(" + $3->getname() + ")", "factor");
    }
    | LPAREN expression RPAREN
    {
        $$ = new symbol_info("(" + $2->getname() + ")", "factor");
    }
    | CONST_INT
    {
        $$ = $1;
    }
    | CONST_FLOAT
    {
        $$ = $1;
    }
    | variable INCOP
    {
        $$ = new symbol_info($1->getname() + $2->getname(), "factor");
    }
    | variable DECOP
    {
        $$ = new symbol_info($1->getname() + $2->getname(), "factor");
    }
    ;

argument_list
    : arguments
    {
        $$ = $1;
    }
    |
    {
        $$ = new symbol_info("", "arguments");
    }
    ;

arguments
    : arguments COMMA logic_expression
    {
        $$ = new symbol_info($1->getname() + ", " + $3->getname(), "arguments");
    }
    | logic_expression
    {
        $$ = $1;
    }
    ;

%%

void yyerror(char *msg)
{
    outlog << "At line no: " << lines << " " << msg << endl << endl;
}

int main(int argc, char *argv[])
{
    if(argc != 2)
    {
        cout << "Please provide input file name" << endl;
        return 0;
    }

    yyin = fopen(argv[1], "r");
    outlog.open("22299129_log.txt", ios::trunc);

    if(yyin == NULL)
    {
        cout << "Couldn't open file" << endl;
        return 0;
    }

    yyparse();

    outlog << "Total lines: " << lines << endl;

    outlog.close();

    fclose(yyin);

    return 0;
}


