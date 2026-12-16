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
    'scheduled_order_lead_min': 'finding 4: scheduled orders are not built',
    'scheduled_order_max_days': 'finding 4: scheduled orders are not built',
    'scheduled_order_slot_min': 'finding 4: scheduled orders are not built',
    'scheduled_order_cutoff_min': 'finding 4: scheduled orders are not built',
}

# Unread keys that are a finding of their own, reported rather than silenced.
# The check prints them every run so they stay visible; an entry comes off the
# list when the key is built or dropped.
UNREAD_AND_REPORTED = {
    'service_area_governorate': 'seeded and listed in public_settings_keys(), read by nothing: the city is shown, the governorate is not (reported Dec 16)',
}

SEED_FILES = ('supabase/migrations/',)
# where a read can happen
READ_ROOTS = ('supabase/migrations/', 'web/src/', 'packages/', 'workers/')
WRITE_LINE = re.compile(r'\b(insert\s+into\s+settings|update\s+settings|setting_rules)\b', re.I)


def tracked() -> list[Path]:
    files = []
    for root in ('supabase/migrations', 'web/src', 'packages', 'workers'):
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
    """key -> the file that seeds it, from `insert into settings (...) values ('key', ...)`."""
    keys: dict[str, str] = {}
    insert = re.compile(r'insert\s+into\s+settings\s*\([^)]*\)\s*values', re.I)
    pair = re.compile(r"\(\s*'([a-z0-9_]+)'\s*,")
    for path in files:
        rel = str(path.relative_to(ROOT))
        if not rel.startswith(SEED_FILES):
            continue
        text = path.read_text(encoding='utf-8', errors='ignore')
        for match in insert.finditer(text):
            # the values list runs to the statement's semicolon
            tail = text[match.end():]
            statement = tail.split(';', 1)[0]
            for key in pair.findall(statement):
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
