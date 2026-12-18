local when = ...
if when == "before" then
	BFFCharDB = { on = true }
	dofile("tests/bench/book.lua")
else
	BFF.db.setupDone, BFF.db.open, BFF.db.sign, BFF.db.sound = true, true, false, false
end
