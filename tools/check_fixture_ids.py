#!/usr/bin/env python3
"""Fail when two test files claim the same fixed row id.

Reads the SQL stream tools/run_db_tests_supabase.sh --print emits - the same
stream the suite runs, so no database, no migrations, and no way for the check
to drift from the file order or the stripping.

Why it exists: on 7 Dec 099_admin_count_orders_edges.sql and
0102_admin_ledger_statement_day.sql both inserted fda60000-...-0001/2 into
auth.users. The stream is one transaction, so 099's rows were still there when
0102 inserted and users_pkey rejected it; every pull request's marketak-test
failed at file 88, and main's own CI never saw it because that job runs on pull
requests only.

The rule, and what it deliberately does not do:

  * A claim is a literal in the *id position* of an `insert ... (columns)
    values (...)` row: the column list must name `id`, and only the element at
    that position is read. Reading every uuid in a statement that mentions id
    gives false positives: 004 and 006 both name 22222222-... in statements
    with an id column, one as a user and one as a vendor.
  * An `insert ... on conflict` cannot raise a duplicate key, so it is not a
    claim.
  * The same file claiming an id twice is fine; the test is distinct files.
  * Tables are not restricted. Sharing a row across files is deliberate in this
    suite (012 and 013 reference 008's customer), but only 008 *inserts* it, so
    a claim stays one file's.

Usage: tools/check_fixture_ids.py                check this repo's stream
       tools/check_fixture_ids.py --stream FILE  check a captured stream
Exit 1 with one line per colliding id, all of them, not just the first.
"""
import os
import re
import subprocess
import sys

UUID = re.compile(r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-"
                  r"[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
MARKER = re.compile(r"^\\echo == test (.+)$", re.M)
INSERT = re.compile(r"insert\s+into\s+([a-zA-Z_][\w.]*)\s*\(([^)]*)\)\s*values",
                    re.I)


def strip_comments(sql):
    return re.sub(r"--[^\n]*", "", sql)


def tuples_after(sql, i):
    """Yield each top-level (...) group of a values list, without its parens."""
    out, depth, cur = [], 0, ""
    while i < len(sql):
        c = sql[i]
        if c == "(":
            depth += 1
            if depth == 1:
                cur = ""
                i += 1
                continue
        elif c == ")":
            depth -= 1
            if depth == 0:
                out.append(cur)
                i += 1
                while i < len(sql) and sql[i] in " \t\r\n":
                    i += 1
                if i < len(sql) and sql[i] == ",":
                    i += 1
                    continue
                if i < len(sql) and sql[i] == ";":
                    return out
                continue
            cur += c
            i += 1
            continue
        elif c == ";" and depth == 0:
            return out
        cur += c
        i += 1
    return out


def elements(t):
    out, depth, cur = [], 0, ""
    for c in t:
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
        if c == "," and depth == 0:
            out.append(cur)
            cur = ""
        else:
            cur += c
    out.append(cur)
    return out


def claims(stream):
    """{(table, id): {file: [line, ...]}} for every id-position literal."""
    found = {}
    marks = [(m.start(), m.group(1)) for m in MARKER.finditer(stream)]
    for n, (start, name) in enumerate(marks):
        end = marks[n + 1][0] if n + 1 < len(marks) else len(stream)
        body = strip_comments(stream[start:end])
        for m in INSERT.finditer(body):
            table = m.group(1).lower()
            cols = [c.strip().lower() for c in m.group(2).split(",")]
            if "id" not in cols:
                continue
            stmt_end = body.find(";", m.end())
            stmt = body[m.start():stmt_end if stmt_end != -1 else len(body)]
            if re.search(r"\bon\s+conflict\b", stmt, re.I):
                continue
            pos = cols.index("id")
            for tup in tuples_after(body, m.end()):
                parts = elements(tup)
                if pos >= len(parts):
                    continue
                hit = UUID.search(parts[pos])
                if hit:
                    line = body[:m.start()].count("\n") + 1
                    found.setdefault((table, hit.group(0).lower()),
                                     {}).setdefault(name, []).append(line)
    return found


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--stream":
        stream = open(sys.argv[2]).read()
    elif len(sys.argv) == 1:
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        stream = subprocess.run([os.path.join(root, "tools",
                                              "run_db_tests_supabase.sh"),
                                 "--print"],
                                check=True, capture_output=True,
                                text=True).stdout
    else:
        sys.exit("usage: check_fixture_ids.py [--stream FILE]")

    found = claims(stream)
    bad = {k: v for k, v in found.items() if len(v) > 1}
    if not bad:
        print("ok: every fixed row id is claimed by one file (%d ids, %d tables)"
              % (len(found), len({t for t, _ in found})))
        return 0
    for (table, ident), files in sorted(bad.items()):
        where = ", ".join("%s:%s" % (f, ",".join(str(l) for l in sorted(ls)))
                          for f, ls in sorted(files.items()))
        print("FAIL: %s %s is inserted by more than one test file: %s"
              % (table, ident, where))
    print("FAIL: %d id(s) claimed by more than one file; the stream is one "
          "transaction, so the first file's row is still there for the second"
          % len(bad))
    return 1


if __name__ == "__main__":
    sys.exit(main())
