#!/usr/bin/env python3
"""Every settings key is read by something.

A key that is seeded, validated and saved but read by no function is a control
the dashboard offers and the product ignores: the admin sets it, the screen says
it is saved, and nothing changes. Finding 4 was four of those plus three more.

Reads are looked for as a string literal anywhere the product can act on one -
a SQL function body, the web app, the customer and rider apps, the workers. A
line that writes the key (an insert or an update on settings) does not count:
that is the control being set, not used.

Known-not-live keys live in NOT_LIVE with the reason, so the check stays honest:
each entry is a promise someone made on purpose, not a check that was muted.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Keys the screen marks as not live, so nothing reads them yet. Each one must
# come off this list when it is built; the check fails on a key here that has
# gained a reader, so the list cannot quietly outlive its reason.
NOT_LIVE = {
    'unavailable_item_cancel_min': 'finding 4: the unavailable-item auto-cancel is not built',
    'pickup_hold_min': 'finding 4: nothing holds a pickup order yet',
    'eta_speed_kmh': 'finding 4: the ETA model does not use rider speed yet',
    'scheduled_min_lead_min': 'finding 4: scheduled orders are not built',
    'scheduled_dispatch_lead_min': 'finding 4: scheduled orders are not built',
    'scheduled_free_cancel_before_min': 'finding 4: scheduled orders are not built',
    'scheduled_vendor_release_min': 'finding 4: scheduled orders are not built',
}

# Naming a key is not reading it. The settings screen defines every key it shows
# and carries a label and a hint for each, so counting those as reads made the
# check pass on the definition of the very thing it polices - the same failure as
# a fixture that seeds the row it then asserts on.
NOT_A_READ = ('web/src/features/settings/', 'web/src/i18n/')

# Unread keys that are a finding of their own, reported rather than silenced.
# The check prints them every run so they stay visible; an entry comes off the
# list when the key is built or dropped.
UNREAD_AND_REPORTED = {
    'service_area_governorate': 'seeded and listed in public_settings_keys(), read by nothing: the city is shown, the governorate is not (reported Dec 16)',
}

SEED_FILES = ('supabase/migrations/',)
# where a read can happen
READ_ROOTS = ('supabase/migrations/', 'web/src/', 'packages/', 'workers/', 'app/')
WRITE_LINE = re.compile(r'\b(insert\s+into\s+settings|update\s+settings|setting_rules)\b', re.I)


def tracked() -> list[Path]:
    files = []
    for root in ('supabase/migrations', 'web/src', 'packages', 'workers', 'app'):
        base = ROOT / root
        if not base.exists():
            continue
        for path in base.rglob('*'):
            if path.is_file() and path.suffix in ('.sql', '.ts', '.tsx', '.dart', '.mjs', '.js'):
                if 'node_modules' in path.parts or '.dart_tool' in path.parts:
                    continue
                files.append(path)
    return files


def seeded_keys(files: list[Path]) -> dict[str, str]:
    """key -> the file that defines it, from the settings seed and setting_rules.

    Both are sources: a key with a seeded value and no rule is not editable, and a
    key with a rule and no value is a control the screen shows as not set. The pairs
    are read from the whole file rather than one statement at a time, because a
    description string can carry the semicolon that would end the statement early.
    """
    keys: dict[str, str] = {}
    value_pair = re.compile(r"\(\s*'([a-z0-9_]+)'\s*,\s*'")
    rule_pair = re.compile(
        r"\(\s*'([a-z0-9_]+)'\s*,\s*'(?:int|number|bool|choice|phone|piasters|text)'")
    for path in files:
        rel = str(path.relative_to(ROOT))
        if not rel.startswith(SEED_FILES):
            continue
        text = path.read_text(encoding='utf-8', errors='ignore')
        if re.search(r'insert\s+into\s+settings\b', text, re.I):
            for key in value_pair.findall(text):
                # a settings key is snake_case: this drops a value pair such as
                # ('bool', 'on') that only looks like one
                if '_' in key:
                    keys.setdefault(key, rel)
        if re.search(r'insert\s+into\s+setting_rules\b', text, re.I):
            for key in rule_pair.findall(text):
                if '_' in key:
                    keys.setdefault(key, rel)
    return keys


def read_anywhere(files: list[Path], key: str) -> str | None:
    literal = re.compile(r"""['"]%s['"]""" % re.escape(key))
    # In SQL a read is a lookup by key: `where key = '<key>'`, or a helper that
    # takes the key. A seed tuple `('<key>', ...)` and a validation list are not
    # reads, and neither is a write.
    sql_read = re.compile(r"""key\s*=\s*'%s'|\('\s*%s\s*'\)""" % (re.escape(key), re.escape(key)))
    for path in files:
        rel = str(path.relative_to(ROOT))
        if not rel.startswith(READ_ROOTS):
            continue
        if any(rel.startswith(prefix) for prefix in NOT_A_READ):
            continue
        text = path.read_text(encoding='utf-8', errors='ignore')
        if key not in text:
            continue
        is_sql = path.suffix == '.sql'
        for line in text.splitlines():
            if not literal.search(line):
                continue
            if WRITE_LINE.search(line):
                continue
            if is_sql and not sql_read.search(line):
                continue
            return f'{rel}: {line.strip()[:110]}'
    return None


def main() -> int:
    files = tracked()
    keys = seeded_keys(files)
    if not keys:
        print('check_settings_read: no settings keys found - the seed pattern moved')
        return 1

    unread = []
    for key, seed_file in sorted(keys.items()):
        where = read_anywhere(files, key)
        if where is not None:
            if key in NOT_LIVE:
                print(f'check_settings_read: {key} is on NOT_LIVE but something reads it ({where})')
                print('  take it off the list: a key with a reader is not waiting to be built')
                return 1
            continue
        if key in NOT_LIVE:
            continue
        if key in UNREAD_AND_REPORTED:
            print(f'check_settings_read: {key} is unread and already reported: {UNREAD_AND_REPORTED[key]}')
            continue
        unread.append((key, seed_file))

    if unread:
        print('check_settings_read: these settings are saved and never read:')
        for key, seed_file in unread:
            print(f'  {key}  (seeded in {seed_file})')
        print('')
        print('Either build what reads it, or mark it not live on the screen and add it')
        print('to NOT_LIVE in this file with the reason, so the next reader knows.')
        return 1

    print(f'check_settings_read: {len(keys)} keys, every one read or marked not live')
    return 0


if __name__ == '__main__':
    sys.exit(main())
