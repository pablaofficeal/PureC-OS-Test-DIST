# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 pablaofficeal, PureC OS
# Пакеты портов на общих библиотеках: libc++, библиотеки для Qt, сам Qt, Ladybird и std для Rust.
# Зависимости не пишем руками, а читаем из NEEDED: руками обязательно что-нибудь проебём.
import os
import re
import shutil
import subprocess

# Библиотеки, которые нужны не одному порту: каждая едет отдельным пакетом.
SHARED = {
    "zlib": (["libz.so"], "zlib compression library (shared)"),
    "brotli": (["libbrotlicommon.so", "libbrotlidec.so", "libbrotlienc.so"], "Brotli compression libraries"),
    "expat": (["libexpat.so"], "Expat XML parser library"),
    "libpng": (["libpng16.so"], "PNG image library"),
    "libjpeg-turbo": (["libjpeg.so"], "JPEG image library"),
    "freetype": (["libfreetype.so"], "FreeType font rendering library"),
    "harfbuzz": (["libharfbuzz.so"], "HarfBuzz text shaping library"),
    "fontconfig": (["libfontconfig.so"], "Font configuration library and its config files"),
    "icu": (["libicudata.so", "libicuuc.so", "libicui18n.so"], "Unicode and localization libraries (ICU)"),
}
CXX = ["libc++.so.1", "libc++abi.so.1", "libunwind.so.1"]
QT = ["libQt6Core.so", "libQt6Gui.so", "libQt6Widgets.so", "libQt6Concurrent.so"]
SYSTEM = {"libpurec.so.2": "libc", "libm.so.6": "libc", "ld-purec.so.1": "libc", "libvb.so.1": "video-backend"}


class Dyn:
    def __init__(self, dist, bin_dir, libc_rel):
        self.dist, self.bin = dist, bin_dir
        self.lib = os.path.join(bin_dir, "sysroot-dyn", "usr", "lib")
        self.build = os.path.join(bin_dir, "ladybird-build")
        self.stage = os.path.join(bin_dir, "dyn-pkg")
        # Старой libc не хватает функций, нужных Qt (fchdir) и браузеру, поэтому версия с нижней границей.
        self.need = {"libc": "libc>=" + libc_rel, "video-backend": "video-backend>=1.3.0"}
        self.owner = dict(SYSTEM)
        self.owner.update({name: "libcxx" for name in CXX})
        for package, (names, _) in SHARED.items():
            for name in names:
                self.own(name, package)
        for name in QT:
            self.own(name, "qt6")

    def own(self, base, package):
        for path in self.chain(self.lib, base):
            self.owner[os.path.basename(path)] = package

    @staticmethod
    def chain(folder, base):
        return [os.path.join(folder, n) for n in sorted(os.listdir(folder)) if n == base or n.startswith(base + ".")]

    @staticmethod
    def needed(path):
        text = subprocess.run(["readelf", "-dW", path], capture_output=True, text=True).stdout
        return re.findall(r"\(NEEDED\).*\[(.+)\]", text)

    def version(self, name):
        for entry in os.listdir(os.path.join(self.dist, "ports-src")):
            if re.fullmatch(re.escape(name) + r"-[0-9][0-9.]*", entry):
                return entry[len(name) + 1:]
        raise SystemExit("dynports: no sources of %s in ports-src" % name)

    def strip(self, package, path):
        with open(path, "rb") as f:
            if f.read(4) != b"\x7fELF":
                return path
        out = os.path.join(self.stage, package, os.path.basename(path))
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run(["llvm-strip", "--strip-unneeded", "-o", out, path], check=True)
        return out

    def make(self, name, version, desc, paths, tree=(), links=(), extra=(), backup=()):
        """paths: (папка в системе, файл). Симлинки остаются симлинками, ELF чистим от отладки."""
        shutil.rmtree(os.path.join(self.stage, name), ignore_errors=True)
        files, out_links, depends = [], list(links), set(extra)
        for dest, path in paths:
            target = "%s/%s" % (dest, os.path.basename(path))
            if os.path.islink(path):
                out_links.append((target, os.readlink(path)))
                continue
            files.append((target, self.strip(name, path)))
            for lib in self.needed(path):
                owner = self.owner.get(lib)
                if owner is None:
                    raise SystemExit("dynports: %s needs %s, no package has it" % (path, lib))
                if owner != name:
                    depends.add(owner)
        return {"name": name, "version": lambda: version, "rel": 1, "desc": desc, "files": files + list(tree),
                "links": out_links, "depend": [self.need.get(d, d) for d in sorted(depends)], "backup": list(backup)}

    def tree(self, src, dest):
        out = []
        for root, dirs, names in os.walk(src):
            dirs.sort()
            for name in sorted(names):
                full = os.path.join(root, name)
                out.append(("%s/%s" % (dest, os.path.relpath(full, src)), os.path.realpath(full)))
        return out

    def libcxx(self):
        with open(os.path.join(self.dist, "mk", "cxx", "versions.txt")) as f:
            version = re.search(r"llvmorg-([0-9.]+)", f.read()).group(1)
        libs = [("usr/lib", os.path.join(self.bin, "lib", n)) for n in CXX]
        return self.make("libcxx", version, "C++ standard library and unwinder: shared libc++, libc++abi, libunwind", libs)

    def shared(self, name):
        bases, desc = SHARED[name]
        libs = [("usr/lib", p) for b in bases for p in self.chain(self.lib, b)]
        tree, backup = [], []
        if name == "fontconfig":
            root = os.path.join(self.bin, "sysroot-dyn")
            tree = self.tree(os.path.join(root, "etc", "fonts"), "etc/fonts")
            backup = ["etc/fonts/fonts.conf"]
        return self.make(name, self.version(name), desc, libs, tree=tree, backup=backup)

    def qt6(self):
        libs = [("usr/lib", p) for b in QT for p in self.chain(self.lib, b)]
        version = [p for _, p in libs if not os.path.islink(p)][0].split(".so.")[1]
        plugins = os.path.join(self.lib, "qt6", "plugins")
        for kind in sorted(os.listdir(plugins)):
            libs += [("usr/lib/qt6/plugins/" + kind, os.path.join(plugins, kind, n))
                     for n in sorted(os.listdir(os.path.join(plugins, kind))) if n.endswith(".so")]
        return self.make("qt6", version, "Qt 6 toolkit: Core, Gui, Widgets and the PureC OS platform plugin", libs)

    def ladybird(self):
        bins = [("usr/bin", os.path.join(self.build, "bin", n)) for n in ("ladybird", "ladybird-driver")]
        helpers = os.path.join(self.build, "libexec")
        bins += [("usr/libexec", os.path.join(helpers, n)) for n in sorted(os.listdir(helpers))]
        # curl, Skia и FFmpeg собраны с патчами Ladybird, другим они ни к чему: везём вместе с браузером.
        queue, private = [p for _, p in bins], {}
        while queue:
            for lib in self.needed(queue.pop()):
                if lib in private or self.owner.get(lib, "ladybird") != "ladybird":
                    continue
                for folder in (os.path.join(self.build, "lib"), self.lib):
                    if os.path.exists(os.path.join(folder, lib)):
                        private[lib] = os.path.join(folder, lib)
                        queue.append(private[lib])
                        break
                else:
                    raise SystemExit("dynports: ladybird needs %s, not built" % lib)
        libs, seen = [], set()
        for lib, path in sorted(private.items()):
            self.owner[lib] = "ladybird"
            while path not in seen:
                seen.add(path)
                libs.append(("usr/lib", path))
                if os.path.islink(path):
                    path = os.path.join(os.path.dirname(path), os.readlink(path))
        # Релизов у Ladybird нет, поэтому версия по дате коммита: она хотя бы растёт.
        day = subprocess.run(["git", "-C", os.path.join(self.dist, "ladybird-src"), "log", "-1", "--format=%cd", "--date=format:%Y%m%d"],
                             check=True, capture_output=True, text=True).stdout.strip()
        tree = self.tree(os.path.join(self.build, "share", "Lagom"), "usr/share/Lagom")
        tree.append(("usr/share/applications/ladybird.desktop", os.path.join(self.dist, "mk", "ladybird", "ladybird.desktop")))
        return self.make("ladybird", "0.1.0." + day, "Ladybird web browser (preview: heavy pages may not draw, no sound)",
                         bins + libs, tree=tree)

    def rust_std(self):
        with open(os.path.join(self.dist, "mk", "rust", "fetch.sh")) as f:
            version = re.search(r"VERSION=([0-9.]+)", f.read()).group(1)
        root = os.path.join(self.bin, "rust-sysroot", "lib", "rustlib")
        return {"name": "rust-std", "version": lambda: version, "rel": 1,
                "desc": "Rust standard library for the x86_64-unknown-purec target", "files": self.tree(root, "usr/lib/rustlib"),
                "links": [], "depend": [self.need["libc"], "libcxx"], "backup": []}

    def port(self, name):
        if name in SHARED:
            return self.shared(name)
        return {"libcxx": self.libcxx, "qt6": self.qt6, "ladybird": self.ladybird, "rust-std": self.rust_std}[name]()


NAMES = ["libcxx"] + list(SHARED) + ["qt6", "ladybird", "rust-std"]
