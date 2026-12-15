#!/usr/bin/env python3
"""The server's answers and the app's fixtures must name the same fields.

The Flutter contract tests parse recorded bodies of `rider_pool`, `rider_claim`,
`rider_orders`, `rider_card_json`, `rider_drop_order` and `quote_cart`. A
recorded body only catches drift when someone re-records it, so a column
renamed in a migration could still leave the Dart job green. This check closes
that gap without a database: it reads the keys each function builds in
supabase/migrations (the last definition of it, which is the one that runs) and
compares them with the keys in the fixtures the tests parse.

Run from the repo root. Exits 1 and names every differing fixture, both the
fields the migration no longer builds and the fields it builds that the fixture
does not carry.
"""

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIGRATIONS = os.path.join(ROOT, 'supabase', 'migrations')

# (fixture file, const name, [(path in the fixture, function that builds it)])
SPECS = [
    (
        'packages/rider/test/support/rider_wire_payloads.dart',
        'riderPoolPayload',
        [('$', 'rider_pool'), ('orders[]', 'rider_pool_card_json')],
    ),
    (
        'packages/rider/test/support/rider_wire_payloads.dart',
        'riderClaimPayload',
        [('$', 'rider_claim'), ('parts[]', 'rider_card_json')],
    ),
    (
        'packages/rider/test/support/rider_wire_payloads.dart',
        'riderOrdersPayload',
        [('$', 'rider_orders'), ('orders[]', 'rider_card_json')],
    ),
    (
        'packages/rider/test/support/rider_wire_payloads.dart',
        'riderOrdersTwoStepsPayload',
        [('$', 'rider_orders'), ('orders[]', 'rider_card_json')],
    ),
    (
        'packages/rider/test/support/rider_wire_payloads.dart',
        'riderActionPayload',
        [('$', 'rider_card_json')],
    ),
    (
        'packages/rider/test/support/rider_wire_payloads.dart',
        'riderDropPayload',
        [('$', 'rider_drop_order')],
    ),
    (
        'packages/orders/test/support/orders_wire_payloads.dart',
        'quoteCartPayload',
        [('$', 'quote_cart')],
    ),
    (
        'packages/rider/test/support/rider_wire_payloads.dart',
        'riderShiftPayload',
        [('$', 'rider_shift_summary')],
    ),
    (
        'packages/cart/test/support/cart_quote_payload.dart',
        'cartQuotePayload',
        [('$', 'quote_cart')],
    ),
]


def version_key(name):
    numbers = re.match(r'^(\d+)', name)
    return (int(numbers.group(1)) if numbers else 0, name)


def migration_sources():
    names = sorted(
        (n for n in os.listdir(MIGRATIONS) if n.endswith('.sql')),
        key=version_key,
    )
    return [(n, open(os.path.join(MIGRATIONS, n), encoding='utf-8').read()) for n in names]


def function_body(sources, name):
    """The body of the last `create or replace function <name>(` in the tree."""
    pattern = re.compile(
        r'create\s+or\s+replace\s+function\s+' + re.escape(name) + r'\s*\(',
        re.IGNORECASE,
    )
    found = None
    for filename, text in sources:
        for match in pattern.finditer(text):
            found = (filename, text, match.start())
    if found is None:
        return None, None
    filename, text, start = found
    end = re.search(r'\n\s*\$(?:function)?\$;', text[start:])
    if end is None:
        raise SystemExit(f'{filename}: cannot find the end of {name}()')
    return filename, text[start:start + end.start()]


def strip_comments(text):
    """Drop SQL comments, keeping string literals, so apostrophes cannot fool us."""
    out, index, quote = [], 0, None
    while index < len(text):
        char = text[index]
        if quote:
            out.append(char)
            if char == quote:
                quote = None
            index += 1
            continue
        if char == "'":
            quote = char
            out.append(char)
            index += 1
            continue
        if text.startswith('--', index):
            newline = text.find('\n', index)
            index = len(text) if newline < 0 else newline
            continue
        if text.startswith('/*', index):
            close = text.find('*/', index + 2)
            index = len(text) if close < 0 else close + 2
            continue
        out.append(char)
        index += 1
    return ''.join(out)


def split_top_level(text):
    """Split on commas that are not inside parentheses or string literals."""
    parts, depth, quote, current = [], 0, None, []
    for char in text:
        if quote:
            current.append(char)
            if char == quote:
                quote = None
            continue
        if char == "'":
            quote = char
            current.append(char)
            continue
        if char == '(':
            depth += 1
        elif char == ')':
            depth -= 1
        if char == ',' and depth == 0:
            parts.append(''.join(current))
            current = []
            continue
        current.append(char)
    if current:
        parts.append(''.join(current))
    return parts


def call_span(text, start):
    """(start, end) of the call whose '(' is at or after `start`."""
    open_paren = text.index('(', start)
    depth, quote, index = 0, None, open_paren
    while index < len(text):
        char = text[index]
        if quote:
            if char == quote:
                quote = None
        elif char == "'":
            quote = char
        elif char == '(':
            depth += 1
        elif char == ')':
            depth -= 1
            if depth == 0:
                return start, index + 1
        index += 1
    raise SystemExit('unbalanced parentheses in a jsonb_build_object call')


def built_keys(body, name):
    """The fields a function returns, read from its returned jsonb_build_object.

    A plpgsql function may build objects on the way (an audit row, a fee leg)
    and a card may nest an object inside its own (a line, a pin). Only the last
    object that is not itself inside another object is the answer.
    """
    text = strip_comments(body)
    spans = []
    for call in re.finditer(r'jsonb_build_object\s*\(', text, re.IGNORECASE):
        span = call_span(text, call.start())
        if any(outer[0] <= span[0] and span[1] <= outer[1] for outer in spans):
            continue
        spans.append(span)
    if not spans:
        raise SystemExit(
            f'{name}(): no jsonb_build_object in the function, so this check '
            'cannot read its fields. Teach tools/check_client_fixtures.py the '
            'shape it returns instead of leaving it unchecked.'
        )
    start, end = spans[-1]
    inside = text[text.index('(', start) + 1:end - 1]
    keys = set()
    for part in split_top_level(inside):
        match = re.match(r"\s*'([A-Za-z0-9_]+)'\s*$", part)
        if match:
            keys.add(match.group(1))
    if not keys:
        raise SystemExit(f'{name}(): could not read any field names')
    return keys


def fixture_payload(path, const):
    full = os.path.join(ROOT, path)
    if not os.path.exists(full):
        raise SystemExit(
            f'{path}: the recorded fixture file is missing. This check compares '
            'those fixtures with the migrations, so it cannot run without them.'
        )
    text = open(full, encoding='utf-8').read()
    match = re.search(
        r"const String " + re.escape(const) + r"\s*=\s*r'''(.+?)''';",
        text,
        re.DOTALL,
    )
    if match is None:
        raise SystemExit(f'{path}: no const String {const} = r\'\'\'...\'\'\';')
    return json.loads(match.group(1))


def at_path(payload, path):
    """The objects a fixture path names: `$`, `orders[]`, `a.b[]`."""
    if path == '$':
        return [payload]
    if not path.endswith('[]'):
        raise SystemExit(f'unsupported fixture path {path}')
    objects = [payload]
    for step in path[:-2].split('.'):
        objects = [o[step] for o in objects if isinstance(o, dict) and step in o]
    return [item for group in objects for item in (group if isinstance(group, list) else [group])]


def main():
    sources = migration_sources()
    bodies = {}
    problems = []
    checked = 0

    for path, const, targets in SPECS:
        payload = fixture_payload(path, const)
        for where, function in targets:
            if function not in bodies:
                filename, body = function_body(sources, function)
                if body is None:
                    raise SystemExit(
                        f'{function}() is not defined in supabase/migrations, but '
                        f'{path} pins its answer. A renamed function breaks the app: '
                        'fix the client and the fixture together.'
                    )
                bodies[function] = built_keys(body, function)
            built = bodies[function]
            for index, obj in enumerate(at_path(payload, where)):
                if not isinstance(obj, dict):
                    continue
                checked += 1
                have = set(obj)
                missing = sorted(built - have)
                extra = sorted(have - built)
                if missing or extra:
                    label = f'{const}{where if where == "$" else f"[{index}]"}'
                    detail = []
                    if missing:
                        detail.append(
                            f'the migration builds {", ".join(missing)} but the '
                            'fixture does not carry it'
                        )
                    if extra:
                        detail.append(
                            f'the fixture carries {", ".join(extra)} but '
                            f'{function}() does not build it'
                        )
                    problems.append(
                        f'{path}: {label} does not match {function}() '
                        f'({"; ".join(detail)})'
                    )

    if problems:
        print('client fixtures no longer match the migrations:')
        for problem in problems:
            print('  ' + problem)
        print(
            '\nRe-record the payloads from a database with every migration '
            'applied, or fix the migration if the rename was a mistake.'
        )
        return 1

    print(f'client fixtures match the migrations ({checked} objects checked)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
