-- Caps how far away floating labels (BillboardGuis) can be seen, so the world isn't covered in names and signs from
-- across the map. Applies to labels in the place and to ones scripts create later (fighters on pads, conveyors...).
-- Only ever lowers MaxDistance (never raises it). Guidance markers (tutorial arrow, quest "!") are left alone.
-- Rules: first matching path fragment wins; anything else is capped at DEFAULT_CAP.
local RULES = {
	{ "TutorialMarker", nil }, -- leave as is
	{ "QuestMarker", nil },
	{ ".Pads.", 55 },          -- fighter names/income over pads, lock signs
	{ "UpgradeStation", 80 },
	{ ".Conveyor.", 90 },      -- capsule on the belt + upgrade info
	{ "ReturnPad", 80 },
	{ "LaunchPad", 100 },
	{ "NameTag", 70 },         -- NPC names
	{ "Trader", 70 },
	{ "Shopkeeper", 60 },
	{ "SignAnchor", 160 },     -- shop signs (Aura / Trait / Weapon / Rankings)
	{ ".Sign.", 160 },
	{ "SkyIslands", 220 },     -- island name signs
	{ "EventPlaces", 250 },    -- Meteor Crater, Ki Rift, Gravity Dome, Tournament Arena
}
local DEFAULT_CAP = 250

local function capFor(bb: BillboardGui): number?
	local path = bb:GetFullName()
	for _, r in ipairs(RULES) do
		if string.find(path, r[1], 1, true) then return r[2] end
	end
	return DEFAULT_CAP
end

local hooked = setmetatable({}, { __mode = "k" })
local function apply(d: Instance)
	if not d:IsA("BillboardGui") then return end
	local cap = capFor(d)
	if not cap then return end
	if d.MaxDistance > cap then d.MaxDistance = cap end
	if not hooked[d] then
		hooked[d] = true
		-- if a script raises it again later, cap it again
		d:GetPropertyChangedSignal("MaxDistance"):Connect(function()
			if d.MaxDistance > cap then d.MaxDistance = cap end
		end)
	end
end

for _, d in ipairs(workspace:GetDescendants()) do apply(d) end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BillboardGui") then task.defer(apply, d) end -- after the creating script set its own values
end)
