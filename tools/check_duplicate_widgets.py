#!/usr/bin/env python3
"""Fail when the same widget is declared in more than one place
(Ali's Flutter rule: common UI lives once in shared_ui, no duplicated widgets).

Two checks over class declarations in packages/*/lib and app/lib:
 1. same class NAME declared more than once (original check)
 2. same normalized BODY under different names (copy-paste renames):
    comments stripped, whitespace collapsed, the class's own name replaced
    by a placeholder, then hashed. Catches the duplicated cart button /
    photo placeholder class of dup the name-only check missed.
"""
import os
import re
import sys
import hashlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASS_RE = re.compile(r"class\s+(\w+)\s+extends\s+(?:\w*Widget|State\b)")
COMMENT_RE = re.compile(r"//[^\n]*|/\*.*?\*/", re.S)


def class_body(text, start):
    i = text.index("{", start)
    depth = 0
    for j in range(i, len(text)):
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                return text[i:j + 1]
    return text[i:]


def normalize(name, body):
    body = COMMENT_RE.sub("", body)
    body = re.sub(r"\b" + re.escape(name) + r"\b", "<WIDGET>", body)
    return re.sub(r"\s+", " ", body).strip()


declared = {}  # name -> [paths]
bodies = {}    # body hash -> [(name, path)]
for base in ("packages", "app"):
    top = os.path.join(ROOT, base)
    for dirpath, _, files in os.walk(top):
        if f"{os.sep}lib" not in dirpath + os.sep:
            continue
        for f in sorted(files):
            if not f.endswith(".dart") or f.endswith(".g.dart"):
                continue
            path = os.path.join(dirpath, f)
            rel = os.path.relpath(path, ROOT)
            text = open(path).read()
            for m in CLASS_RE.finditer(text):
                name = m.group(1)
                declared.setdefault(name, []).append(rel)
                h = hashlib.sha1(normalize(name, class_body(text, m.start())).encode()).hexdigest()[:12]
                bodies.setdefault(h, []).append((name, rel))

failed = False
for name, paths in sorted(declared.items()):
    if len(paths) > 1:
        print(f"DUPLICATE WIDGET NAME {name}: {', '.join(paths)}")
        failed = True
for h, entries in sorted(bodies.items()):
    paths = {p for _, p in entries}
    names = {n for n, _ in entries}
    if len(entries) > 1 and (len(paths) > 1 or len(names) > 1):
        desc = ", ".join(f"{n} ({p})" for n, p in entries)
        print(f"DUPLICATE WIDGET BODY: {desc}")
        failed = True
if failed:
    sys.exit(1)
print(f"duplicate widget check OK: {len(declared)} widget classes, no duplicate names or bodies")
