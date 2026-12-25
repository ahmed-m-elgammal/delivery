"""The vendor and admin side of Marketak, as data.

This file is the source the diagram is built from. The layout engine is
diagram_lib.py and the runner is build.py; nothing here places a box.

To add a step later:
  1. make a Node with the next number, the lane it belongs to, a short title,
     the call it makes, and a one-line note,
  2. put it in a row of its panel (a row is a dict of lane -> Node; a lane with
     no node is simply absent),
  3. add an edge from it or to it,
  4. add the same number to the numbered walkthrough.
Then run:  python3 build.py
The rows are laid out top to bottom and the panel grows by itself.
"""

TITLE = 'Marketak: the vendor and the admin, end to end'
SUBTITLE = ('Every step that runs without the customer: the shop\u2019s dashboard, the console, '
            'the rules that bind them, and every way an order stops short of a delivery.')
FOOTER = ('Grounded in github.com/ahmed-m-elgammal/delivery at main, 25 Dec 2026. '
          'The database decides; every screen is a caller.')

STATE_TITLE = '0  One part, every step'
STATE_NOTE = ('The status_steps table names, for every step, who may set it, and apply_order_event '
              'refuses anything else. Three flows share this shape: platform delivery, the shop\u2019s '
              'own rider, and pickup.')
STATE_CHAIN = [
    ('placed', 'system', 'place_order, as the system'),
    ('accepted', 'vendor', 'shop tap, or system at placement, or auto'),
    ('preparing', 'vendor', 'shop tap, together with the accept'),
    ('ready', 'vendor', 'shop tap: the bag enters dispatch'),
    ('picked_up', 'rider', 'the rider, or the shop on its own riders'),
    ('on_the_way', 'rider', 'the rider'),
    ('delivered', 'rider', 'final: the money is written here'),
]
STATE_EXITS = [
    ('rejected', 'vendor', 'the shop, before any rider is on the order'),
    ('cancelled', 'system', 'the customer inside the window, or an admin'),
    ('refused', 'rider', 'at the door: rider, admin, or the shop'),
]
STATE_TAIL = ('pickup: placed, accepted, preparing, ready_for_pickup, collected.   '
              'own rider: the same seven steps, the last three set by the shop.')


def build(Node, Panel):
    panels = []

    # ------------------------------------------------------------------ 1
    p = Panel('1  A shop comes alive',
              'The admin creates it and gives it a login. The shop fills in its branch and its week. '
              'The admin takes it live.', ['admin', 'vendor'], [], [])
    n = {k: Node(k, lane, num, title, call, note) for k, lane, num, title, call, note in [
        ('a1', 'admin', 1, 'Create the shop', 'admin_create_vendor', 'draft, one branch, default week'),
        ('a2', 'admin', 2, 'Give it a login', 'admin_assign_vendor_staff_by_email', 'the email must already exist'),
        ('v3', 'vendor', 3, 'Fill in the branch', 'update_vendor_branch', 'name, address, phones, prep time'),
        ('v4', 'vendor', 4, 'Write the week', 'set_branch_hours', 'add_branch_closure for holidays'),
        ('v5', 'vendor', 5, 'Pause or resume', 'vendor_set_busy', 'a pause refuses new parts'),
        ('v6', 'vendor', 6, 'Logo and cover', 'set_vendor_branding', 'after POST /branding'),
        ('a8', 'admin', 8, 'Pin, edit, suspend', 'admin_set_branch_location\nadmin_edit_vendor', None),
    ]}
    n['a7'] = Node('a7', 'admin', 7, 'Take it live?', kind='decision')
    p.rows = [{'admin': n['a1']}, {'admin': n['a2'], 'vendor': n['v3']}, {'vendor': n['v4']},
              {'vendor': n['v5']}, {'vendor': n['v6']}, {'admin': n['a7']}, {'admin': n['a8']}]
    p.edges = [('a1', 'a2', None, 'auto'), ('a1', 'v3', None, 'auto'), ('v3', 'v4', None, 'auto'),
               ('v4', 'v5', None, 'auto'), ('v5', 'v6', None, 'auto'),
               ('a2', 'a7', 'staff row', 'auto'), ('v6', 'a7', 'a week', 'auto'),
               ('a7', 'a8', 'yes', 'auto')]
    panels.append(p)

    # ------------------------------------------------------------------ 2
    p = Panel('2  The menu, and the queue that guards it',
              'The shop writes, the admin decides. Two changes skip the queue on purpose: sold out, '
              'and a picture.', ['vendor', 'admin'], [], [])
    n = {k: Node(k, lane, num, title, call, note) for k, lane, num, title, call, note in [
        ('v9', 'vendor', 9, 'Open the menu', 'vendor_menu_page', 'paged, searchable'),
        ('v10', 'vendor', 10, 'Propose a change', 'item_edits insert', 'price, name, size, choices, archive'),
        ('v11', 'vendor', 11, 'Sold out, or a picture', 'set_item_availability\nset_item_photo', 'instant: no queue'),
        ('v12', 'vendor', 12, 'Photo a printed menu', 'POST /photos -> draft', 'the draft becomes pending rows'),
        ('v13', 'vendor', 13, 'Take from the library', 'library_add_to_menu', 'code and price only'),
        ('a14', 'admin', 14, 'The queue', 'pending item_edits', 'before and after on each card'),
        ('a16', 'admin', 15, 'A live change', 'approve_item_edit', 'apply_live_item_edit writes it'),
        ('a17', 'admin', 16, 'A new item', 'approve_item_edit', 'sizes, choices, picture, shelf'),
        ('a18', 'admin', 17, 'Reject', 'reject_item_edit', 'the note is all the shop gets'),
        ('a19', 'admin', 18, 'Own promo, approved', 'vendor_create_promo ->\nadmin_approve_vendor_promo', None),
    ]}
    n['a15'] = Node('a15', 'admin', None, 'Approve?', kind='decision')
    p.rows = [{'vendor': n['v9']}, {'vendor': n['v10']}, {'vendor': n['v11']}, {'vendor': n['v12']},
              {'vendor': n['v13']}, {'admin': n['a14']}, {'admin': n['a15']}, {'admin': n['a16']},
              {'admin': n['a17']}, {'admin': n['a18']}, {'admin': n['a19']}]
    p.edges = [('v9', 'v10', None, 'auto'), ('v10', 'v11', None, 'auto'), ('v11', 'v12', None, 'auto'),
               ('v12', 'v13', None, 'auto'), ('v13', 'a14', None, 'auto'), ('a14', 'a15', None, 'auto'),
               ('a15', 'a16', 'live item', 'auto'), ('a16', 'a17', 'or new', 'auto'),
               ('a17', 'a18', 'or reject', 'auto'), ('a18', 'a19', None, 'auto')]
    panels.append(p)

    # ------------------------------------------------------------------ 3
    p = Panel('3  The order arrives at the shop',
              'A card appears and the shop decides. Two paths can answer before the shop touches '
              'anything.', ['customer', 'vendor', 'rider'], [], [], weights=[1, 1.45, 1])
    n = {k: Node(k, lane, num, title, call, note) for k, lane, num, title, call, note in [
        ('c19', 'customer', 19, 'Places the order', 'place_order', 'one part per shop, 5 min window'),
        ('v22', 'vendor', 22, 'The board', 'vendor_board(branch)', 'held parts are invisible'),
        ('v24', 'vendor', 24, 'Accept', "vendor_order_action: accept", 'accepted, then preparing'),
        ('v25', 'vendor', 25, 'Ready', "vendor_order_action: ready", 'the bag enters the rider list'),
        ('rR', 'rider', None, 'The rider carries it', 'picked_up, on_the_way', 'or the shop, own riders'),
        ('vRej', 'vendor', None, 'Rejected', "vendor_order_action: reject", 'no reason, no money'),
        ('v27', 'vendor', 27, 'Its own last steps', "'picked_up' / 'collected'", 'own rider, or pickup'),
        ('s28', 'customer', 28, 'The customer is told', 'enqueue_order_status_notification', 'every step, whoever set it'),
    ]}
    n['s20'] = Node('s20', 'vendor', 20, 'Needs the kitchen?', kind='decision', actor='system')
    n['s21'] = Node('s21', 'vendor', 21, 'Shop on auto?', kind='decision', actor='system')
    n['v23'] = Node('v23', 'vendor', 23, 'Mine, and not held?', kind='decision')
    n['v26'] = Node('v26', 'vendor', 26, 'Reject allowed?', kind='decision')
    p.rows = [{'customer': n['c19']}, {'vendor': n['s20']}, {'vendor': n['s21']}, {'vendor': n['v22']},
              {'vendor': n['v23']}, {'vendor': n['v24']}, {'vendor': n['v25'], 'rider': n['rR']},
              {'vendor': n['v26']}, {'vendor': n['vRej']}, {'vendor': n['v27'], 'customer': n['s28']}]
    p.edges = [('c19', 's20', None, 'auto'), ('s20', 's21', 'yes', 'auto'),
               ('s20', 'v22', 'no: system accepts', 'offset'), ('s21', 'v22', 'no', 'auto'),
               ('v22', 'v23', None, 'auto'), ('v23', 'v24', 'yes', 'auto'), ('v24', 'v25', None, 'auto'),
               ('v25', 'rR', None, 'row'), ('v25', 'v27', 'own rider, pickup', 'gutter_r'),
               ('v23', 'v26', None, 'gutter'),
               ('v26', 'vRej', 'yes, no rider', 'auto'), ('v27', 's28', None, 'row')]
    panels.append(p)

    # ------------------------------------------------------------------ 4
    p = Panel('4  The admin\u2019s hands on the order',
              'The console\u2019s five writes on a live order. They are tools, not steps: any of them '
              'can be used at any open moment.', ['admin', 'rider', 'customer'], [], [])
    n = {k: Node(k, lane, num, title, call, note) for k, lane, num, title, call, note in [
        ('a29', 'admin', 29, 'Watch the board', 'admin_open_orders', 'a guard on every call'),
        ('a30', 'admin', 30, 'Put a rider on it', 'admin_assign_rider', 'approved, online, not a shop rider'),
        ('rR4', 'rider', None, 'The rider', '', 'skipped once a bag is picked up'),
        ('a31', 'admin', 31, 'Release a hold', 'admin_confirm_order', 'note required; the only writer'),
        ('cC', 'customer', None, 'The customer', '', 'a held order waits for this call'),
        ('a32', 'admin', 32, 'Cancel the order', 'admin_cancel_order', 'no window, never past pickup'),
        ('a33', 'admin', 33, 'Record a refusal', 'admin_record_refusal', 'at the door, once per part'),
        ('a34', 'admin', 34, 'Waive a debt', 'admin_waive_customer', 'capped at the balance'),
    ]}
    p.rows = [{'admin': n['a29']}, {'admin': n['a30'], 'rider': n['rR4']},
              {'admin': n['a31'], 'customer': n['cC']}, {'admin': n['a32']},
              {'admin': n['a33']}, {'admin': n['a34']}]
    p.edges = [('a29', 'a30', None, 'dashed'), ('a30', 'rR4', None, 'dashed'),
               ('a30', 'a31', None, 'dashed'), ('a31', 'cC', None, 'dashed'),
               ('a31', 'a32', None, 'dashed'), ('a32', 'a33', None, 'dashed'),
               ('a33', 'a34', None, 'dashed')]
    panels.append(p)

    # ------------------------------------------------------------------ 5
    p = Panel('5  How it ends',
              'Four endings on the money lane. The first is the only one the customer can start.',
              ['customer', 'money'], [], [], weights=[1, 1.55])
    n = {k: Node(k, lane, num, title, call, note) for k, lane, num, title, call, note in [
        ('m36', 'money', 36, 'Cancelled', 'cancelled event, promo uses released',
         'no ledger line at all'),
        ('m37', 'money', 37, 'Auto shop, rider on the bag', 'cancel_order_pays_the_trip',
         'the platform bears the fee, the rider still earns'),
        ('m38', 'money', 38, 'Delivered', 'record_delivery_ledger',
         'food owed to the shop, cash on the rider, commission'),
        ('m39', 'money', 39, 'Refused at the door', 'record_refusal_ledger',
         'the fee and the food, the payer map decides who'),
    ]}
    n['c35'] = Node('c35', 'customer', 35, 'Cancel allowed?', kind='decision')
    p.rows = [{'customer': n['c35']}, {'money': n['m36']}, {'money': n['m37']},
              {'money': n['m38']}, {'money': n['m39']}]
    p.edges = [('c35', 'm36', 'yes', 'auto'), ('m36', 'm37', None, 'dashed'),
               ('m37', 'm38', None, 'dashed'), ('m38', 'm39', None, 'dashed')]
    panels.append(p)

    # ------------------------------------------------------------------ 6
    p = Panel('6  The money, and the trail',
              'What a refusal sets off, what the shop can see, and the two pages that answer for all of it.',
              ['vendor', 'admin', 'money'], [], [], weights=[1, 1.15, 1.2])
    n = {k: Node(k, lane, num, title, call, note) for k, lane, num, title, call, note in [
        ('a40', 'admin', 40, 'Flag the customer', 'update_refusal_flag', '2 orders in 90 days: the next one is held'),
        ('a41', 'admin', 41, 'Proven theft', 'order_part_outcome: theft', 'money only, no status change'),
        ('v42', 'vendor', 42, 'The shop\u2019s money', 'vendor_payouts', 'food, refusals, balance'),
        ('a43', 'admin', 43, 'Settle', 'admin_settle / admin_payout\nadmin_settle_shift', 'one lock, one row, one audit'),
        ('a44', 'admin', 44, 'The trail', 'audit_feed', 'plus settings_history'),
    ]}
    p.rows = [{'admin': n['a40']}, {'admin': n['a41']}, {'vendor': n['v42']},
              {'admin': n['a43']}, {'admin': n['a44']}]
    p.edges = [('a41', 'v42', None, 'dashed'),
               ('v42', 'a43', None, 'auto'), ('a43', 'a44', None, 'auto')]
    panels.append(p)

    return panels
