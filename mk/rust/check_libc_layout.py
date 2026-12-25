#!/usr/bin/env python3
"""Сверяет структуры крейта libc (unix/purec) с заголовками нашей libc.

check_libc_layout.py <libc/include/hosted> <крейт libc> <rust-sysroot>
sizeof и offsetof считает clang, а rustc проверяет их const-ассертами. Не сошлось = не собралось.
"""
import pathlib
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from gen_libc_consts import build  # noqa: E402

TYPEDEFS = {"siginfo_t", "stack_t", "mcontext_t", "ucontext_t", "fd_set", "cpu_set_t", "sem_t", "Dl_info",
            "Elf64_Phdr", "posix_spawn_file_actions_t", "posix_spawnattr_t"}
# Общие структуры из unix/mod.rs, раскладка которых должна подойти и нам.
SHARED = ["timespec", "timeval", "rlimit", "rusage", "iovec", "pollfd", "winsize", "linger", "itimerval",
          "tms", "hostent", "servent", "group"]
SKIP = {"ip_mreq"}  # в нашей libc её нет
RENAME = {("stat", f"st_{x}time"): f"st_{x}tim.tv_sec" for x in "amc"}
RENAME |= {("stat", f"st_{x}time_nsec"): f"st_{x}tim.tv_nsec" for x in "amc"}
RENAME |= {("epoll_event", "u64"): "data", ("ucontext_t", "uc_stack"): "uc_stack_ss_sp"}


def structs(text):
    for name, body in re.findall(r"pub struct (\w+) \{(.*?)\n    \}", text, re.S):
        yield name, re.findall(r"^\s*pub (\w+):", body, re.M)


def main():
    headers, crate, sysroot = map(pathlib.Path, sys.argv[1:4])
    ours = dict(structs((crate / "src/unix/purec/mod.rs").read_text()))
    common = dict(structs((crate / "src/unix/mod.rs").read_text()))
    ours |= {name: common[name] for name in SHARED}
    lines = []
    for name, fields in ours.items():
        if name in SKIP:
            continue
        ctype = name if name in TYPEDEFS or name.startswith("pthread_") else f"struct {name}"
        lines.append(f'printf("{name} . %zu\\n", sizeof({ctype}));')
        for field in fields:
            lines.append(f'printf("{name} {field} %zu\\n", '
                         f'__builtin_offsetof({ctype}, {RENAME.get((name, field), field)}));')
    with tempfile.TemporaryDirectory() as tmp:
        body = "#include <sys/utsname.h>\n#include <sys/times.h>\n#include <dirent.h>\n#include <pwd.h>\n#include <grp.h>\n"
        result = build(headers, body + "int main(void){" + "\n".join(lines) + "return 0;}", [], f"{tmp}/a")
        if result.returncode:
            sys.exit(result.stderr)
        rows = [l.split() for l in subprocess.check_output([f"{tmp}/a"], text=True).splitlines()]
        src = "#![feature(rustc_private)]\n#![crate_type=\"lib\"]\nextern crate libc;\n"
        for name, field, value in rows:
            expr = (f"size_of::<libc::{name}>()" if field == "."
                    else f"core::mem::offset_of!(libc::{name}, {field})")
            src += f'const _: () = assert!({expr} == {value}, "{name} {field}: C says {value}");\n'
        pathlib.Path(f"{tmp}/l.rs").write_text(src)
        spec = sysroot / "lib/rustlib/x86_64-unknown-purec.json"
        run = subprocess.run(["rustc", "-Zunstable-options", "--sysroot", str(sysroot), "--target", str(spec),
                              "--emit=metadata", "-o", f"{tmp}/l.rmeta", f"{tmp}/l.rs"],
                             env={**__import__("os").environ, "RUSTC_BOOTSTRAP": "1"},
                             text=True, capture_output=True)
        if run.returncode:
            sys.exit(run.stderr)
    print(f"libc layout ok: {len(ours) - len(SKIP)} structs, {len(rows)} checks")


if __name__ == "__main__":
    main()
