#!/usr/bin/env python3
"""Константы крейта libc для PureC берём из заголовков нашей libc, а не из головы.

gen_libc_consts.py <libc/include/hosted> <куда писать consts.rs>

Программка собирается хостовым clang с НАШИМИ заголовками и линкуется с хостовой libc
ради printf: ABI один (x86_64 SysV), так что числа честные.
"""
import pathlib
import re
import subprocess
import sys
import tempfile

HEADERS = """sys/types.h sys/stat.h sys/statvfs.h sys/time.h sys/resource.h sys/select.h
sys/socket.h sys/un.h sys/uio.h sys/wait.h sys/ucontext.h sys/mman.h sys/epoll.h sys/eventfd.h
sys/file.h sys/ioctl.h sys/random.h netinet/in.h netinet/tcp.h netdb.h dlfcn.h link.h errno.h
fcntl.h limits.h poll.h pthread.h sched.h semaphore.h signal.h spawn.h stdlib.h time.h unistd.h
termios.h locale.h stdio.h""".split()

# (регулярка, тип в Rust). Первое совпадение выигрывает. Чего тут нет, то в крейт не попадает.
TYPES = [
    (r"S_I(F|R|W|X)\w+", "mode_t"),
    (r"RLIM_INFINITY", "rlim_t"),
    (r"(RLIMIT_|RUSAGE_|RLIM_NLIMITS)\w*", "c_int"),
    (r"MAP_FAILED|RTLD_DEFAULT|RTLD_NEXT|PTHREAD_CANCELED", "*mut c_void"),
    (r"ST_\w+", "c_ulong"),
    (r"UTIME_\w+", "c_long"),
    (r"POLL\w+", "c_short"),
    (r"(MFD|GRND)_\w+", "c_uint"),
    (r"CLOCK_\w+", "clockid_t"),
    (r"CLOCKS_PER_SEC", "clock_t"),
    (r"PT_\w+", "u32"),
    (r"FD_SETSIZE|NCCS", "usize"),
    (r"MINSIGSTKSZ|SIGSTKSZ|PTHREAD_STACK_MIN|PTHREAD_KEYS_MAX", "size_t"),
    (r"V(INTR|QUIT|ERASE|KILL|EOF|TIME|MIN|SWTC|START|STOP|SUSP|EOL|REPRINT|DISCARD|WERASE|LNEXT|EOL2)", "usize"),
    (r"B\d+", "speed_t"),
    (r"IGNBRK|BRKINT|IGNPAR|PARMRK|INPCK|ISTRIP|INLCR|IGNCR|ICRNL|IUCLC|IXON|IXANY|IXOFF|IMAXBEL|IUTF8"
     r"|OPOST|OLCUC|ONLCR|OCRNL|ONOCR|ONLRET|OFILL|OFDEL|NLDLY|CRDLY|TABDLY|BSDLY|VTDLY|FFDLY|XTABS"
     r"|CBAUD|CSIZE|CS[5678]|CSTOPB|CREAD|PARENB|PARODD|HUPCL|CLOCAL"
     r"|ISIG|ICANON|XCASE|ECHO\w*|NOFLSH|TOSTOP|FLUSHO|PENDIN|IEXTEN", "tcflag_t"),
    (r"(TCGETS|TCSETS|TCSETSW|TCSETSF|TCFLSH|TIOC\w+|FIO\w+)", "c_ulong"),
    (r"TC(SA|I|O)\w+", "c_int"),
    (r"(AF|PF|SOCK|SOL|SO|MSG|SCM|SHUT|TCP|AI|NI|EAI|EPOLL|EFD|LOCK|PROT|MAP|MREMAP|MS|MADV|O|F|AT"
     r"|RTLD|PTHREAD|SCHED|CLONE|SIG|SA|SS|SEGV|BUS|ILL|FPE|POSIX_SPAWN|LC|_SC|_PC|_CS|REG|SEEK|ITIMER"
     r"|TIMER)_?\w*_\w+", "c_int"),
    (r"EPOLL\w+|SOMAXCONN|WNOHANG|SIG[A-Z0-9]+|E[A-Z0-9]+|NSIG", "c_int"),
    (r"(PATH|NAME|IOV|ARG|NGROUPS|HOST_NAME)_MAX|PIPE_BUF|EXIT_\w+|EOF|[RWXF]_OK|FILENAME_MAX|RAND_MAX", "c_int"),
    (r"BUFSIZ", "c_uint"),
    (r"STD(IN|OUT|ERR)_FILENO|CPU_SETSIZE|UIO_MAXIOV", "c_int"),
]

# Уже есть в общем unix/mod.rs, второй раз объявлять нельзя.
COMMON = re.compile(r"SIG_(DFL|IGN|ERR)|DT_\w+|FD_CLOEXEC|S_IS(UID|GID|VTX)|IPPROTO_\w+|INADDR_\w+")


def build(headers, body, clang_extra, out):
    include = "".join(f"#include <{h}>\n" for h in HEADERS)
    src = include + body
    resource = subprocess.check_output(["clang", "--print-resource-dir"], text=True).strip()
    return subprocess.run(
        ["clang", "-x", "c", "-", "-D__purec__=1", "-nostdinc", "-isystem", f"{resource}/include",
         "-isystem", str(headers), "-w", *clang_extra, "-o", out],
        input=src, text=True, capture_output=True)


def main():
    headers, dest = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    macros = build(headers, "", ["-dM", "-E"], "-")
    if macros.returncode:
        sys.exit(macros.stderr)
    names = {}
    for name in re.findall(r"^#define (\w+) \S", macros.stdout, re.M):
        if name.startswith("__") or COMMON.fullmatch(name):
            continue
        for pattern, rust in TYPES:
            if re.fullmatch(pattern, name):
                names[name] = rust
                break

    with tempfile.TemporaryDirectory() as tmp:
        exe = f"{tmp}/dump"
        while True:
            lines = "".join(f'    printf("{n} %lld\\n", (long long)({n}));\n' for n in sorted(names))
            result = build(headers, "int main(void) {\n" + lines + "    return 0;\n}\n",
                           ["-ferror-limit=0"], exe)
            if result.returncode == 0:
                break
            # Макрос не выражение (инициализатор, тип): выкидываем и пробуем ещё.
            bad = set(re.findall(r"\(long long\)\((\w+)\)", result.stderr))
            if not bad & names.keys():
                sys.exit(result.stderr)
            for name in bad:
                names.pop(name, None)
        values = dict(line.split() for line in subprocess.check_output([exe], text=True).splitlines())

    out = ["// Сгенерировано mk/rust/gen_libc_consts.py из заголовков libc. Руками не трогать.",
           "", "use super::*;", "use crate::prelude::*;", ""]
    for name in sorted(names):
        rust, value = names[name], int(values[name])
        if rust.startswith("*"):
            text = f"{value} as {rust}" if value >= 0 else f"!0 as {rust}"
        elif rust in ("c_ulong", "rlim_t") and value < 0:
            text = "!0"
        elif rust == "c_int" and value > 0x7FFFFFFF:
            text = f"0x{value:x}u32 as c_int"
        else:
            text = str(value)
        out.append(f"pub const {name}: {rust} = {text};")
    dest.write_text("\n".join(out) + "\n")
    print(f"{len(names)} constants -> {dest}")


if __name__ == "__main__":
    main()
