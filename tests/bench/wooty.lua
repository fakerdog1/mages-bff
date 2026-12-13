local when, ns = ...
if when == "after" then
	ns.Shop.SetOpen(true)
	if os.getenv("DEBUG") then
		local real = ns.Stats.Activity
		ns.Stats.Activity = function(name, src, text, what, ...) io.stderr:write("wooty: ", tostring(text), " -> ", tostring(what), "\n") return real(name, src, text, what, ...) end
	end
end
