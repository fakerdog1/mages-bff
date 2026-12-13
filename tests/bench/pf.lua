local when = ...
if when == "before" then
	PortalForeverDB = { enabled = true, autoInvite = true, autoWhisper = true, listenTrade = true, listenGeneral = true, sellPortals = true, setupDone = true }
else
	if PortalForeverDB then for k, v in pairs({ enabled = true, autoInvite = true, listenTrade = true, sellPortals = true }) do PortalForeverDB[k] = v end end
end
