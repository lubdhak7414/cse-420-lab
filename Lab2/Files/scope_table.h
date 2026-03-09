#include "symbol_info.h"

class scope_table
{
private:
    int bucket_count;
    int unique_id;
    scope_table *parent_scope = NULL;
    vector<list<symbol_info *>> table;

    int hash_function(string name)
    {
        int sum = 0;
        for (char c : name) sum += (int)c;
        return sum % bucket_count;
    }

public:
    scope_table();
    scope_table(int bucket_count, int unique_id, scope_table *parent_scope);
    scope_table *get_parent_scope();
    int get_unique_id();
    symbol_info *lookup_in_scope(symbol_info* symbol);
    bool insert_in_scope(symbol_info* symbol);
    bool delete_from_scope(symbol_info* symbol);
    void print_scope_table(ofstream& outlog);
    ~scope_table();

    // you can add more methods if you need
};

// complete the methods of scope_table class

scope_table::scope_table() {}

scope_table::scope_table(int bucket_count, int unique_id, scope_table *parent_scope) {
    this->bucket_count = bucket_count;
    this->unique_id = unique_id;
    this->parent_scope = parent_scope;
    table.resize(bucket_count);
}

scope_table *scope_table::get_parent_scope() {
    return parent_scope;
}

int scope_table::get_unique_id() {
    return unique_id;
}

symbol_info *scope_table::lookup_in_scope(symbol_info* symbol) {
    int index = hash_function(symbol->getname());
    for (auto si : table[index]) {
        if (si->getname() == symbol->getname()) return si;
    }
    return NULL;
}

bool scope_table::insert_in_scope(symbol_info* symbol) {
    int index = hash_function(symbol->getname());
    for (auto si : table[index]) {
        if (si->getname() == symbol->getname()) return false;
    }
    table[index].push_back(symbol);
    return true;
}

bool scope_table::delete_from_scope(symbol_info* symbol) {
    int index = hash_function(symbol->getname());
    for (auto it = table[index].begin(); it != table[index].end(); ++it) {
        if ((*it)->getname() == symbol->getname()) {
            table[index].erase(it);
            return true;
        }
    }
    return false;
}

void scope_table::print_scope_table(ofstream& outlog) {
    outlog << "ScopeTable # " << unique_id << endl;
    for (int i = 0; i < bucket_count; i++) {
        if (!table[i].empty()) {
            outlog << i << " --> ";
            for (auto si : table[i]) {
                outlog << "<" << si->getname() << " : " << si->get_type() << "> ";
            }
            outlog << endl;
        }
    }
    outlog << endl;
}

scope_table::~scope_table() {
    for (auto &lst : table) {
        for (auto si : lst) {
            delete si;
        }
    }
}