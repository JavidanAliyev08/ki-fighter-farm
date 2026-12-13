-- ModuleScript: ReplicatedStorage/Shared/SkyEventConfig
-- Server-wide sky events (SkyEvents.server.lua): every Interval seconds a random event runs for its duration,
-- multiplying everyone's Ki income (GameServer globalIncomeMult reads workspace attr SKY_Mult while SKY_Until > now).
-- Workspace attrs: SKY_Event (id or ""), SKY_Until / SKY_Next (workspace:GetServerTimeNow()), SKY_Mult.
local C = {}

C.Interval = 18 * 60 -- time between events (from the end of one to the start of the next)
C.FirstDelay = 6 * 60 -- first event after server start

local RGB = Color3.fromRGB
C.Events = {
	{ id = "KiStorm", name = "Ki Storm", icon = "🌩", mult = 1.5, duration = 240, weight = 40,
		tint = RGB(190, 170, 255), sat = 0.1, bright = -0.04, color = RGB(140, 110, 255),
		desc = "Ki lightning charges every farm!" },
	{ id = "FullMoon", name = "Full Moon", icon = "🌕", mult = 1.3, duration = 300, weight = 30,
		tint = RGB(200, 215, 255), sat = -0.1, bright = -0.08, color = RGB(255, 240, 200),
		desc = "Saiyan blood stirs under the moon." },
	{ id = "NamekSun", name = "Namekian Suns", icon = "☀", mult = 1.25, duration = 300, weight = 22,
		tint = RGB(200, 255, 210), sat = 0.15, bright = 0.03, color = RGB(120, 255, 150),
		desc = "Three suns rise - fighters train harder." },
	{ id = "MeteorShower", name = "Meteor Shower", icon = "☄", mult = 2, duration = 150, weight = 8,
		tint = RGB(255, 210, 180), sat = 0.12, bright = 0, color = RGB(255, 140, 60),
		desc = "Rare! Ki-rich meteors rain down - x2 Ki!" },
}
C.ById = {}
local total = 0
for _, e in ipairs(C.Events) do
	C.ById[e.id] = e
	total += e.weight
end
C.TotalWeight = total

function C.Roll(rng: Random)
	local r = rng:NextNumber() * C.TotalWeight
	for _, e in ipairs(C.Events) do
		r -= e.weight
		if r <= 0 then return e end
	end
	return C.Events[1]
end

-- Current Ki multiplier (works on server and client)
function C.Mult(): number
	local id = workspace:GetAttribute("SKY_Event")
	if not id or id == "" then return 1 end
	if workspace:GetServerTimeNow() >= (workspace:GetAttribute("SKY_Until") or 0) then return 1 end
	return tonumber(workspace:GetAttribute("SKY_Mult")) or 1
end

return C
