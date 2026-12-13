local when = ...
if when == "before" then
	BFFCharDB = { on = true }
	dofile(assert(os.getenv("BFF_AUDIT_BOOK"), "Set BFF_AUDIT_BOOK to a trusted local recipe book"))
else
	BFF.db.setupDone, BFF.db.open, BFF.db.sign, BFF.db.sound = true, true, false, false
end
