#!/usr/bin/env python3
"""Every order status the system can produce is handled by a screen, and every
status a screen names exists.

Two directions, because each catches a different bug:

1. Every code seeded in status_steps has a name a screen shows - the web's
   `admin.orders.step.<camel>` label in English and Arabic, and a case in the
   app's step label switch. A code with neither is a step the product can reach
   and no screen can read: the admin sees a raw snake_case code, or a blank.

2. Every code a screen names exists in status_steps, and every value the
   database compares a derived status against is one the database can produce.
   A name nothing can produce is dead handling - and in the admin's figures it
   is worse than dead, because a bucket that never fills reads as "zero" rather
   than as "not measured".

Generic handling is recorded once in GENERIC with the reason, so the check does
not have to guess about it. Both lists are self-cancelling: an entry fails the
build once the code gains a named handler or appears in status_steps, so neither
list can quietly outlive its reason.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Codes handled generically on purpose: a terminal step renders as stopped, a
# cancel or reject renders from the flow rather than from its own label. Each
# entry names the code and why no label is needed.
GENERIC = {
    # 'some_code': 'why a generic render is right for it',
}

# Values the database compares a derived status against but status_steps does not
# define, with the reason. An entry fails the build if the value ever becomes a
# real seeded code, so the list cannot hide a missing step.
DERIVED_ONLY = {
    # Not dead code: a refusal and a customer cancellation are different things,
    # one costs the vendor food and one does not. The fix belongs in
    # derive_order_status, which every admin figure and app screen reads, and it
    # must tell them apart by who wrote the terminal step - not by relabelling
    # every rejected step, which would call a vendor's rejection a refusal. It
    # gets its own change with its own tests (Ali, Dec 16).
    'refused': 'derive_order_status (0026) cannot return it, so 0063, 0066 and 0092 branch on a value that never arrives: a refusal and a cancellation are both "lost". Real intent, separate fix in derive_order_status - recorded Dec 16',
}

WEB_LABEL = 'admin.orders.step.{}'
APP_LABEL_FILE = 'packages/orders/lib/src/presentation/order_labels.dart'


def camel(code: str) -> str:
    return re.sub(r'_([a-z])', lambda m: m.group(1).upper(), code)


def seeded_codes() -> dict[str, str]:
    """code -> the migration that seeds it, from insert into status_steps."""
    codes: dict[str, str] = {}
    tuple_re = re.compile(r"\(\s*'[a-z_]+'\s*,\s*'([a-z_]+)'\s*,\s*\d+\s*,")
    for path in sorted((ROOT / 'supabase/migrations').glob('*.sql')):
        text = path.read_text(encoding='utf-8', errors='ignore')
        for stmt in re.finditer(r'insert\s+into\s+status_steps[^;]*;', text, re.I | re.S):
            for code in tuple_re.findall(stmt.group(0)):
                codes.setdefault(code, path.name)
    return codes


def i18n_texts() -> tuple[str, str]:
    en = ''.join(p.read_text(encoding='utf-8', errors='ignore')
                 for p in (ROOT / 'web/src/i18n').glob('en-*.ts'))
    ar = ''.join(p.read_text(encoding='utf-8', errors='ignore')
                 for p in (ROOT / 'web/src/i18n').glob('ar-*.ts'))
    return en, ar


def app_named_codes() -> set[str]:
    """Codes the app's step label switch names explicitly."""
    path = ROOT / APP_LABEL_FILE
    if not path.exists():
        return set()
    text = path.read_text(encoding='utf-8', errors='ignore')
    named = set()
    for arm in re.finditer(r"((?:'[a-z_]+'\s*\|\|\s*)*'[a-z_]+')\s*=>", text):
        named.update(re.findall(r"'([a-z_]+)'", arm.group(1)))
    return named


def web_label_keys() -> set[str]:
    """The camelCase step names the web has copy for."""
    en, ar = i18n_texts()
    keys = set()
    for key in re.findall(r"'(admin\.orders\.step\.[A-Za-z0-9_]+)'", en):
        if key in ar:
            keys.add(key.rsplit('.', 1)[1])
    return keys


def derived_status_values() -> dict[str, str]:
    """Values SQL compares a derived status against: value -> where."""
    found: dict[str, str] = {}
    pattern = re.compile(r"derived_status\s+(?:in\s*\(([^)]*)\)|=\s*'([a-z_]+)')", re.I)
    for path in sorted((ROOT / 'supabase/migrations').glob('*.sql')):
        text = path.read_text(encoding='utf-8', errors='ignore')
        for match in pattern.finditer(text):
            if match.group(1):
                for value in re.findall(r"'([a-z_]+)'", match.group(1)):
                    found.setdefault(value, path.name)
            elif match.group(2):
                found.setdefault(match.group(2), path.name)
    return found


def main() -> int:
    codes = seeded_codes()
    if not codes:
        print('check_status_codes: no status_steps seed found - the seed pattern moved')
        return 1
    web = web_label_keys()
    app = app_named_codes()
    problems: list[str] = []

    # 1. every seeded code has a name a screen shows
    for code, seed in sorted(codes.items()):
        if code in GENERIC:
            if code in web or code in app:
                problems.append(
                    f'{code} is on GENERIC but a screen now names it - take it off the list')
            continue
        if camel(code) not in web:
            problems.append(f'{code} (seeded in {seed}) has no web step label in both languages')
        if code not in app:
            problems.append(f'{code} (seeded in {seed}) has no case in {APP_LABEL_FILE}')

    # 2. every name a screen shows exists in status_steps
    for name in sorted(web):
        code = re.sub(r'(?<!^)(?=[A-Z])', '_', name).lower()
        if code not in codes:
            problems.append(f'web label {WEB_LABEL.format(name)} names {code}, which status_steps does not seed')
    for code in sorted(app):
        if code not in codes:
            problems.append(f'{APP_LABEL_FILE} names {code}, which status_steps does not seed')

    # 3. every derived status a query compares against is one the database can produce
    for value, where in sorted(derived_status_values().items()):
        if value in codes:
            if value in DERIVED_ONLY:
                problems.append(
                    f'{value} is on DERIVED_ONLY but status_steps now seeds it - take it off the list')
            continue
        if value in DERIVED_ONLY:
            continue
        problems.append(
            f'{where} compares a derived status to {value}, which status_steps does not seed and '
            'derive_order_status cannot return')

    if problems:
        print('check_status_codes: the order statuses and the screens disagree:')
        for problem in problems:
            print(f'  {problem}')
        print('')
        print('Either handle the status on a screen, or record it in GENERIC / DERIVED_ONLY')
        print('in this file with the reason.')
        return 1

    print(f'check_status_codes: {len(codes)} seeded codes, each named on a screen; '
          f'{len(DERIVED_ONLY)} derived value(s) recorded')
    for value, reason in sorted(DERIVED_ONLY.items()):
        print(f'  {value}: {reason}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
