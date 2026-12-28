#!/usr/bin/env python3
"""Read and tap the emulator's accessibility tree by the words on screen.

The device walk has to press the same controls a customer presses, and it has
to say which control it pressed. Coordinates alone cannot do that: the cart's
"Place order" button moves when the total wraps to a second line, and a tap on
the old pixel then hits nothing and reads as a broken checkout.

So every step names the words on the control, this reads the tree the way
TalkBack would, and it taps the middle of the node it matched. Flutter draws
its own pixels and publishes semantics only while an accessibility client is
connected; `uiautomator dump` is that client, which is why the dump is taken
before anything is looked up.

Usage:
  ui_node.py texts                 every text and content-desc on screen
  ui_node.py find   TEXT           the matching node's centre and bounds
  ui_node.py tap    TEXT           tap the centre of the matching node
  ui_node.py wait   TEXT [--timeout S] [--gone]
  ui_node.py dump   OUT            save the raw hierarchy for the artifact

Exit status is 0 when the thing was found (and tapped), 1 when it was not.
"""
import argparse
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

DUMP_PATH = '/sdcard/ui_dump.xml'


def adb(*args, capture=True):
    return subprocess.run(
        ['adb', *args],
        check=True,
        text=True,
        capture_output=capture,
    ).stdout


def dump_xml():
    """The hierarchy, with the dump retried once.

    The first dump on a freshly booted emulator comes back empty while the
    accessibility client is still connecting, and an empty tree is not the same
    thing as "the app is not there": treating it as one turns a slow emulator
    into a failed step.
    """
    last = ''
    for _ in range(3):
        try:
            adb('shell', 'uiautomator', 'dump', DUMP_PATH)
            last = adb('exec-out', 'cat', DUMP_PATH)
        except subprocess.CalledProcessError as error:
            last = str(error)
            time.sleep(2)
            continue
        if last.strip().startswith('<?xml'):
            return last
        time.sleep(2)
    raise SystemExit(f'could not read the UI hierarchy: {last[:200]}')


def nodes(xml):
    root = ET.fromstring(xml)
    for node in root.iter('node'):
        text = node.get('text') or ''
        desc = node.get('content-desc') or ''
        bounds = node.get('bounds') or ''
        match = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', bounds)
        if not match:
            continue
        x1, y1, x2, y2 = (int(value) for value in match.groups())
        yield {
            'text': text,
            'desc': desc,
            'label': text or desc,
            'centre': ((x1 + x2) // 2, (y1 + y2) // 2),
            'bounds': (x1, y1, x2, y2),
            'clickable': node.get('clickable') == 'true',
        }


def matches(node, wanted):
    haystacks = [node['text'], node['desc']]
    return any(wanted.casefold() in hay.casefold() for hay in haystacks if hay)


def find(xml, wanted):
    """The first node carrying the words, preferring one that can be pressed.

    Flutter publishes a label on the control and the same words on the text
    inside it, and only one of the two takes the tap. Preferring a clickable
    node keeps the step on the button rather than on its caption.
    """
    found = [node for node in nodes(xml) if matches(node, wanted)]
    if not found:
        return None
    for node in found:
        if node['clickable']:
            return node
    return found[0]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        'action', choices=['texts', 'find', 'tap', 'wait', 'dump', 'first-add'])
    parser.add_argument('target', nargs='?')
    parser.add_argument('--timeout', type=int, default=60)
    parser.add_argument('--gone', action='store_true')
    parser.add_argument('--contains', action='store_true')
    args = parser.parse_args()

    if args.action == 'texts':
        xml = dump_xml()
        seen = []
        for node in nodes(xml):
            if node['label']:
                seen.append(node['label'])
        print('\n'.join(seen) or '(no text on screen)')
        return 0

    if args.action == 'first-add':
        # The first "Add <something> to cart" control on screen, without knowing
        # what the shop sells. A menu's row names are the shop's, not the walk's,
        # so a walk that names them fails on every shop it did not write itself.
        for node in nodes(dump_xml()):
            label = node['label'] or ''
            if label.startswith('Add ') and label.endswith(' to cart'):
                print(label)
                return 0
        raise SystemExit('no add button on screen')

    if args.action == 'dump':
        xml = dump_xml()
        with open(args.target, 'w', encoding='utf-8') as handle:
            handle.write(xml)
        print(f'hierarchy saved to {args.target}')
        return 0

    if not args.target:
        raise SystemExit('this action needs words to look for')

    if args.action == 'wait':
        deadline = time.time() + args.timeout
        while time.time() < deadline:
            node = find(dump_xml(), args.target)
            if args.gone and node is None:
                print(f'gone: {args.target}')
                return 0
            if not args.gone and node is not None:
                print(f'found: {node["label"]!r} at {node["centre"]}')
                return 0
            time.sleep(2)
        state = 'still on screen' if args.gone else 'never appeared'
        raise SystemExit(f'{args.target!r} {state} within {args.timeout}s')

    node = find(dump_xml(), args.target)
    if node is None:
        raise SystemExit(f'{args.target!r} is not on screen')
    if args.action == 'find':
        print(f'{node["label"]!r} at {node["centre"]} bounds {node["bounds"]} clickable={node["clickable"]}')
        return 0
    x, y = node['centre']
    adb('shell', 'input', 'tap', str(x), str(y))
    print(f'tapped {node["label"]!r} at {x},{y}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
