-- 0237: a shop has one owner, and the database says so.
--
-- create-vendor-login links the shop's owner and, when that link fails, deletes
-- the login it just made. Both halves are safe only if a second owner cannot be
-- linked at all. The console checks first - a shop that already has an owner is
-- refused before anything is created - but that check is a read and the link is
-- a write, and two admins adding the same shop at the same moment would both
-- pass the read. This index is the invariant underneath the check: the second
-- insert fails, and the function's own rollback then takes its login back out.
--
-- 'staff' rows are untouched. A shop has one owner and any number of staff.
--
-- A project that already holds two owners for one shop fails this migration with
-- the vendor_id named in the error, which is the state this forbids; there is no
-- automatic pick of which of the two to demote, because that is a decision about
-- who runs the shop, not a migration.

create unique index if not exists vendor_staff_one_owner
  on vendor_staff (vendor_id) where staff_role = 'owner';
