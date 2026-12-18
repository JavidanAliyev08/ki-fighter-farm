-- ModuleScript: ReplicatedStorage/Shared/Combat/DuelPlan
-- Numbers of the farm battles (pure functions, no instances). The battles are only a picture of the server's Ki payout:
-- every tick of the plot attribute KiTick adds the pad's KiRate to what the next main hit shows. Nothing here pays Ki.
local DuelPlan = {}

DuelPlan.Range = 120 -- studs from the camera
DuelPlan.NumberRange = 75 -- "+Ki" texts only closer than this
DuelPlan.SignatureEvery = 7 -- Legendary and higher: every n-th attack is the signature move
DuelPlan.FoeAttackEvery = 4 -- the foe strikes back after every n-th attack

-- slow styles strike every second tick and then show two payouts in one number
local CADENCE = { Powerhouse = 2, KiMaster = 2, Divine = 2 }
function DuelPlan.cadence(styleId: string): number
	return CADENCE[styleId] or 1
end

-- seconds between the tick and the start of the attack, different per pad so the farm never strikes in one beat
function DuelPlan.delay(slot: number): number
	return (slot * 7 % 16) / 16 * 0.32
end

-- how many ticks of payout a foe lasts; every fifth is a big one
function DuelPlan.isBig(n: number): boolean
	return n % 5 == 0
end
function DuelPlan.ticks(n: number): number
	return DuelPlan.isBig(n) and 12 or 6
end

function DuelPlan.family(rarityOrder: number): string
	if rarityOrder <= 2 then return "Sprout" end
	if rarityOrder <= 4 then return "Trooper" end
	if rarityOrder <= 6 then return "Automaton" end
	return "Fiend"
end

-- which pads fight: list of { key, dist, seen, mine, active } -> set of keys (at most limit). Running battles stay
-- unless something clearly better needs the place.
function DuelPlan.pick(list, limit: number): { [any]: boolean }
	local function score(e)
		return e.dist + (e.seen and 0 or 60) + (e.mine and 0 or 40) - (e.active and 18 or 0)
	end
	table.sort(list, function(a, b) return score(a) < score(b) end)
	local out = {}
	for i = 1, math.min(limit, #list) do out[list[i].key] = true end
	return out
end

DuelPlan.Hooks = {} :: { [string]: any } -- filled by FarmDuel.client.lua, used by the admin panel

return DuelPlan
