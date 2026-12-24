#!/usr/bin/env python3
"""Rebuild the cleaned product library from the Fast App catalog zip.

Usage:
    python3 run_library.py --zip /path/catalog.zip --work ./work --out ./out

Steps, in order:
  1. read the zip's file listing -> work/img_sizes.tsv (photo size per image, used to
     spot missing, placeholder and near-empty photos without unpacking the photos)
  2. unpack only catalog.csv, catalog.json and stores_catalog/ into work/x/
  3. shops.py        -> work/shops_classified.json   (one shop type per shop)
  4. rows.py         -> work/rows_all.tsv            (one row per item in the kept shops)
  5. build_products.py -> out/products.csv, out/sections.csv, out/english_fixes.csv

Nothing is written outside --work and --out. No database, no network.
"""
import argparse, os, subprocess, sys, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--zip', required=True, help='path to catalog.zip')
    ap.add_argument('--work', default=os.path.join(os.getcwd(), 'work'))
    ap.add_argument('--out', default=os.path.join(os.getcwd(), 'out'))
    a = ap.parse_args()

    work = os.path.abspath(a.work)
    out = os.path.abspath(a.out)
    data = os.path.join(work, 'x')
    os.makedirs(work, exist_ok=True)
    os.makedirs(out, exist_ok=True)
    os.makedirs(data, exist_ok=True)

    # 1. photo sizes straight from the zip index (no extraction needed)
    print('[1/5] reading photo sizes from the zip index')
    sizes_path = os.path.join(work, 'img_sizes.tsv')
    n = 0
    with zipfile.ZipFile(a.zip) as z, open(sizes_path, 'w') as f:
        for info in z.infolist():
            name = info.filename
            if name.startswith('images_optimized/') and not name.endswith('/'):
                f.write('%s\t%d\n' % (os.path.basename(name), info.file_size))
                n += 1
    print('      %d photos indexed' % n)

    # 2. unpack only what the cleaning needs
    print('[2/5] unpacking catalog.csv, catalog.json, stores_catalog/')
    members = [m for m in zipfile.ZipFile(a.zip).namelist()
               if m in ('catalog.csv', 'catalog.json') or m.startswith('stores_catalog/')]
    with zipfile.ZipFile(a.zip) as z:
        z.extractall(data, members=members)
    print('      %d entries' % len(members))

    env = dict(os.environ, LIB_DATA=data, LIB_WORK=work, LIB_OUT=out)

    for step, script in ((3, 'shops.py'), (4, 'rows.py'), (5, 'build_products.py')):
        print('[%d/5] %s' % (step, script))
        r = subprocess.run([sys.executable, os.path.join(HERE, script)], env=env)
        if r.returncode != 0:
            sys.exit('failed: %s' % script)

    print('done. outputs in', out)


if __name__ == '__main__':
    main()
