#!/usr/bin/env python3
"""Put a signed-in session into the app's own stored preferences.

The customer app's only ways in are Google, Apple and "explore as guest", and
every cart entry sends a guest to sign-in. An emulator has no Google account,
so without a session the walk can reach a shop's menu and never the checkout.
This writes the session the app would have written itself, in the place and the
shape supabase_flutter reads it back from, so the release APK starts signed in
exactly as it starts signed in for a customer who signed in yesterday.

The key is supabase_flutter's own: `sb-<first label of the project host>-
auth-token` (2.18.3, lib/src/supabase.dart), and the value is
`jsonEncode(session.toJson())`, which is the token response GoTrue returns
(lib/src/supabase_auth.dart). Flutter's shared_preferences stores it in
FlutterSharedPreferences.xml under `flutter.` + that key.

Usage:
  walk_session.py --prefs IN.xml --out OUT.xml --key KEY --session FILE.json
  walk_session.py --key-for https://ref.supabase.co      (prints the key)
"""
import argparse
import json
import sys
import xml.etree.ElementTree as ET
from urllib.parse import urlparse


def key_for(url):
    host = urlparse(url).hostname or ''
    return f'sb-{host.split(".")[0]}-auth-token'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--prefs')
    parser.add_argument('--out')
    parser.add_argument('--key')
    parser.add_argument('--session')
    parser.add_argument('--key-for')
    args = parser.parse_args()

    if args.key_for:
        print(key_for(args.key_for))
        return 0

    if not (args.prefs and args.out and args.key and args.session):
        raise SystemExit('--prefs, --out, --key and --session are all needed')

    with open(args.session, encoding='utf-8') as handle:
        session = json.load(handle)
    for field in ('access_token', 'refresh_token', 'user'):
        if not session.get(field):
            raise SystemExit(f'the token response has no {field}: nothing to store')
    # Session.fromJson reads an absolute expiry. GoTrue sends expires_at, but a
    # response that only carried expires_in would restore as an expired session
    # and then refresh on the first read, which is a silent extra round trip
    # rather than a failure; make the instant explicit instead.
    if 'expires_at' not in session and session.get('expires_in'):
        import time
        session['expires_at'] = int(time.time()) + int(session['expires_in'])

    tree = ET.parse(args.prefs)
    root = tree.getroot()
    stored_key = f'flutter.{args.key}'
    value = json.dumps(session, separators=(',', ':'))

    replaced = False
    for child in root:
        if child.get('name') == stored_key:
            child.tag = 'string'
            child.text = value
            for attribute in list(child.attrib):
                if attribute != 'name':
                    del child.attrib[attribute]
            replaced = True
            break
    if not replaced:
        node = ET.SubElement(root, 'string', {'name': stored_key})
        node.text = value

    tree.write(args.out, encoding='utf-8', xml_declaration=True)
    print(f'stored {args.key} in {args.out} ({len(value)} bytes)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
