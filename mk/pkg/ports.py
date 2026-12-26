#!/usr/bin/env python3
import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
# Корень ядра (исходники) и свой bin/ дистра (всё собранное).
KROOT = os.environ.get("PUREC_ROOT") or os.path.abspath(os.path.join(ROOT, ".."))
BIN = os.environ.get("BIN_DIR") or os.path.join(ROOT, "bin")


def where(path):
    """Путь из списков пакетов: bin/... — в bin/ дистра, src/... и прочее ядерное — в ядре."""
    if path == "bin" or path.startswith("bin/"):
        return os.path.join(BIN, path[4:])
    full = os.path.join(ROOT, path)
    if not os.path.exists(full) and os.path.exists(os.path.join(KROOT, path)):
        return os.path.join(KROOT, path)
    return full
# Инструменты пакетов (mkpkg, pkgsign, pkglib) живут в ядре: mk/pkg ядра.
PKG_TOOLS = os.path.join(KROOT, "mk", "pkg")
sys.path.insert(0, PKG_TOOLS)


def read(path):
    with open(where(path), "r", errors="replace") as f:
        return f.read()


def grab(path, pattern, default):
    try:
        m = re.search(pattern, read(path), re.M)
        return m.group(1) if m else default
    except OSError:
        return default


def lua_version():
    return grab("programs/PureC-OS-Core-Programs/lua/lua.h", r'LUA_VERSION_RELEASE\s+"(\d+)"', "0").join(["5.4.", ""])


def vim_version():
    major = grab("vim/src/version.h", r"VIM_VERSION_MAJOR\s+(\d+)", "9")
    minor = grab("vim/src/version.h", r"VIM_VERSION_MINOR\s+(\d+)", "0")
    return "%s.%s" % (major, minor)


def curl_version():
    return grab("curl/include/curl/curlver.h", r'LIBCURL_VERSION "([0-9.]+)', "8.0.0")


def sdl_version():
    base = "SDL/include/SDL_version.h"
    return "%s.%s.%s" % (grab(base, r"SDL_MAJOR_VERSION\s+(\d+)", "2"), grab(base, r"SDL_MINOR_VERSION\s+(\d+)", "0"),
                         grab(base, r"SDL_PATCHLEVEL\s+(\d+)", "0"))


def ffmpeg_version():
    return grab("ffmpeg/RELEASE", r"^([0-9.]+)", "0")


def zlib_version():
    return grab("netsurf-libs/zlib/zlib.h", r'#define ZLIB_VERSION "([0-9.]+)', "0")


def shared_libs(srcdir):
    """Файлы и симлинки .so из srcdir в usr/lib: (files, links)."""
    files, links = [], []
    base = where(srcdir)
    for name in sorted(os.listdir(base)) if os.path.isdir(base) else []:
        full = os.path.join(base, name)
        if ".so" not in name:
            continue
        if os.path.islink(full):
            links.append(("usr/lib/" + name, os.readlink(full)))
        else:
            files.append(("usr/lib/" + name, "%s/%s" % (srcdir, name)))
    return files, links


def netsurf_version():
    major = grab("netsurf/desktop/version.c", r"netsurf_version_major = (\d+)", "3")
    minor = grab("netsurf/desktop/version.c", r"netsurf_version_minor = (\d+)", "12")
    return "%s.%s" % (major, minor)


def netsurf_files():
    res = "netsurf/frontends/framebuffer/res/"
    names = ["Messages", "default.css", "internal.css", "quirks.css", "adblock.css", "welcome.html",
             "credits.html", "licence.html", "netsurf.png", "favicon.png"]
    return [("usr/bin/netsurf", "bin/programs/netsurf"), ("usr/share/applications/netsurf.desktop", "mk/netsurf/netsurf.desktop"),
            ("usr/local/share/netsurf/Choices", "mk/netsurf/Choices")] \
        + [("usr/local/share/netsurf/" + n, res + n) for n in names]


def wolf_version():
    return grab("wolfssl/wolfssl/version.h", r'LIBWOLFSSL_VERSION_STRING "([0-9.]+)"', "5.0.0")


def make_version():
    return grab("gnumake/configure.ac", r"AC_INIT\(\[GNU Make\],\[([0-9.]+)\]", "4.4")


def nasm_version():
    try:
        return read("nasm/version").strip()
    except OSError:
        return "0"


def binutils_version():
    return grab("binutils/bfd/version.m4", r"m4_define\(\[BFD_VERSION\], \[([0-9.]+)\]\)", "0")


BINUTILS_TOOLS = ["as", "ld", "ar", "ranlib", "nm", "objdump", "objcopy", "strip", "readelf",
                  "size", "strings", "addr2line", "c++filt"]


def python_version():
    return grab("cpython/Include/patchlevel.h", r'#define PY_VERSION\s+"([0-9.]+)"', "0")


def sqlite_version():
    return grab("sqlite/sqlite3.h", r'#define SQLITE_VERSION\s+"([0-9.]+)"', "0")


def libffi_version():
    return grab("libffi/configure", r"^PACKAGE_VERSION='([0-9.]+)'", "0")


def wayland_version():
    return grab("wayland/meson.build", r"^\s*version: '([0-9.]+)'", "0")


def openssl_version():
    v = dict(re.findall(r"^(MAJOR|MINOR|PATCH)=(\d+)", read("openssl/VERSION.dat"), re.M))
    return "%s.%s.%s" % (v.get("MAJOR", "0"), v.get("MINOR", "0"), v.get("PATCH", "0"))


def gcc_version():
    try:
        return read("gcc/gcc/BASE-VER").strip()
    except OSError:
        return "0"


def gcc_files():
    ver = gcc_version()
    lib = "usr/lib/gcc/x86_64-elf/" + ver
    libexec = "usr/libexec/gcc/x86_64-elf/" + ver
    try:
        libgcc = subprocess.check_output(["x86_64-elf-gcc", "-print-libgcc-file-name"], text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        libgcc = "bin/lib/libgcc.a"
    return [("usr/bin/gcc", "bin/programs/gcc/gcc"), ("usr/bin/cc", "bin/programs/gcc/gcc"),
            ("usr/bin/cpp", "bin/programs/gcc/cpp"),
            (libexec + "/cc1", "bin/programs/gcc/cc1"), (libexec + "/collect2", "bin/programs/gcc/collect2"),
            (lib + "/specs", "mk/gcc/specs"), (lib + "/libgcc.a", libgcc),
            ("usr/lib/purec/userspace.ld", "linker-userspace.ld"),
            ("usr/lib/purec/userspace-cxx.ld", "linker-userspace-cxx.ld"),
            ("usr/bin/g++", "bin/programs/gcc/g++"), ("usr/bin/c++", "bin/programs/gcc/g++"),
            (libexec + "/cc1plus", "bin/programs/gcc/cc1plus"),
            ("usr/lib/libstdc++.a", "bin/programs/gcc/libstdc++.a"),
            ("usr/lib/libc++.a", "bin/cxx-stage/lib/libc++.a"), ("usr/lib/libc++abi.a", "bin/cxx-stage/lib/libc++abi.a"),
            ("usr/lib/libunwind.a", "bin/cxx-stage/lib/libunwind.a")] \
        + header_tree("bin/gcc-build/gcc/include", lib + "/include") \
        + full_tree("bin/cxx-stage/include/c++/v1", "usr/include/c++/v1")


def llvm_version():
    parts = [grab("llvm/cmake/Modules/LLVMVersion.cmake", r"set\(LLVM_VERSION_%s (\d+)\)" % k, "0") for k in ("MAJOR", "MINOR", "PATCH")]
    return ".".join(parts)


def llvm_files():
    major = llvm_version().split(".")[0]
    tools = ["clang", "ld.lld", "llvm-ar", "llvm-nm", "llvm-objdump", "llvm-ranlib"]
    return [("usr/bin/" + t, "bin/programs/llvm/" + t) for t in tools] \
        + [("etc/clang/x86_64-unknown-unknown-elf-clang.cfg", "mk/llvm/etc/clang/x86_64-unknown-unknown-elf-clang.cfg"),
           ("etc/clang/x86_64-unknown-unknown-elf-clang++.cfg", "mk/llvm/etc/clang/x86_64-unknown-unknown-elf-clang++.cfg")] \
        + full_tree("bin/llvm-build/lib/clang/%s/include" % major, "usr/lib/clang/%s/include" % major)


def tcc_version():
    try:
        return read("tcc/VERSION").strip().replace("rc", "rc")
    except OSError:
        return "0.9.28"


def git_version():
    m = re.search(r"v?(\d+\.\d+\.\d+)", read("mk/git/versions.txt")) if os.path.exists(where("mk/git/versions.txt")) else None
    return m.group(1) if m else "2.0.0"


def header_tree(srcdir, destdir):
    out = []
    base = where(srcdir)
    for root, dirs, names in os.walk(base):
        dirs.sort()
        for name in sorted(names):
            if name.endswith(".h"):
                rel = os.path.relpath(os.path.join(root, name), base)
                out.append(("%s/%s" % (destdir, rel), "%s/%s" % (srcdir, rel)))
    return out


def full_tree(srcdir, destdir):
    out = []
    base = where(srcdir)
    for root, dirs, names in os.walk(base):
        dirs.sort()
        for name in sorted(names):
            rel = os.path.relpath(os.path.join(root, name), base)
            out.append(("%s/%s" % (destdir, rel), "%s/%s" % (srcdir, rel)))
    return out


def header_files(srcdir, destdir, pattern):
    out = []
    base = where(srcdir)
    if not os.path.isdir(base):
        return out
    for name in sorted(os.listdir(base)):
        if re.match(pattern, name):
            out.append(("%s/%s" % (destdir, name), "%s/%s" % (srcdir, name)))
    return out


def libc_version():
    return read("programs/PureC-OS-Core-Programs/libc/VERSION").strip() or "0"


def libc_dev_files():
    return [("lib/libpurec.a", "bin/lib/libpurec.a"), ("lib/libm.a", "bin/lib/libm.a"), ("lib/libpurefs.a", "bin/lib/libpurefs.a"),
            ("lib/crt0.o", "bin/lib/crt0.o"), ("usr/include/purefs.h", "src/libfs/include/purefs.h")] \
        + full_tree("programs/PureC-OS-Core-Programs/libc/include/hosted", "usr/include")


PORTS = [
    {"name": "vim", "version": vim_version, "rel": 1, "desc": "Vi IMproved text editor",
     "files": [("usr/bin/vim", "bin/programs/vim"), ("etc/vimrc", "rootfs/etc/vimrc")], "backup": ["etc/vimrc"]},
    {"name": "lua", "version": lua_version, "rel": 1, "desc": "Lua scripting language",
     "files": [("usr/bin/lua", "bin/programs/lua")]},
    {"name": "micropython", "version": lambda: "1.0.0", "rel": 1, "desc": "Python for small systems",
     "files": [("usr/bin/micropython", "bin/programs/micropython")]},
    {"name": "make", "version": make_version, "rel": 5, "desc": "GNU make",
     "files": [("usr/bin/make", "bin/programs/make")]},
    {"name": "git", "version": git_version, "rel": 1, "desc": "Distributed version control",
     "files": [("usr/bin/git", "bin/programs/git"), ("usr/libexec/git-core/git", "bin/programs/git"),
               ("usr/libexec/git-core/git-remote-http", "bin/programs/git-remote-http"),
               ("usr/libexec/git-core/git-remote-https", "bin/programs/git-remote-http"),
               ("usr/share/git-core/templates/description", "bin/git-templates/description"),
               ("usr/share/git-core/templates/info/exclude", "bin/git-templates/info/exclude")]},
    {"name": "nasm", "version": nasm_version, "rel": 1, "desc": "Netwide Assembler and disassembler",
     "files": [("usr/bin/nasm", "bin/programs/nasm"), ("usr/bin/ndisasm", "bin/programs/ndisasm"),
               ("usr/share/man/nasm.1", "nasm/nasm.1"), ("usr/share/man/ndisasm.1", "nasm/ndisasm.1")]},
    {"name": "binutils", "version": binutils_version, "rel": 1,
     "desc": "GNU assembler, linker and binary tools (target x86_64-elf)",
     "files": [("usr/bin/" + t, "bin/programs/binutils/" + t) for t in BINUTILS_TOOLS]},
    {"name": "libc-dev", "version": libc_version, "rel": 1,
     "desc": "PureC libc headers and static libraries for compilers",
     "files": libc_dev_files()},
    {"name": "gcc", "version": gcc_version, "rel": 3,
     "desc": "GNU C and C++ compiler (target x86_64-elf, C++ on libc++)", "depend": ["binutils", "libc-dev"],
     "files": gcc_files()},
    {"name": "llvm", "version": llvm_version, "rel": 1,
     "desc": "LLVM compiler infrastructure: clang C/C++ compiler and lld linker (targets X86, AArch64)",
     "depend": ["gcc", "libc-dev"], "files": llvm_files(),
     "links": [("usr/bin/clang++", "clang")]},
    {"name": "openssl", "version": openssl_version, "rel": 1,
     "desc": "OpenSSL TLS toolkit: openssl command, libssl and libcrypto (static)",
     "files": [("usr/bin/openssl", "bin/programs/openssl"), ("usr/lib/libssl.a", "bin/ns-stage/lib/libssl.a"),
               ("usr/lib/libcrypto.a", "bin/ns-stage/lib/libcrypto.a"), ("etc/ssl/openssl.cnf", "openssl/apps/openssl.cnf")]
     + header_files("bin/ns-stage/include/openssl", "usr/include/openssl", r".*\.h$"), "backup": ["etc/ssl/openssl.cnf"]},
    {"name": "python", "version": python_version, "rel": 1,
     "desc": "Python 3 programming language (CPython, static build with the standard library)",
     "files": full_tree("bin/cpython-pkg/usr", "usr"),
     "links": [("usr/bin/python3", "python3.14"), ("usr/bin/python", "python3")]},
    {"name": "sqlite", "version": sqlite_version, "rel": 1,
     "desc": "SQLite database engine: sqlite3 shell, static library and headers",
     "files": [("usr/bin/sqlite3", "bin/programs/sqlite3"), ("usr/lib/libsqlite3.a", "bin/sqlite-stage/lib/libsqlite3.a"),
               ("usr/include/sqlite3.h", "bin/sqlite-stage/include/sqlite3.h"),
               ("usr/include/sqlite3ext.h", "bin/sqlite-stage/include/sqlite3ext.h")]},
    {"name": "libffi", "version": libffi_version, "rel": 1,
     "desc": "Foreign function interface library (static library and headers)",
     "files": [("usr/lib/libffi.a", "bin/wayland-stage/usr/lib/libffi.a"),
               ("usr/lib/pkgconfig/libffi.pc", "bin/wayland-stage/usr/lib/pkgconfig/libffi.pc"),
               ("usr/include/ffi.h", "bin/wayland-stage/usr/include/ffi.h"),
               ("usr/include/ffitarget.h", "bin/wayland-stage/usr/include/ffitarget.h")]},
    {"name": "wayland", "version": wayland_version, "rel": 1,
     "desc": "Wayland protocol libraries: client, server, cursor, egl (static) and wayland-selftest",
     "depend": ["libffi"],
     "files": [("usr/bin/wayland-selftest", "bin/programs/wayland-selftest"),
               ("usr/share/wayland/wayland.xml", "bin/wayland-stage/usr/share/wayland/wayland.xml")]
     + [("usr/lib/lib%s.a" % n, "bin/wayland-stage/usr/lib/lib%s.a" % n)
        for n in ("wayland-client", "wayland-server", "wayland-cursor", "wayland-egl")]
     + header_files("bin/wayland-stage/usr/include", "usr/include", r"wayland-.*\.h$")
     + header_files("bin/wayland-stage/usr/lib/pkgconfig", "usr/lib/pkgconfig", r"wayland-.*\.pc$")},
    {"name": "tcc", "version": tcc_version, "rel": 1, "desc": "Tiny C compiler",
     "files": [("usr/bin/tcc", "bin/programs/tcc"), ("lib/tcc/libtcc1.a", "bin/lib/tcc/libtcc1.a")]
     + header_files("tcc/include", "lib/tcc/include", r".*\.h$")},
    {"name": "wolfssl", "version": wolf_version, "rel": 1, "desc": "wolfSSL TLS library (development files)",
     "files": [("usr/lib/libwolf.a", "bin/lib/libwolf.a"), ("usr/include/wolfssl/user_settings.h", "wolfssl/purec/user_settings.h")]
     + header_tree("wolfssl/wolfssl", "usr/include/wolfssl")},
    {"name": "netsurf", "version": netsurf_version, "rel": 1, "desc": "NetSurf web browser", "backup": ["usr/local/share/netsurf/Choices"],
     "files": netsurf_files()},
    {"name": "sdl2", "version": sdl_version, "rel": 1, "desc": "Simple DirectMedia Layer 2: shared and static libraries, headers",
     "depend": ["libgui", "video-backend"],
     "files": [("usr/lib/libSDL2.a", "bin/lib/libSDL2.a"), ("usr/lib/libSDL2_mixer.a", "bin/lib/libSDL2_mixer.a"),
               ("usr/lib/libSDL2-2.0.so.0", "bin/sdl2-stage/usr/lib/libSDL2-2.0.so.0"),
               ("usr/lib/pkgconfig/sdl2.pc", "src/libsdl2/sdl2.pc")]
     + header_files("SDL/include", "usr/include/SDL2", r".*\.h$"),
     "links": [("usr/lib/libSDL2.so", "libSDL2-2.0.so.0")]},
    {"name": "zlib", "version": zlib_version, "rel": 1, "desc": "zlib compression library (shared)",
     "files": [("usr/lib/libz.so.1", "bin/zlib-stage/usr/lib/libz.so.1"),
               ("usr/include/zlib.h", "bin/zlib-stage/usr/include/zlib.h"),
               ("usr/include/zconf.h", "bin/zlib-stage/usr/include/zconf.h")],
     "links": [("usr/lib/libz.so", "libz.so.1")]},
    {"name": "ffmpeg", "version": ffmpeg_version, "rel": 1,
     "desc": "FFmpeg: ffmpeg, ffprobe, ffplay and the libav shared libraries",
     "depend": ["zlib", "sdl2"],
     "files": [("usr/bin/" + n, "bin/ffmpeg-stage/usr/bin/" + n) for n in ("ffmpeg", "ffprobe", "ffplay")]
     + shared_libs("bin/ffmpeg-stage/usr/lib")[0]
     + full_tree("bin/ffmpeg-stage/usr/include", "usr/include")
     + full_tree("bin/ffmpeg-stage/usr/lib/pkgconfig", "usr/lib/pkgconfig"),
     "links": shared_libs("bin/ffmpeg-stage/usr/lib")[1]},
    {"name": "chocolate-doom", "version": lambda: "3.1.0", "rel": 1, "desc": "Doom source port (SDL2)",
     "depend": [], "files": [("usr/bin/chocolate-doom", "bin/programs/chocolate-doom")]},
]


def main():
    p = argparse.ArgumentParser(description="build the port packages as GitHub release assets")
    p.add_argument("output")
    p.add_argument("--name", default="ports")
    p.add_argument("--sign")
    p.add_argument("--only", action="append", default=[])
    p.add_argument("--pkgrel", type=int)
    args = p.parse_args()
    os.makedirs(args.output, exist_ok=True)
    built = 0
    for port in PORTS:
        if args.only and port["name"] not in args.only:
            continue
        files = []
        missing = []
        for dest, src in port["files"]:
            full = where(src)
            if os.path.isfile(full):
                files.append("--file")
                files.append("%s=%s" % (dest, full))
            else:
                missing.append(src)
        if missing:
            print("skip %s: not built (%s)" % (port["name"], missing[0]), file=sys.stderr)
            continue
        cmd = [sys.executable, os.path.join(PKG_TOOLS, "mkpkg.py"), "--name", port["name"],
               "--version", "%s-%d" % (port["version"](), args.pkgrel or port["rel"]), "--desc", port["desc"], "-o", args.output] + files
        for dep in port.get("depend", []):
            cmd += ["--depend", dep]
        for b in port.get("backup", []):
            cmd += ["--backup", b]
        for dest, target in port.get("links", []):
            cmd += ["--link", "%s=%s" % (dest, target)]
        out = subprocess.run(cmd, check=True, stdout=subprocess.PIPE, text=True).stdout.strip().splitlines()[-1]
        asset = os.path.join(args.output, out)
        if args.sign:
            subprocess.run([sys.executable, os.path.join(PKG_TOOLS, "pkgsign.py"), "sign", args.sign, asset, asset + ".sig"],
                           check=True)
        built += 1
        print("built %s%s" % (out, " + .sig" if args.sign else ""))
    print("%d package(s) in %s; upload each NAME-VERSION-x86_64.pkg.tar.gz (and .sig) as an asset of a "
          "GitHub release in the repository listed for NAME in /etc/pkg/pkg.conf" % (built, args.output))


if __name__ == "__main__":
    main()
