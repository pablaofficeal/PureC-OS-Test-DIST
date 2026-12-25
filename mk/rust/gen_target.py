#!/usr/bin/env python3
"""x86_64-unknown-purec.json для хостового rustc. gen_target.py <linker-script> <куда>

Скрипт линкера зашивается прямо в спеку, crt0.o и библиотеки лежат в self-contained,
поэтому sysroot самодостаточный и его можно таскать куда угодно.
"""
import json
import pathlib
import sys

LIBS = ["--start-group", "-lpurefs", "-lm", "-lpurec", "--end-group"]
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
    "link-script": pathlib.Path(sys.argv[1]).read_text(),
    # Как у musl: crt0 и .a наши, лежат в <sysroot>/lib/rustlib/<таргет>/lib/self-contained.
    "link-self-contained": {"components": ["crto", "libc", "unwind"]},
    "pre-link-objects-fallback": {kind: ["crt0.o"] for kind in ("static-nopic-exe", "dynamic-nopic-exe")},
    "pre-link-args": {f: ["-z", "norelro", "--no-dependent-libraries"] for f in FLAVORS},
    "late-link-args": {f: LIBS for f in FLAVORS},
    "relocation-model": "static",
    "code-model": "small",
    "disable-redzone": True,
    "stack-probes": {"kind": "inline"},
    "has-thread-local": True,
    "eh-frame-header": True,
    "crt-static-default": True,
    "crt-static-respected": True,
    "dynamic-linking": False,
    "executables": True,
    "position-independent-executables": False,
    "relro-level": "off",
    "panic-strategy": "unwind",
    "default-uwtable": True,
}
pathlib.Path(sys.argv[2]).write_text(json.dumps(spec, indent=2, ensure_ascii=False) + "\n")
