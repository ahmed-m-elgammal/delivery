-- 0201: the two vendor changes that go live without approval, written where a
-- reader of the database finds them.
--
-- Ali, 16 Dec 2026, through main, after a review of every field a vendor can
-- change on an item: the picture and the sold-out switch go live at once, and
-- everything else waits for an admin. AGENTS.md rule 6 carries the rule for the
-- repo. These comments carry it for anyone reading the functions themselves,
-- because 0052's own note ("the one switch a vendor needs mid-shift") reads like
-- a convenience rather than a decision, and 0195's reads like a change of mind
-- rather than a standing exception.
--
-- No behaviour changes here: comments only.

comment on function set_item_availability(uuid, boolean) is
  'Live by Ali''s decision (16 Dec 2026): a vendor switching an item sold out, or back, reaches customers at once with no admin approval, because a dish that has run out must stop being orderable mid-shift. One of the two vendor writes that skip the item_edits queue; the other is set_item_photo. Everything else a vendor changes on an item waits for an admin. AGENTS.md rule 6.';

comment on function set_item_photo(uuid, text) is
  'Live by Ali''s decision (16 Dec 2026, migration 0195): an item''s picture is not a price, so it goes live at once. One of the two vendor writes that skip the item_edits queue; the other is set_item_availability. Everything else a vendor changes on an item waits for an admin. AGENTS.md rule 6.';
