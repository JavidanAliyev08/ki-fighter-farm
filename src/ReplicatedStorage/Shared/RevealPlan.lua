-- ModuleScript: ReplicatedStorage/Shared/RevealPlan
-- Rules of the capsule reveal (pure functions) + the signal between the reveal and the pad.
-- The server has already rolled and saved the fighter; nothing here changes a result.
local RevealPlan = {}

-- build = seconds before the fighter shows, total = whole show. "card" never covers the screen and never blocks anything.
RevealPlan.Shows = {
	card = { build = 0.25, total = 1.2, linger = 1.4 }, -- linger: the side card stays readable a little longer
	epic = { build = 0.7, total = 1.8 },
	legend = { build = 1.0, total = 2.4 },
	stage = { build = 1.3, total = 3.5 },
	cinema = { build = 2.6, total = 5.0 },
}
RevealPlan.SkipAfter = 0.3

local STEPS = { "card", "epic", "legend", "stage", "cinema" }
local function step(rarityOrder: number): number
	if rarityOrder <= 3 then return 1 end
	if rarityOrder == 4 then return 2 end
	if rarityOrder == 5 then return 3 end
	if rarityOrder <= 7 then return 4 end
	return 5
end

-- variantMult >= 4 (Golden, Corrupted, Cosmic) plays one row higher; a fight, cutscene or the Short Reveals setting = card
function RevealPlan.tier(rarityOrder: number, variantMult: number, short: boolean, busy: boolean): string
	if short or busy then return "card" end
	local s = step(rarityOrder)
	if variantMult >= 4 then s = math.min(s + 1, #STEPS) end
	return STEPS[s]
end

-- Fast Open: no build-up for any rarity
function RevealPlan.times(tier: string, fastOpen: boolean): (number, number)
	local s = RevealPlan.Shows[tier]
	if fastOpen then return 0, s.total - s.build end
	return s.build, s.total
end

-- results that came together: the best one gets the show, the rest go into one list (best first)
function RevealPlan.pick(list: { any }): (any, { any })
	local sorted = table.clone(list)
	table.sort(sorted, function(a, b) return a.score > b.score end)
	local best = table.remove(sorted, 1)
	return best, sorted
end

-- pad side: FarmDuel keeps the hatched fighter hidden until Show(uid) or the timeout
local shown = {} :: { [string]: number }
local event = Instance.new("BindableEvent")
RevealPlan.Shown = event.Event
RevealPlan.Timeout = 8
function RevealPlan.Show(uid: string?)
	if not uid then return end
	shown[uid] = os.clock()
	for k, t in pairs(shown) do
		if os.clock() - t > 60 then shown[k] = nil end
	end
	event:Fire(uid)
end
function RevealPlan.IsShown(uid: string?): boolean
	return uid ~= nil and shown[uid] ~= nil
end

RevealPlan.Hooks = {} :: { [string]: any } -- admin panel: Test(rarityId, count)

return RevealPlan
