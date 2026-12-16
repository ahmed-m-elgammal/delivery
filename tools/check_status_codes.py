#!/usr/bin/env python3
"""Every order status the system can produce is handled by a screen, and every
status a screen names exists.

Two directions, because each catches a different bug:

1. Every code seeded in status_steps has a name a screen shows - the web's
   `admin.orders.step.<camel>` label in English and Arabic, and a case in the
   app's step label switch. A code with neither is a step the product can reach
   and no screen can read: the admin sees a raw snake_case code, or a blank.

2. Every code a screen names exists in the namespace that owns it: a step
   label must be seeded in status_steps, and a refusal reason label must be
   seeded in refusal_reasons with both languages. A code in neither still
   fails, so a label cannot be excused by belonging to nothing. And every value
   the database compares a derived status against is one the database can
   produce. A name nothing can produce is dead handling - and in the admin's
   figures it is worse than dead, because a bucket that never fills reads as
   "zero" rather than as "not measured".

   The two namespaces are checked separately because they are separate: 0212
   seeds refusal_reasons beside status_steps, and a reason is not a status. A
   reason checked against status_steps would be red forever, and one excused
   from both would be a label nobody verified.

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
    # Empty on purpose. 'refused' was here from Dec 16 with the note that
    # derive_order_status could not return it, so a refusal and a cancellation
    # both read as "lost". 0212 seeds it as a real step with kind 'cancel',
    # which is the value derive_order_status already understands, so the entry
    # has done its job and this file's own rule takes it off the list. Whether
    # every admin figure now surfaces it is a question for the database tests
    # (0213, 0214), not for a name check.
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


def refusal_reason_codes() -> dict[str, set[str]]:
    """code -> the languages its name carries, from insert into refusal_reasons."""
    reasons: dict[str, set[str]] = {}
    for path in sorted((ROOT / 'supabase/migrations').glob('*.sql')):
        text = path.read_text(encoding='utf-8', errors='ignore')
        for stmt in re.finditer(r'insert\s+into\s+refusal_reasons[^;]*;', text, re.I | re.S):
            for m in re.finditer(
                    r"\(\s*'([a-z_]+)'\s*,\s*'((?:[^'\\]|\\.)*)'", stmt.group(0)):
                reasons.setdefault(m.group(1), set()).update(
                    re.findall(r'"(ar|en)"\s*:', m.group(2)))
    return reasons


def i18n_texts() -> tuple[str, str]:
    en = ''.join(p.read_text(encoding='utf-8', errors='ignore')
                 for p in (ROOT / 'web/src/i18n').glob('en-*.ts'))
    ar = ''.join(p.read_text(encoding='utf-8', errors='ignore')
                 for p in (ROOT / 'web/src/i18n').glob('ar-*.ts'))
    return en, ar


def app_named() -> tuple[set[str], set[str]]:
    """The app's explicit codes, split by the namespace each one belongs to.

    An arm whose body draws a refusalReason* label names a refusal reason; any
    other arm names a step. The split is by the label the arm draws, not by the
    function it sits in, because one file holds both switches.
    """
    path = ROOT / APP_LABEL_FILE
    if not path.exists():
        return set(), set()
    text = path.read_text(encoding='utf-8', errors='ignore')
    steps: set[str] = set()
    reasons: set[str] = set()
    for arm in re.finditer(
            r"((?:'[a-z_]+'\s*\|\|\s*)*'[a-z_]+')\s*=>([^;]*?)(?=\n\s*(?:'[a-z_]|_\s*=>|\}))",
            text, re.S):
        codes = set(re.findall(r"'([a-z_]+)'", arm.group(1)))
        (reasons if 'refusalReason' in arm.group(2) else steps).update(codes)
    return steps, reasons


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
    reasons = refusal_reason_codes()
    web = web_label_keys()
    app, app_reasons = app_named()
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
            problems.append(
                f'{APP_LABEL_FILE} names {code} as a step, which status_steps does not seed')
    for code in sorted(app_reasons):
        if code not in reasons:
            problems.append(
                f'{APP_LABEL_FILE} names {code} as a refusal reason, '
                'which refusal_reasons does not seed')
        elif reasons[code] != {'ar', 'en'}:
            missing = ' and '.join(sorted({'ar', 'en'} - reasons[code]))
            problems.append(
                f'refusal_reasons seeds {code} without {missing} - a reason is shown in '
                'both languages or in neither')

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
          f'{len(reasons)} refusal reasons, each named by the app in both languages; '
          f'{len(DERIVED_ONLY)} derived value(s) recorded')
    for value, reason in sorted(DERIVED_ONLY.items()):
        print(f'  {value}: {reason}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
