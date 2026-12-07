-- The customer queue: several open tickets, each at its own stage, and who goes first. Pure Lua.
local ADDON, ns = ...
local Q = {}
Q.__index = Q
ns.Queue = Q

-- Stages. Only a "ready" ticket can be picked as the next one to serve, so a customer who is still on the way or
-- fetching materials never blocks the line.
--   lead      seen in chat, nothing agreed yet
--   coming    invited or told to come, not next to us yet
--   waiting   we wait for something from them (materials, a city name, the payment up front)
--   ready     we can serve them now
--   working   being served
--   payment   served, payment still open
--   done
Q.STAGES = { lead = true, coming = true, waiting = true, ready = true, working = true, payment = true, done = true }

function Q.new(rules)
	return setmetatable({ tickets = {}, nextId = 1, rules = rules or {} }, Q)
end

-- rules:
--   quickFirst   tickets with the smaller `effort` go first (a portal before a six-enchant order)
--   priorityTags { regular = true, guild = true }: tickets carrying one of these tags go first
--   maxWait      seconds; a ready ticket that has waited longer goes before everything but a pinned one
function Q:setRules(rules) self.rules = rules or {} end

-- t = { key = "name", name = "Name", lines = {...}, stage = "lead", effort = seconds, tags = { regular = true } }
function Q:add(t, now)
	t.id = self.nextId
	self.nextId = self.nextId + 1
	t.stage = t.stage or "lead"
	t.createdAt = t.createdAt or now or 0
	t.readyAt = t.stage == "ready" and (now or 0) or nil
	t.order = t.id -- arrival order; drag and drop rewrites it
	self.tickets[#self.tickets + 1] = t
	return t
end

function Q:find(key)
	for _, t in ipairs(self.tickets) do
		if t.key == key and t.stage ~= "done" then return t end
	end
	return nil
end

function Q:get(id)
	for _, t in ipairs(self.tickets) do
		if t.id == id then return t end
	end
	return nil
end

function Q:setStage(t, stage, now)
	assert(Q.STAGES[stage], "unknown stage " .. tostring(stage))
	if stage == "ready" and t.stage ~= "ready" then t.readyAt = now or 0 end
	t.stage = stage
	if stage == "done" then t.pinned, t.held = nil, nil end
end

function Q:remove(t)
	for i, x in ipairs(self.tickets) do
		if x == t then table.remove(self.tickets, i) return true end
	end
	return false
end

-- "Serve next": this customer goes to the front (only one is pinned at a time). "Hold": parked, keeps the order.
function Q:pin(t)
	for _, x in ipairs(self.tickets) do x.pinned = nil end
	t.pinned, t.held = true, nil
end
function Q:hold(t, on)
	t.held = on and true or nil
	if on then t.pinned = nil end
end

local function hasPriorityTag(t, tags)
	if not tags or not t.tags then return false end
	for tag in pairs(t.tags) do
		if tags[tag] then return true end
	end
	return false
end

-- The open tickets in serving order: pinned, then overdue, then priority tags, then quick jobs (if on), then the
-- order of arrival (or the order set by hand). Held tickets come last.
function Q:ordered(now)
	now = now or 0
	local rules = self.rules
	local list = {}
	for _, t in ipairs(self.tickets) do
		if t.stage ~= "done" then list[#list + 1] = t end
	end
	local function rank(t)
		if t.held then return 5 end
		if t.pinned then return 0 end
		if rules.maxWait and t.stage == "ready" and t.readyAt and now - t.readyAt > rules.maxWait then return 1 end
		if hasPriorityTag(t, rules.priorityTags) then return 2 end
		return 3
	end
	table.sort(list, function(a, b)
		local ra, rb = rank(a), rank(b)
		if ra ~= rb then return ra < rb end
		if rules.quickFirst and ra == 3 then
			local ea, eb = a.effort or 0, b.effort or 0
			if ea ~= eb then return ea < eb end
		end
		return a.order < b.order
	end)
	return list
end

-- The ticket to serve now: the first ready one in serving order that is not held. Nil when nobody is ready.
function Q:next(now)
	for _, t in ipairs(self:ordered(now)) do
		if t.stage == "ready" and not t.held then return t end
	end
	return nil
end

-- 1-based place among the tickets still to be served (for "you are third"), or nil.
function Q:position(t, now)
	local n = 0
	for _, x in ipairs(self:ordered(now)) do
		if x.stage ~= "payment" and x.stage ~= "working" then
			n = n + 1
			if x == t then return n end
		end
	end
	return nil
end

-- Drag and drop: put ticket t at place `index` of the current serving order.
function Q:move(t, index, now)
	local list = self:ordered(now)
	for i, x in ipairs(list) do
		if x == t then table.remove(list, i) break end
	end
	index = math.max(1, math.min(#list + 1, index))
	table.insert(list, index, t)
	for i, x in ipairs(list) do x.order = i end
	-- a hand-set order overrides the pin
	for _, x in ipairs(self.tickets) do x.pinned = nil end
end
