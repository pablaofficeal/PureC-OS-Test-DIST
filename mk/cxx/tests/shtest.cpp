#include <atomic>
#include <condition_variable>
#include <cstdio>
#include <filesystem>
#include <format>
#include <fstream>
#include <functional>
#include <future>
#include <iostream>
#include <map>
#include <memory>
#include <mutex>
#include <ranges>
#include <sstream>
#include <stdexcept>
#include <string>
#include <thread>
#include <typeinfo>
#include <vector>

struct Base {
    virtual ~Base() = default;
    virtual std::string name() const = 0;
};
Base *make_base();
void throw_from_library(int value);
int next_tls();
extern int guards_run;

static int failed;
static void check(const char *name, bool ok)
{
    std::printf("%s %s\n", ok ? "PASS" : "FAIL", name);
    failed += !ok;
}

static struct Early {
    std::string text = "constructed";
} early;

int main()
{
    check("static_init", early.text == "constructed");
    std::string caught;
    try {
        throw_from_library(42);
    } catch (const std::exception &error) {
        caught = error.what();
    }
    check("throw_across_so", caught == "from library 42" && guards_run == 1);
    std::unique_ptr<Base> base(make_base());
    check("vtable_across_so", base->name() == "derived");
    bool bad_cast = false;
    try {
        struct Other : Base {
            std::string name() const override { return ""; }
        };
        (void)dynamic_cast<Other &>(*base);
    } catch (const std::bad_cast &) {
        bad_cast = true;
    }
    check("bad_cast", bad_cast);
    int other = 0;
    std::thread([&] { next_tls(); other = next_tls(); }).join();
    check("tls_across_so", other == 9 && next_tls() == 8);
    std::atomic<int> sum = 0;
    std::vector<std::jthread> threads;
    for (int i = 0; i < 8; i++)
        threads.emplace_back([&sum, i] {
            try {
                throw_from_library(i);
            } catch (const std::runtime_error &) {
                sum += i;
            }
        });
    threads.clear();
    check("throw_in_threads", sum == 28);
    auto future = std::async(std::launch::async, []() -> int { throw std::out_of_range("async"); });
    bool ranged = false;
    try {
        future.get();
    } catch (const std::out_of_range &) {
        ranged = true;
    }
    check("future_exception", ranged);
    std::ostringstream stream;
    stream << 3.25 << ' ' << std::hex << 255;
    check("iostream", stream.str() == "3.25 ff");
    check("format", std::format("{:>5}|{:.3f}", 42, 1.5) == "   42|1.500");
    auto path = std::filesystem::temp_directory_path() / "purec-shtest";
    std::ofstream(path) << "hello";
    std::string back;
    std::ifstream(path) >> back;
    check("filesystem", back == "hello" && std::filesystem::file_size(path) == 5 && std::filesystem::remove(path));
    int even = 0;
    for (int value : std::views::iota(0, 10) | std::views::filter([](int v) { return v % 2 == 0; }))
        even += value;
    check("ranges", even == 20);
    std::printf("%s\n", failed ? "FAILED" : "all passed");
    return failed != 0;
}
