#include "scope_table.h"
#include <vector>

class symbol_table
{
private:
    scope_table *current_scope;
    int bucket_count;
    int current_scope_id;

public:
    symbol_table(int bucket_count);
    ~symbol_table();
    void enter_scope();
    void exit_scope();
    bool insert(symbol_info* symbol);
    symbol_info* lookup(symbol_info* symbol);
    void print_current_scope(ofstream& outlog);
    void print_all_scopes(ofstream& outlog);

    // you can add more methods if you need 
};

// complete the methods of symbol_table class

symbol_table::symbol_table(int bucket_count) {
    this->bucket_count = bucket_count;
    current_scope = NULL;
    current_scope_id = 0;
}

symbol_table::~symbol_table() {
    while (current_scope) {
        scope_table *temp = current_scope;
        current_scope = current_scope->get_parent_scope();
        delete temp;
    }
}

void symbol_table::enter_scope() {
    current_scope_id++;
    scope_table *new_scope = new scope_table(bucket_count, current_scope_id, current_scope);
    current_scope = new_scope;
}

void symbol_table::exit_scope() {
    if (current_scope) {
        scope_table *temp = current_scope;
        current_scope = current_scope->get_parent_scope();
        delete temp;
    }
}

bool symbol_table::insert(symbol_info* symbol) {
    if (current_scope) {
        return current_scope->insert_in_scope(symbol);
    }
    return false;
}

symbol_info* symbol_table::lookup(symbol_info* symbol) {
    scope_table *temp = current_scope;
    while (temp) {
        symbol_info *res = temp->lookup_in_scope(symbol);
        if (res) return res;
        temp = temp->get_parent_scope();
    }
    return NULL;
}

void symbol_table::print_current_scope(ofstream& outlog) {
    if (current_scope) {
        current_scope->print_scope_table(outlog);
    }
}

void symbol_table::print_all_scopes(ofstream& outlog) {
    outlog << "################################" << endl << endl;
    vector<scope_table*> scopes;
    scope_table *temp = current_scope;
    while (temp) {
        scopes.push_back(temp);
        temp = temp->get_parent_scope();
    }
    // Print from global to current
    for (int i = scopes.size() - 1; i >= 0; i--) {
        scopes[i]->print_scope_table(outlog);
    }
    outlog << "################################" << endl << endl;
}