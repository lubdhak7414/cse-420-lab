%{

#include "symbol_table.h"
#include <sstream>

#define YYSTYPE symbol_info*

extern FILE *yyin;
int yyparse(void);
int yylex(void);
extern YYSTYPE yylval;

symbol_table *table;

int lines = 1;
int error_count = 0;

ofstream outlog;
ofstream outerr;

vector<string> var_list;
vector<string> param_names;
vector<string> param_types;
int no__of_params = 0;
string current_func_name = "";

void print_error(string msg)
{
    outerr << msg << endl << endl;
    outlog << msg << endl << endl;
    error_count++;
}

void yyerror(char *s)
{
    outlog << "At line " << lines << " " << s << endl << endl;
}

%}

%token IF ELSE FOR WHILE DO BREAK INT CHAR FLOAT DOUBLE VOID RETURN SWITCH CASE DEFAULT CONTINUE PRINTLN ADDOP MULOP INCOP DECOP RELOP ASSIGNOP LOGICOP NOT LPAREN RPAREN LCURL RCURL LTHIRD RTHIRD COMMA SEMICOLON CONST_INT CONST_FLOAT ID

%nonassoc LOWER_THAN_ELSE
%nonassoc ELSE

%%

start : program
	{
		outlog<<"At line no: "<<lines<<" start : program "<<endl<<endl;
		outlog<<"Symbol Table"<<endl<<endl;
		table->print_all_scopes(outlog);
	}
	;

program : program unit
	{
		outlog<<"At line no: "<<lines<<" program : program unit "<<endl<<endl;
		outlog<<$1->get_name()+"\n"+$2->get_name()<<endl<<endl;
		$$ = new symbol_info($1->get_name()+"\n"+$2->get_name(),"program");
	}
	| unit
	{
		outlog<<"At line no: "<<lines<<" program : unit "<<endl<<endl;
		outlog<<$1->get_name()<<endl<<endl;
		$$ = new symbol_info($1->get_name(),"program");
	}
	;

unit : var_declaration
	 {
		outlog<<"At line no: "<<lines<<" unit : var_declaration "<<endl<<endl;
		outlog<<$1->get_name()<<endl<<endl;
		$$ = new symbol_info($1->get_name(),"unit");
	 }
     | func_definition
     {
		outlog<<"At line no: "<<lines<<" unit : func_definition "<<endl<<endl;
		outlog<<$1->get_name()<<endl<<endl;
		$$ = new symbol_info($1->get_name(),"unit");
	 }
     ;

func_definition : type_specifier ID LPAREN
		{
			current_func_name = $2->get_name();
			param_names.clear();
			param_types.clear();
			no__of_params = 0;
		}
		parameter_list RPAREN
		{
			symbol_info *func = new symbol_info($2->get_name(),"func_def");
			func->set_return_type($1->get_name());
			func->set_parameter_names(param_names);
			func->set_parameter_types(param_types);
			func->set_no_of_parameters(no__of_params);
			if(!table->insert(func))
			{
				print_error("At line no: "+to_string(lines)+" Multiple declaration of function "+$2->get_name());
			}
		}
		compound_statement
		{
			/* $1=type $2=ID $3=LPAREN $4=midact $5=param_list $6=RPAREN $7=midact $8=compound_stmt */
			outlog<<"At line no: "<<lines<<" func_definition : type_specifier ID LPAREN parameter_list RPAREN compound_statement "<<endl<<endl;
			outlog<<$1->get_name()<<" "<<$2->get_name()<<"("+$5->get_name()+")\n"<<$8->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+" "+$2->get_name()+"("+$5->get_name()+")\n"+$8->get_name(),"func_def");
		}
		| type_specifier ID LPAREN RPAREN
		{
			symbol_info *func = new symbol_info($2->get_name(),"func_def");
			func->set_return_type($1->get_name());
			if(!table->insert(func))
			{
				print_error("At line no: "+to_string(lines)+" Multiple declaration of function "+$2->get_name());
			}
			current_func_name = $2->get_name();
			param_names.clear();
			param_types.clear();
			no__of_params = 0;
		}
		compound_statement
		{
			/* $1=type $2=ID $3=LPAREN $4=RPAREN $5=midact $6=compound_stmt */
			outlog<<"At line no: "<<lines<<" func_definition : type_specifier ID LPAREN RPAREN compound_statement "<<endl<<endl;
			outlog<<$1->get_name()<<" "<<$2->get_name()<<"()\n"<<$6->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+" "+$2->get_name()+"()\n"+$6->get_name(),"func_def");
		}
 		;

parameter_list : parameter_list COMMA type_specifier ID
		{
			outlog<<"At line no: "<<lines<<" parameter_list : parameter_list COMMA type_specifier ID "<<endl<<endl;
			outlog<<$1->get_name()<<","<<$3->get_name()<<" "<<$4->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+","+$3->get_name()+" "+$4->get_name(),"param_list");

			bool dup = false;
			for(int i=0;i<(int)param_names.size();i++)
			{
				if(param_names[i]==$4->get_name()){ dup=true; break; }
			}
			if(dup)
			{
				print_error("At line no: "+to_string(lines)+" Multiple declaration of variable "+$4->get_name()+" in parameter of "+current_func_name);
			}
			// still part of the signature, so callers are checked against all of them
			param_names.push_back($4->get_name());
			param_types.push_back($3->get_name());
			no__of_params++;
		}
		| parameter_list COMMA type_specifier
		{
			outlog<<"At line no: "<<lines<<" parameter_list : parameter_list COMMA type_specifier "<<endl<<endl;
			outlog<<$1->get_name()<<","<<$3->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+","+$3->get_name(),"param_list");
		}
 		| type_specifier ID
 		{
			outlog<<"At line no: "<<lines<<" parameter_list : type_specifier ID "<<endl<<endl;
			outlog<<$1->get_name()<<" "<<$2->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+" "+$2->get_name(),"param_list");
			param_names.push_back($2->get_name());
			param_types.push_back($1->get_name());
			no__of_params++;
		}
		| type_specifier
		{
			outlog<<"At line no: "<<lines<<" parameter_list : type_specifier "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"param_list");
		}
 		;

compound_statement : LCURL
			{
				table->enter_scope(outlog);
				for(int i=0;i<(int)param_names.size();i++)
				{
					symbol_info *param = new symbol_info(param_names[i],"var");
					param->set_data_type(param_types[i]);
					table->insert(param);
				}
				param_names.clear();
				param_types.clear();
				no__of_params = 0;
			}
			statements RCURL
			{
				/* $1=LCURL $2=midact $3=statements $4=RCURL */
 		    	outlog<<"At line no: "<<lines<<" compound_statement : LCURL statements RCURL "<<endl<<endl;
				outlog<<"{\n"+$3->get_name()+"\n}"<<endl<<endl;
				$$ = new symbol_info("{\n"+$3->get_name()+"\n}","comp_stmnt");
				table->print_all_scopes(outlog);
				table->exit_scope(outlog);
 		    }
 		    | LCURL RCURL
 		    {
 		    	outlog<<"At line no: "<<lines<<" compound_statement : LCURL RCURL "<<endl<<endl;
				outlog<<"{\n}"<<endl<<endl;
				$$ = new symbol_info("{\n}","comp_stmnt");
 		    }
 		    ;

var_declaration : type_specifier declaration_list SEMICOLON
		 {
			outlog<<"At line no: "<<lines<<" var_declaration : type_specifier declaration_list SEMICOLON "<<endl<<endl;
			outlog<<$1->get_name()<<" "<<$2->get_name()<<";"<<endl<<endl;
			$$ = new symbol_info($1->get_name()+" "+$2->get_name()+";","var_dec");

			if($1->get_name()=="void")
			{
				print_error("At line no: "+to_string(lines)+" variable type can not be void ");
			}
			else
			{
				for(int i=0;i<(int)var_list.size();i++)
				{
					symbol_info *var = table->lookup(var_list[i]);
					if(var != NULL)
					{
						var->set_data_type($1->get_name());
					}
				}
			}
			var_list.clear();
		 }
 		 ;

type_specifier : INT
		{
			outlog<<"At line no: "<<lines<<" type_specifier : INT "<<endl<<endl;
			outlog<<"int"<<endl<<endl;
			$$ = new symbol_info("int","type");
	    }
 		| FLOAT
 		{
			outlog<<"At line no: "<<lines<<" type_specifier : FLOAT "<<endl<<endl;
			outlog<<"float"<<endl<<endl;
			$$ = new symbol_info("float","type");
	    }
 		| VOID
 		{
			outlog<<"At line no: "<<lines<<" type_specifier : VOID "<<endl<<endl;
			outlog<<"void"<<endl<<endl;
			$$ = new symbol_info("void","type");
	    }
 		;

declaration_list : declaration_list COMMA ID
		  {
 		  	outlog<<"At line no: "<<lines<<" declaration_list : declaration_list COMMA ID "<<endl<<endl;
 		  	outlog<<$1->get_name()+","<<$3->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+","+$3->get_name(),"dec_list");

			symbol_info *var = new symbol_info($3->get_name(),"var");
			if(!table->insert(var))
			{
				print_error("At line no: "+to_string(lines)+" Multiple declaration of variable "+$3->get_name());
			}
			else
			{
				var_list.push_back($3->get_name());
			}
 		  }
 		  | declaration_list COMMA ID LTHIRD CONST_INT RTHIRD
 		  {
 		  	outlog<<"At line no: "<<lines<<" declaration_list : declaration_list COMMA ID LTHIRD CONST_INT RTHIRD "<<endl<<endl;
 		  	outlog<<$1->get_name()+","<<$3->get_name()<<"["<<$5->get_name()<<"]"<<endl<<endl;
			$$ = new symbol_info($1->get_name()+","+$3->get_name()+"["+$5->get_name()+"]","dec_list");

			symbol_info *arr = new symbol_info($3->get_name(),"array");
			arr->set_array_size(stoi($5->get_name()));
			if(!table->insert(arr))
			{
				print_error("At line no: "+to_string(lines)+" Multiple declaration of variable "+$3->get_name());
			}
			else
			{
				var_list.push_back($3->get_name());
			}
 		  }
 		  | ID
 		  {
 		  	outlog<<"At line no: "<<lines<<" declaration_list : ID "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"dec_list");

			symbol_info *var = new symbol_info($1->get_name(),"var");
			if(!table->insert(var))
			{
				print_error("At line no: "+to_string(lines)+" Multiple declaration of variable "+$1->get_name());
			}
			else
			{
				var_list.push_back($1->get_name());
			}
 		  }
 		  | ID LTHIRD CONST_INT RTHIRD
 		  {
 		  	outlog<<"At line no: "<<lines<<" declaration_list : ID LTHIRD CONST_INT RTHIRD "<<endl<<endl;
			outlog<<$1->get_name()<<"["<<$3->get_name()<<"]"<<endl<<endl;
			$$ = new symbol_info($1->get_name()+"["+$3->get_name()+"]","dec_list");

			symbol_info *arr = new symbol_info($1->get_name(),"array");
			arr->set_array_size(stoi($3->get_name()));
			if(!table->insert(arr))
			{
				print_error("At line no: "+to_string(lines)+" Multiple declaration of variable "+$1->get_name());
			}
			else
			{
				var_list.push_back($1->get_name());
			}
 		  }
 		  ;


statements : statement
	   {
	    	outlog<<"At line no: "<<lines<<" statements : statement "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"stmnts");
	   }
	   | statements statement
	   {
	    	outlog<<"At line no: "<<lines<<" statements : statements statement "<<endl<<endl;
			outlog<<$1->get_name()<<"\n"<<$2->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+"\n"+$2->get_name(),"stmnts");
	   }
	   ;

statement : var_declaration
	  {
	    	outlog<<"At line no: "<<lines<<" statement : var_declaration "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"stmnt");
	  }
	  | func_definition
	  {
	  		outlog<<"At line no: "<<lines<<" statement : func_definition "<<endl<<endl;
            outlog<<$1->get_name()<<endl<<endl;
            $$ = new symbol_info($1->get_name(),"stmnt");
	  }
	  | expression_statement
	  {
	    	outlog<<"At line no: "<<lines<<" statement : expression_statement "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"stmnt");
	  }
	  | compound_statement
	  {
	    	outlog<<"At line no: "<<lines<<" statement : compound_statement "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"stmnt");
	  }
	  | FOR LPAREN expression_statement expression_statement expression RPAREN statement
	  {
	    	outlog<<"At line no: "<<lines<<" statement : FOR LPAREN expression_statement expression_statement expression RPAREN statement "<<endl<<endl;
			outlog<<"for("<<$3->get_name()<<$4->get_name()<<$5->get_name()<<")\n"<<$7->get_name()<<endl<<endl;
			$$ = new symbol_info("for("+$3->get_name()+$4->get_name()+$5->get_name()+")\n"+$7->get_name(),"stmnt");
	  }
	  | IF LPAREN expression RPAREN statement %prec LOWER_THAN_ELSE
	  {
	    	outlog<<"At line no: "<<lines<<" statement : IF LPAREN expression RPAREN statement "<<endl<<endl;
			outlog<<"if("<<$3->get_name()<<")\n"<<$5->get_name()<<endl<<endl;
			$$ = new symbol_info("if("+$3->get_name()+")\n"+$5->get_name(),"stmnt");
	  }
	  | IF LPAREN expression RPAREN statement ELSE statement
	  {
	    	outlog<<"At line no: "<<lines<<" statement : IF LPAREN expression RPAREN statement ELSE statement "<<endl<<endl;
			outlog<<"if("<<$3->get_name()<<")\n"<<$5->get_name()<<"\nelse\n"<<$7->get_name()<<endl<<endl;
			$$ = new symbol_info("if("+$3->get_name()+")\n"+$5->get_name()+"\nelse\n"+$7->get_name(),"stmnt");
	  }
	  | WHILE LPAREN expression RPAREN statement
	  {
	    	outlog<<"At line no: "<<lines<<" statement : WHILE LPAREN expression RPAREN statement "<<endl<<endl;
			outlog<<"while("<<$3->get_name()<<")\n"<<$5->get_name()<<endl<<endl;
			$$ = new symbol_info("while("+$3->get_name()+")\n"+$5->get_name(),"stmnt");
	  }
	  | PRINTLN LPAREN ID RPAREN SEMICOLON
	  {
	    	outlog<<"At line no: "<<lines<<" statement : PRINTLN LPAREN ID RPAREN SEMICOLON "<<endl<<endl;
			outlog<<"printf("<<$3->get_name()<<");"<<endl<<endl;

			symbol_info *found = table->lookup($3->get_name());
			if(found == NULL)
			{
				print_error("At line no: "+to_string(lines)+" Undeclared variable "+$3->get_name());
			}
			$$ = new symbol_info("printf("+$3->get_name()+");","stmnt");
	  }
	  | RETURN expression SEMICOLON
	  {
	    	outlog<<"At line no: "<<lines<<" statement : RETURN expression SEMICOLON "<<endl<<endl;
			outlog<<"return "<<$2->get_name()<<";"<<endl<<endl;
			$$ = new symbol_info("return "+$2->get_name()+";","stmnt");
	  }
	  ;

expression_statement : SEMICOLON
			{
				outlog<<"At line no: "<<lines<<" expression_statement : SEMICOLON "<<endl<<endl;
				outlog<<";"<<endl<<endl;
				$$ = new symbol_info(";","expr_stmt");
	        }
			| expression SEMICOLON
			{
				outlog<<"At line no: "<<lines<<" expression_statement : expression SEMICOLON "<<endl<<endl;
				outlog<<$1->get_name()<<";"<<endl<<endl;
				$$ = new symbol_info($1->get_name()+";","expr_stmt");
	        }
			;

variable : ID
      {
		outlog<<"At line no: "<<lines<<" variable : ID "<<endl<<endl;
		outlog<<$1->get_name()<<endl<<endl;

		symbol_info *found = table->lookup($1->get_name());
		if(found == NULL)
		{
			print_error("At line no: "+to_string(lines)+" Undeclared variable "+$1->get_name());
			$$ = new symbol_info($1->get_name(),"varbl");
			$$->set_data_type("error");
		}
		else if(found->get_type()=="array")
		{
			print_error("At line no: "+to_string(lines)+" variable is of array type : "+$1->get_name());
			$$ = new symbol_info($1->get_name(),"varbl");
			$$->set_data_type("error");
		}
		else
		{
			$$ = new symbol_info($1->get_name(),"varbl");
			$$->set_data_type(found->get_data_type());
		}
	 }
	 | ID LTHIRD expression RTHIRD
	 {
	 	outlog<<"At line no: "<<lines<<" variable : ID LTHIRD expression RTHIRD "<<endl<<endl;
		outlog<<$1->get_name()<<"["<<$3->get_name()<<"]"<<endl<<endl;

		symbol_info *found = table->lookup($1->get_name());
		if(found == NULL)
		{
			print_error("At line no: "+to_string(lines)+" Undeclared variable "+$1->get_name());
			$$ = new symbol_info($1->get_name()+"["+$3->get_name()+"]","varbl");
			$$->set_data_type("error");
		}
		else if(found->get_type()!="array")
		{
			print_error("At line no: "+to_string(lines)+" variable is not of array type : "+$1->get_name());
			$$ = new symbol_info($1->get_name()+"["+$3->get_name()+"]","varbl");
			$$->set_data_type("error");
		}
		else
		{
			if($3->get_data_type()!="int" && $3->get_data_type()!="error")
			{
				print_error("At line no: "+to_string(lines)+" array index is not of integer type : "+$1->get_name());
			}
			$$ = new symbol_info($1->get_name()+"["+$3->get_name()+"]","varbl");
			$$->set_data_type(found->get_data_type());
		}
	 }
	 ;

expression : logic_expression
	   {
	    	outlog<<"At line no: "<<lines<<" expression : logic_expression "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"expr");
			$$->set_data_type($1->get_data_type());
	   }
	   | variable ASSIGNOP logic_expression
	   {
	    	outlog<<"At line no: "<<lines<<" expression : variable ASSIGNOP logic_expression "<<endl<<endl;
			outlog<<$1->get_name()<<"="<<$3->get_name()<<endl<<endl;

			string ltype = $1->get_data_type();
			string rtype = $3->get_data_type();
			if(rtype=="void")
			{
				print_error("At line no: "+to_string(lines)+" operation on void type ");
			}
			else if(ltype!="error" && rtype!="error")
			{
				if(ltype=="int" && rtype=="float")
				{
					print_error("At line no: "+to_string(lines)+" Warning: Assignment of float value into variable of integer type ");
				}
			}
			$$ = new symbol_info($1->get_name()+"="+$3->get_name(),"expr");
			string res = (ltype=="error"||rtype=="error"||rtype=="void") ? "error" : ltype;
			$$->set_data_type(res);
	   }
	   ;

logic_expression : rel_expression
	     {
	    	outlog<<"At line no: "<<lines<<" logic_expression : rel_expression "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"lgc_expr");
			$$->set_data_type($1->get_data_type());
	     }
		 | rel_expression LOGICOP rel_expression
		 {
	    	outlog<<"At line no: "<<lines<<" logic_expression : rel_expression LOGICOP rel_expression "<<endl<<endl;
			outlog<<$1->get_name()<<$2->get_name()<<$3->get_name()<<endl<<endl;

			string t1=$1->get_data_type(), t3=$3->get_data_type();
			string res="int";
			if(t1=="void"||t3=="void")
			{
				print_error("At line no: "+to_string(lines)+" operation on void type ");
				res="error";
			}
			else if(t1=="error"||t3=="error") res="error";

			$$ = new symbol_info($1->get_name()+$2->get_name()+$3->get_name(),"lgc_expr");
			$$->set_data_type(res);
	     }
		 ;

rel_expression : simple_expression
		{
	    	outlog<<"At line no: "<<lines<<" rel_expression : simple_expression "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"rel_expr");
			$$->set_data_type($1->get_data_type());
	    }
		| simple_expression RELOP simple_expression
		{
	    	outlog<<"At line no: "<<lines<<" rel_expression : simple_expression RELOP simple_expression "<<endl<<endl;
			outlog<<$1->get_name()<<$2->get_name()<<$3->get_name()<<endl<<endl;

			string t1=$1->get_data_type(), t3=$3->get_data_type();
			string res="int";
			if(t1=="void"||t3=="void")
			{
				print_error("At line no: "+to_string(lines)+" operation on void type ");
				res="error";
			}
			else if(t1=="error"||t3=="error") res="error";

			$$ = new symbol_info($1->get_name()+$2->get_name()+$3->get_name(),"rel_expr");
			$$->set_data_type(res);
	    }
		;

simple_expression : term
          {
	    	outlog<<"At line no: "<<lines<<" simple_expression : term "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"simp_expr");
			$$->set_data_type($1->get_data_type());
	      }
		  | simple_expression ADDOP term
		  {
	    	outlog<<"At line no: "<<lines<<" simple_expression : simple_expression ADDOP term "<<endl<<endl;
			outlog<<$1->get_name()<<$2->get_name()<<$3->get_name()<<endl<<endl;

			string st=$1->get_data_type(), tt=$3->get_data_type();
			string res;
			if(st=="error"||tt=="error") res="error";
			else if(st=="void"||tt=="void")
			{
				print_error("At line no: "+to_string(lines)+" operation on void type ");
				res="error";
			}
			else res=(st=="float"||tt=="float")?"float":"int";

			$$ = new symbol_info($1->get_name()+$2->get_name()+$3->get_name(),"simp_expr");
			$$->set_data_type(res);
	      }
		  ;

term : unary_expression
     {
	    	outlog<<"At line no: "<<lines<<" term : unary_expression "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"term");
			$$->set_data_type($1->get_data_type());
	 }
     | term MULOP unary_expression
     {
	    	outlog<<"At line no: "<<lines<<" term : term MULOP unary_expression "<<endl<<endl;
			outlog<<$1->get_name()<<$2->get_name()<<$3->get_name()<<endl<<endl;

			string tt=$1->get_data_type(), ut=$3->get_data_type();
			string op=$2->get_name();
			string res="int";

			if(tt=="error"||ut=="error")
			{
				res="error";
			}
			else if(tt=="void"||ut=="void")
			{
				print_error("At line no: "+to_string(lines)+" operation on void type ");
				res="error";
			}
			else if(op=="%")
			{
				if($3->get_name()=="0")
				{
					print_error("At line no: "+to_string(lines)+" Modulus by 0 ");
				}
				else if(tt!="int"||ut!="int")
				{
					print_error("At line no: "+to_string(lines)+" Modulus operator on non integer type ");
				}
				res="int";
			}
			else if(op=="/")
			{
				if($3->get_name()=="0")
				{
					print_error("At line no: "+to_string(lines)+" Division by zero ");
				}
				res=(tt=="float"||ut=="float")?"float":"int";
			}
			else
			{
				res=(tt=="float"||ut=="float")?"float":"int";
			}

			$$ = new symbol_info($1->get_name()+$2->get_name()+$3->get_name(),"term");
			$$->set_data_type(res);
	 }
     ;

unary_expression : ADDOP unary_expression
		 {
	    	outlog<<"At line no: "<<lines<<" unary_expression : ADDOP unary_expression "<<endl<<endl;
			outlog<<$1->get_name()<<$2->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name()+$2->get_name(),"un_expr");
			$$->set_data_type($2->get_data_type());
	     }
		 | NOT unary_expression
		 {
	    	outlog<<"At line no: "<<lines<<" unary_expression : NOT unary_expression "<<endl<<endl;
			outlog<<"!"<<$2->get_name()<<endl<<endl;
			$$ = new symbol_info("!"+$2->get_name(),"un_expr");
			$$->set_data_type("int");
	     }
		 | factor
		 {
	    	outlog<<"At line no: "<<lines<<" unary_expression : factor "<<endl<<endl;
			outlog<<$1->get_name()<<endl<<endl;
			$$ = new symbol_info($1->get_name(),"un_expr");
			$$->set_data_type($1->get_data_type());
	     }
		 ;

factor : variable
    {
		outlog<<"At line no: "<<lines<<" factor : variable "<<endl<<endl;
		outlog<<$1->get_name()<<endl<<endl;
		$$ = new symbol_info($1->get_name(),"fctr");
		$$->set_data_type($1->get_data_type());
	}
	| ID LPAREN argument_list RPAREN
	{
		outlog<<"At line no: "<<lines<<" factor : ID LPAREN argument_list RPAREN "<<endl<<endl;
		outlog<<$1->get_name()<<"("<<$3->get_name()<<")"<<endl<<endl;

		symbol_info *func = table->lookup($1->get_name());
		string fdt="error";
		if(func==NULL)
		{
			print_error("At line no: "+to_string(lines)+" Undeclared function: "+$1->get_name());
		}
		else if(func->get_type()!="func_def")
		{
			print_error("At line no: "+to_string(lines)+" "+$1->get_name()+" is not a function");
		}
		else
		{
			fdt = func->get_return_type();
			// parse argument types
			vector<string> call_types;
			string atypes = $3->get_data_type();
			if(!atypes.empty())
			{
				stringstream ss(atypes);
				string tok;
				while(getline(ss,tok,',')) call_types.push_back(tok);
			}
			int expected = func->get_no_of_parameters();
			int got = (int)call_types.size();
			if(expected!=got)
			{
				print_error("At line no: "+to_string(lines)+" Inconsistencies in number of arguments in function call: "+$1->get_name());
			}
			else
			{
				vector<string> ptypes = func->get_parameter_types();
				for(int i=0;i<expected;i++)
				{
					if(call_types[i]!="error")
					{
						bool mismatch=false;
						if(ptypes[i]=="int" && call_types[i]=="float") mismatch=true;
						if(call_types[i]=="void") mismatch=true;
						if(mismatch)
						{
							print_error("At line no: "+to_string(lines)+" argument "+to_string(i+1)+" type mismatch in function call: "+$1->get_name());
						}
					}
				}
			}
		}
		$$ = new symbol_info($1->get_name()+"("+$3->get_name()+")","fctr");
		$$->set_data_type(fdt);
	}
	| LPAREN expression RPAREN
	{
	   	outlog<<"At line no: "<<lines<<" factor : LPAREN expression RPAREN "<<endl<<endl;
		outlog<<"("<<$2->get_name()<<")"<<endl<<endl;
		$$ = new symbol_info("("+$2->get_name()+")","fctr");
		$$->set_data_type($2->get_data_type());
	}
	| CONST_INT
	{
		outlog<<"At line no: "<<lines<<" factor : CONST_INT "<<endl<<endl;
		outlog<<$1->get_name()<<endl<<endl;
		$$ = new symbol_info($1->get_name(),"fctr");
		$$->set_data_type("int");
	}
	| CONST_FLOAT
	{
		outlog<<"At line no: "<<lines<<" factor : CONST_FLOAT "<<endl<<endl;
		outlog<<$1->get_name()<<endl<<endl;
		$$ = new symbol_info($1->get_name(),"fctr");
		$$->set_data_type("float");
	}
	| variable INCOP
	{
		outlog<<"At line no: "<<lines<<" factor : variable INCOP "<<endl<<endl;
		outlog<<$1->get_name()<<"++"<<endl<<endl;
		$$ = new symbol_info($1->get_name()+"++","fctr");
		$$->set_data_type($1->get_data_type());
	}
	| variable DECOP
	{
		outlog<<"At line no: "<<lines<<" factor : variable DECOP "<<endl<<endl;
		outlog<<$1->get_name()<<"--"<<endl<<endl;
		$$ = new symbol_info($1->get_name()+"--","fctr");
		$$->set_data_type($1->get_data_type());
	}
	;

argument_list : arguments
			  {
					outlog<<"At line no: "<<lines<<" argument_list : arguments "<<endl<<endl;
					outlog<<$1->get_name()<<endl<<endl;
					$$ = new symbol_info($1->get_name(),"arg_list");
					$$->set_data_type($1->get_data_type());
			  }
			  |
			  {
					outlog<<"At line no: "<<lines<<" argument_list :  "<<endl<<endl;
					outlog<<""<<endl<<endl;
					$$ = new symbol_info("","arg_list");
					$$->set_data_type("");
			  }
			  ;

arguments : arguments COMMA logic_expression
		  {
				outlog<<"At line no: "<<lines<<" arguments : arguments COMMA logic_expression "<<endl<<endl;
				outlog<<$1->get_name()<<","<<$3->get_name()<<endl<<endl;
				$$ = new symbol_info($1->get_name()+","+$3->get_name(),"arg");
				$$->set_data_type($1->get_data_type()+","+$3->get_data_type());
		  }
	      | logic_expression
	      {
				outlog<<"At line no: "<<lines<<" arguments : logic_expression "<<endl<<endl;
				outlog<<$1->get_name()<<endl<<endl;
				$$ = new symbol_info($1->get_name(),"arg");
				$$->set_data_type($1->get_data_type());
		  }
	      ;


%%

int main(int argc, char *argv[])
{
	if(argc != 2)
	{
		cout<<"Please input file name"<<endl;
		return 0;
	}
	yyin = fopen(argv[1], "r");
	if(yyin == NULL)
	{
		cout<<"Couldn't open file"<<endl;
		return 0;
	}

	outlog.open("22299129_log.txt", ios::trunc);
	outerr.open("22299129_error.txt", ios::trunc);

	table = new symbol_table(10);
	table->enter_scope(outlog);

	yyparse();

	outlog<<endl<<"Total lines: "<<lines<<endl;
	outlog<<"Total errors: "<<error_count<<endl;

	outerr<<"Total errors: "<<error_count<<endl;

	outlog.close();
	outerr.close();

	fclose(yyin);
	return 0;
}



