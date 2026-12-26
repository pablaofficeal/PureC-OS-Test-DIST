#include <stdexcept>
#include <string>

struct Base {
    virtual ~Base() = default;
    virtual std::string name() const = 0;
};
struct Derived : Base {
    std::string name() const override { return "derived"; }
};

Base *make_base() { return new Derived; }

void throw_from_library(int value)
{
    struct Guard {
        int &count;
        ~Guard() { ++count; }
    };
    extern int guards_run;
    Guard guard{guards_run};
    throw std::runtime_error("from library " + std::to_string(value));
}

int guards_run = 0;
thread_local int library_tls = 7;
int next_tls() { return ++library_tls; }
