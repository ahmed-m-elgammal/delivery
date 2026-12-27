-- 0342 sorted home food at 5, the same number as store, and two kinds on one
-- number come back in whatever order Postgres likes. 0342 was corrected to 6
-- after marketak-test had already recorded the 5 version, and the ledger
-- never re-applies a recorded file, so the correction lands here instead.
update vendor_types set sort_order = 6 where code = 'home_kitchen';
