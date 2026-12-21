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

The second rule, added 21 Dec 2026 for the same reason. Some columns are
unique or consumed on use, so two files may not share their value either:

  * inbound_wallet_messages (device_id, message_id) is the retry key 0237
    declares unique. 242 and 260 both inserted ('dev', 'p1'); the project, one
    transaction, rejected the second insert.
  * a transfer reference is spent by the first file that declares it. 242 paid
    an order with 027097061350, and 260's declaration of the same reference came
    back used instead of paid. A reference is read from parsed_reference in an
    inbound_wallet_messages insert and from the second argument of
    submit_wallet_payment.

Both are only a problem across files, so a file reusing its own value stays
fine, and both are silent on a suite that is clean - the check is meant to fire
on a new collision, not on the shape of an old file.

The third rule, added the same night for the same reason. Settings outlive a
file exactly as rows do - the suite is one transaction and nothing a file does
is undone when it ends - so a file that changes a setting owns putting it back
to the shipped value, and it must do that as the owner, because `settings` has
no client write path (0049) and an authenticated update is refused:

  * a file that writes a settings key and leaves it at something other than the
    value the migrations ship fails, naming the file and the key.
  * a file that writes `settings` while the role is not the owner fails, because
    the write did nothing and the file goes on to assert a value it never set.

Both are static: the shipped value comes from the migrations' own
`insert into settings`, and the role is read from the `set role` lines around
the write. Writes inside a dollar-quoted block are not statements the file
runs - that is how a refusal test writes one on purpose - so they are ignored.

Usage: tools/check_fixture_ids.py                check this repo's stream
       tools/check_fixture_ids.py --stream FILE  check a captured stream
Exit 1 with one line per colliding id or shared value, all of them, not just
the first.
"""
import glob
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


PAIR_TABLE = "inbound_wallet_messages"
SUBMIT = re.compile(r"submit_wallet_payment\s*\(", re.I)
QUOTED = re.compile(r"'([^']*)'")
DIGITS = re.compile(r"^\d{6,}$")


def literals_of(t):
    """The first string literal in an element, or None."""
    hit = QUOTED.search(t)
    return hit.group(1) if hit else None


def shared_keys(stream):
    """{kind: {value: {file: [line, ...]}}} for values only one file may use."""
    found = {}
    marks = [(m.start(), m.group(1)) for m in MARKER.finditer(stream)]
    for n, (start, name) in enumerate(marks):
        end = marks[n + 1][0] if n + 1 < len(marks) else len(stream)
        body = strip_comments(stream[start:end])

        def note(kind, value, line):
            found.setdefault(kind, {}).setdefault(value, {}) \
                 .setdefault(name, []).append(line)

        for m in INSERT.finditer(body):
            if m.group(1).lower() != PAIR_TABLE:
                continue
            cols = [c.strip().lower() for c in m.group(2).split(",")]
            if "device_id" not in cols or "message_id" not in cols:
                continue
            stmt_end = body.find(";", m.end())
            stmt = body[m.start():stmt_end if stmt_end != -1 else len(body)]
            if re.search(r"\bon\s+conflict\b", stmt, re.I):
                continue
            di, mi = cols.index("device_id"), cols.index("message_id")
            ri = cols.index("parsed_reference") if "parsed_reference" in cols else None
            for tup in tuples_after(body, m.end()):
                parts = elements(tup)
                if max(di, mi) >= len(parts):
                    continue
                device, message = literals_of(parts[di]), literals_of(parts[mi])
                if device is None or message is None:
                    continue
                line = body[:m.start()].count("\n") + 1
                note("retry key", "(%s, %s)" % (device, message), line)
                if ri is not None and ri < len(parts):
                    ref = literals_of(parts[ri])
                    if ref and DIGITS.match(ref):
                        note("transfer reference", ref, line)

        for m in SUBMIT.finditer(body):
            close = body.find(")", m.end())
            args = body[m.end():close if close != -1 else len(body)]
            parts = elements(args)
            if len(parts) < 2:
                continue
            ref = literals_of(parts[1])
            if ref and DIGITS.match(ref):
                note("transfer reference", ref,
                     body[:m.start()].count("\n") + 1)
    return found


SETTINGS_WRITE = re.compile(
    r"update\s+settings\s+set\s+value\s*=\s*(.*?)\s*\bwhere\s+key\s*=\s*"
    r"'([a-z0-9_]+)'\s*;", re.I | re.S)
ROLE_LINE = re.compile(r"(set\s+role\s+([a-z_]+)\s*;|reset\s+role\s*;)", re.I)
DOLLAR = re.compile(r"\$([A-Za-z_]\w*)?\$.*?\$\1\$", re.S)
SETTINGS_SEED = re.compile(
    r"insert\s+into\s+settings\s*\(([^)]*)\)\s*values(.*?)(?:on\s+conflict[^;]*)?;",
    re.I | re.S)


def json_literal(v):
    v = v.strip()
    v = re.sub(r"::jsonb$", "", v).strip()
    return "null" if v.lower() == "null" else v


def shipped_settings(root):
    """{key: literal} the migrations ship, last seed in version order winning."""
    shipped = {}
    for path in sorted(glob.glob(os.path.join(root, "supabase", "migrations",
                                              "*.sql"))):
        src = strip_comments(open(path).read())
        for m in SETTINGS_SEED.finditer(src):
            cols = [c.strip().lower() for c in m.group(1).split(",")]
            if "key" not in cols or "value" not in cols:
                continue
            ki, vi = cols.index("key"), cols.index("value")
            for tup in re.finditer(r"\(([^()]*(?:\([^()]*\)[^()]*)*)\)",
                                   m.group(2)):
                parts = [p.strip() for p in re.split(r",(?![^()]*\))",
                                                     tup.group(1))]
                if len(parts) <= max(ki, vi):
                    continue
                key = parts[ki].strip("'")
                if re.match(r"^[a-z0-9_]+$", key):
                    shipped[key] = json_literal(parts[vi])
    return shipped


def settings_findings(stream, shipped):
    """([(file, line, role, statement)], [(file, key, found, shipped)])."""
    as_user, not_restored = [], []
    marks = [(m.start(), m.group(1)) for m in MARKER.finditer(stream)]
    for n, (start, name) in enumerate(marks):
        end = marks[n + 1][0] if n + 1 < len(marks) else len(stream)
        body = DOLLAR.sub(" ", strip_comments(stream[start:end]))
        role, last = "owner", {}
        events = [(m.start(), "role", m) for m in ROLE_LINE.finditer(body)]
        events += [(m.start(), "write", m) for m in SETTINGS_WRITE.finditer(body)]
        for _, kind, m in sorted(events, key=lambda e: e[0]):
            line = body[:m.start()].count("\n") + 1
            if kind == "role":
                role = (m.group(2) or "owner").lower()
                continue
            value, key = json_literal(m.group(1)), m.group(2)
            if value.lower() == "value":
                # set value = value changes nothing: 0200's own subject, not a
                # write to answer for
                continue
            last[key] = value
            if role != "owner":
                as_user.append((name, line, role,
                                re.sub(r"\s+", " ", m.group(0))[:90]))
        for key, value in sorted(last.items()):
            shipped_value = shipped.get(key)
            if shipped_value is not None and value != shipped_value:
                not_restored.append((name, key, value, shipped_value))
    return as_user, not_restored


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
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    as_user, not_restored = settings_findings(stream, shipped_settings(root))
    shared = {kind: {v: f for v, f in values.items() if len(f) > 1}
              for kind, values in shared_keys(stream).items()}
    shared = {k: v for k, v in shared.items() if v}
    if not bad and not shared and not as_user and not not_restored:
        print("ok: every fixed row id is claimed by one file (%d ids, %d tables), "
              "no retry key or transfer reference is shared, and every settings "
              "write is the owner's and puts the key back"
              % (len(found), len({t for t, _ in found})))
        return 0
    for (table, ident), files in sorted(bad.items()):
        where = ", ".join("%s:%s" % (f, ",".join(str(l) for l in sorted(ls)))
                          for f, ls in sorted(files.items()))
        print("FAIL: %s %s is inserted by more than one test file: %s"
              % (table, ident, where))
    for kind, values in sorted(shared.items()):
        for value, files in sorted(values.items()):
            where = ", ".join("%s:%s" % (f, ",".join(str(l) for l in sorted(ls)))
                              for f, ls in sorted(files.items()))
            print("FAIL: the %s %s is used by more than one test file: %s"
                  % (kind, value, where))
    if bad:
        print("FAIL: %d id(s) claimed by more than one file; the stream is one "
              "transaction, so the first file's row is still there for the "
              "second" % len(bad))
    for name, line, role, stmt in as_user:
        print("FAIL: %s:%s writes settings as %s, which cannot write it: %s"
              % (name, line, role, stmt))
    for name, key, value, shipped_value in not_restored:
        print("FAIL: %s leaves %s at %s; the migrations ship %s and the next "
              "file reads what this one leaves" % (name, key, value,
                                                   shipped_value))
    if shared:
        print("FAIL: %d value(s) two files may not share; the stream is one "
              "transaction, so the first file's row or claim is still there for "
              "the second" % sum(len(v) for v in shared.values()))
    if as_user or not_restored:
        print("FAIL: %d settings write(s) as a role that cannot make it, %d key(s) "
              "left off their shipped value" % (len(as_user), len(not_restored)))
    return 1


if __name__ == "__main__":
    sys.exit(main())
