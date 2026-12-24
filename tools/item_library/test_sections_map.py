#!/usr/bin/env python3
"""The section rules that a whole shelf depends on.

The bug this pins: `لبان` (chewing gum) sat inside `البان` and `ألبان` (dairy),
so milk, yogurt and cheese landed on Candy & sweets and dairy scored nothing.
RULES.md says a keyword of four characters or fewer has to be a word of its own;
the code said three. This checks the rule and the shelves that depend on it, and
it is run before the cleaning in the import workflow, so a keyword edit that
reopens the hole fails the run instead of the vendor.

    python3 tools/item_library/test_sections_map.py
"""
import sys

from sections_map import match_section, norm_ar

FAILED = []


def is_section(name, expected, note=''):
    got = match_section(name, '')
    ok = got == expected
    print(('ok   ' if ok else 'FAIL ') + f'{name!r} -> {got} (wanted {expected}) {note}')
    if not ok:
        FAILED.append(name)


def not_section(name, unwanted, note=''):
    got = match_section(name, '')
    ok = got != unwanted
    print(('ok   ' if ok else 'FAIL ') + f'{name!r} -> {got} (must not be {unwanted}) {note}')
    if not ok:
        FAILED.append(name)


def main():
    # dairy is dairy: the gum keyword must not reach inside the dairy words
    not_section('منتجات الألبان', 'candy')
    not_section('ألبان', 'candy')
    not_section('البان', 'candy')
    not_section('حليب والبان', 'candy')
    not_section('جبن والبان', 'candy')
    is_section('منتجات الألبان', 'dairy_milk')
    is_section('ألبان', 'dairy_milk')
    is_section('لبن رايب 1 لتر', 'dairy_milk', 'the row that came out as candy')

    # and the gum shelf keeps its own word
    is_section('لبان', 'candy')

    # a short keyword with the article on it is the same word
    is_section('البيض', 'eggs')
    is_section('العسل', 'honey')
    is_section('بيض', 'eggs')

    # the shelves that were already right stay right
    is_section('أجبان', 'cheese')
    is_section('حلويات وسكاكر', 'candy')
    is_section('مياه ومشروبات غازية', 'water_soft')
    is_section('شاي', 'tea')

    # normalisation is what the whole map is built on
    assert norm_ar('ألبان') == norm_ar('البان'), 'alef variants fold to one word'
    assert norm_ar('جبنة') == norm_ar('جبنه'), 'ta marbuta folds to ha'

    if FAILED:
        print(f'\n{len(FAILED)} section(s) wrong: {", ".join(FAILED)}')
        return 1
    print('\nall section rules hold')
    return 0


if __name__ == '__main__':
    sys.exit(main())
