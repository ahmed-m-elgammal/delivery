#!/usr/bin/env python3
"""Unpack only the photos the products actually name.

The catalog zip holds 84,886 webp files and the library uses 56,888 of them.
Extracting all of them costs minutes and about 0.4 GB on the runner for files
nothing will read, so this takes the list from products.csv and unpacks exactly
that set, then fails if any named photo is missing from the zip - a photo the
library points at and the bucket never receives is a broken picture on a card.

    python3 tools/item_library/extract_photos.py --zip catalog.zip \
        --products out/products.csv --out /tmp/photos
"""
import argparse
import csv
import os
import sys
import zipfile


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--zip', required=True)
    ap.add_argument('--products', required=True)
    ap.add_argument('--out', required=True)
    a = ap.parse_args()

    with open(a.products, encoding='utf-8') as f:
        names = {row['photo_file'] for row in csv.DictReader(f) if row.get('photo_file')}

    os.makedirs(a.out, exist_ok=True)
    written = 0
    missing = []
    with zipfile.ZipFile(a.zip) as z:
        present = set(z.namelist())
        for name in sorted(names):
            member = 'images_optimized/' + name
            if member not in present:
                missing.append(name)
                continue
            with z.open(member) as src, open(os.path.join(a.out, name), 'wb') as dst:
                dst.write(src.read())
            written += 1

    print(f'photos named by the products: {len(names)}')
    print(f'extracted: {written}')
    print(f'missing from the zip: {len(missing)}')
    if missing:
        print('first missing: ' + ', '.join(missing[:10]))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
