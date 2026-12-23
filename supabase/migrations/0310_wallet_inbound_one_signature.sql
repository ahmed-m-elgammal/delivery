-- 0310: one admin_wallet_inbound, with the offset the screen pages by.
--
-- 0262 landed with three arguments; 0295 defines four, with an offset. Two
-- defaulted functions of the same name make every call ambiguous, so the older
-- one goes by name. Its grants go with it; 0295 grants the four-argument one.
drop function if exists admin_wallet_inbound(text, int, text);
