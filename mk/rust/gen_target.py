#!/usr/bin/env python3
"""x86_64-unknown-purec.json для хостового rustc. gen_target.py <куда>

Скрипты линкера, crt0 и библиотеки лежат в self-contained, поэтому sysroot
самодостаточный и его можно таскать куда угодно. Статика по умолчанию,
динамика через -C target-feature=-crt-static.
"""
import json
import pathlib
import sys

FLAVORS = ["gnu", "gnu-lld"]

spec = {
    "llvm-target": "x86_64-unknown-none-elf",
    "metadata": {"description": "PureC OS", "tier": 3, "host_tools": False, "std": True},
    "target-pointer-width": 64,
    "data-layout": "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128",
    "arch": "x86_64",
    "os": "purec",
    "vendor": "unknown",
    "target-family": ["unix"],
    "cpu": "x86-64",
    "max-atomic-width": 64,
    "linker-flavor": "gnu-lld",
    "linker": "ld.lld",
    # Как у musl: crt0 и .a наши, лежат в <sysroot>/lib/rustlib/<таргет>/lib/self-contained.
    "link-self-contained": {"components": ["crto", "libc", "unwind"]},
    # Скрипт линкера отдаём как обычный входной файл: у статики и динамики они разные,
    # а поле link-script в спеке одно на всех.
    "pre-link-objects-fallback": {
        "static-nopic-exe": ["static.ld", "crt0.o"],
        "dynamic-pic-exe": ["dynamic.ld", "interp.o", "crt0-pic.o"],
    },
    "post-link-objects-fallback": {
        "static-nopic-exe": ["libpurefs.a", "libm.a", "libpurec.a"],
        "dynamic-pic-exe": ["libunwind.so.1", "libm.so.6", "libpurec.so.2"],
    },
    "pre-link-args": {f: ["-z", "norelro", "--no-dependent-libraries"] for f in FLAVORS},
    "relocation-model": "pic",
    "code-model": "small",
    "disable-redzone": True,
    "stack-probes": {"kind": "inline"},
    "has-thread-local": True,
    "eh-frame-header": True,
    "crt-static-default": True,
    "crt-static-respected": True,
    "dynamic-linking": False,
    "executables": True,
    "position-independent-executables": True,
    "relro-level": "off",
    "panic-strategy": "unwind",
    "default-uwtable": True,
}
pathlib.Path(sys.argv[1]).write_text(json.dumps(spec, indent=2, ensure_ascii=False) + "\n")
