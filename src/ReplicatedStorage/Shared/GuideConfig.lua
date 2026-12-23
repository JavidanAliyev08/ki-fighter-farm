-- ModuleScript: ReplicatedStorage/Shared/GuideConfig
-- Texts for the new-player guide (GuideCoach.client.lua). Every hint is shown once; the server keeps the seen ids in data.Guide.
-- Windows = first time a window with this title is open. Places = first time the player walks up to it.
local G = {}

G.HintTime = 16 -- seconds a hint card stays
G.VeteranCapsules = 40 -- players who opened more capsules than this (or did a Zenkai Boost) get no hints

G.Windows = {
	["Capsule Shop"] = { id = "w_shop", title = "CAPSULE SHOP", text = "A capsule holds one random fighter. After you buy one, open Inventory > Capsules and press Place." },
	["Upgrades"] = { id = "w_upgrades", title = "UPGRADES", text = "These are permanent and work for your whole base. Income is a good first buy: every fighter earns more Ki." },
	["Index"] = { id = "w_index", title = "INDEX", text = "Every fighter you find is recorded here. Each 10 different fighters give x1.1 Ki forever." },
	["Skill Tree"] = { id = "w_skills", title = "ZENKAI BOOST", text = "Zenkai Points buy permanent skills here. You get points from Zenkai levels and from a Zenkai Boost (only your Ki goes back to 0)." },
	["Tenkaichi Budokai"] = { id = "w_tower", title = "TOWER FLOORS", text = "Your strongest fighters fight for you. Win = rewards. Lose = they rest for 5 minutes and you climb again from floor 1." },
	["Rankings"] = { id = "w_ranks", title = "RANKS", text = "Pay to reroll a fighter's rank. E is the lowest. A higher rank gives more Ki and more Power." },
	["Aura Shop"] = { id = "w_aura", title = "AURAS", text = "Roll for an aura and equip it. The aura is for you, not for one fighter: it boosts your whole team." },
	["Weapon Shop"] = { id = "w_weapon", title = "WEAPONS", text = "Buy a weapon, then equip it on a fighter. One fighter holds one weapon. The stock changes every 15 minutes." },
	["Trait Shop"] = { id = "w_trait", title = "TRAITS", text = "A trait is a special bonus on one fighter. Rerolls cost Trait Shards, which you win in the tower and from bosses." },
	["Training Yard"] = { id = "w_yard", title = "TRAINING YARD", text = "Put up to 3 fighters on the mats. They gain Zenkai XP by themselves while you play." },
	["King Kai • Evolution"] = { id = "w_evo", title = "EVOLUTION", text = "Some fighters have a stronger form. Pick one on the left; the list shows what is missing and where to get it." },
	["Piccolo • Fusion"] = { id = "w_fusion", title = "FUSION", text = "Two matching fighters become one stronger fighter. You can split them again later." },
	["Training Log"] = { id = "w_log", title = "QUESTS", text = "Free gifts for play time, daily missions and potions are here. A red badge means something is ready to claim." },
}

G.Places = {
	{ id = "p_market", pos = Vector3.new(0, 5, 130), radius = 26, title = "MARKET", text = "All shops are here. Walk to a stall and press the key on its sign. My Base at the top takes you home." },
	{ id = "p_quest", model = "QuestGiver", radius = 18, title = "CONTRACTS", text = "The contract on the right side of the screen comes from here. When it says DONE, come back and talk to get your Ki." },
	{ id = "p_tower", model = "InfinityTower", radius = 45, title = "TOWER", text = "Your fighters battle floor by floor here. Level them up first: Power decides who wins." },
	{ id = "p_gravity", model = "GravityDome", radius = 45, title = "GRAVITY DOME", text = "Train here for a short time. After it, all your fighters earn more Ki for a while." },
}

-- Contract tracker: what to do, in plain words (QuestUI). %s = goal
G.Contract = {
	Capsule = "Open %s capsules", Gravity = "Train in the Gravity Dome", Raid = "Help beat a Meteor Golem",
	Tournament = "Join a Ki Tournament", Rift = "Enter the Time Chamber",
	placed = "Put %s fighters on pads", slots = "Unlock %s fighter slots", upgrade = "Upgrade %k to level %s",
	earned = "Earn %s in total", rarity = "Own a %r fighter", tower = "Reach tower floor %s", boosts = "Do %s Zenkai Boost",
	discovered = "Find %s different fighters", level = "Level a fighter to %s",
}

-- Milestones: a system is explained when the player needs it for the first time, never at the start (GuideCoach.client.lua).
-- ready(d) = the moment has come, used(d) = the player already found it alone (then nothing is shown). d = DataUpdate payload.
-- kind "menu"  : spotlight Menu -> side button -> window.   last = text (+ button text to find) inside that window
--                door = the button teleports to a place first: the gold line shows the last steps
-- kind "walk"  : gold line to the place until its window opens. market = far away: spotlight the Market button first
-- kind "bag"   : spotlight Inventory -> tab -> last
-- The list order is the priority when several are ready.
G.MilestoneGap = 30 -- quiet seconds between two milestones (and after any other guide card)
G.MilestoneCalm = 3 -- the screen must be free for this long first
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig"))

local function any(d, test): boolean
	for uid, it in pairs(d.Inventory or {}) do
		if test(it, uid) then return true end
	end
	return false
end
local function count(t): number
	local n = 0
	for _ in pairs(t or {}) do n += 1 end
	return n
end
local function veteran(d): boolean
	return (d.CubesOpened or 0) > G.VeteranCapsules or (d.Rebirths or 0) > 0
end

-- the Budokai button teleports to the tower; its window opens at the door
local TOWER_DOOR = { prompt = "OpenTower", pos = Vector3.new(-169, 10, 3), near = 70, text = "Walk to the tower door and press Enter." }

G.Milestones = {
	{ id = "m_senzu", kind = "menu", button = "TowerButton", door = TOWER_DOOR, window = "Tenkaichi Budokai", title = "YOUR FIGHTERS NEED REST",
		text = "They lost and rest for 5 minutes. A Senzu Bean heals them now. The beans are in the Budokai window.",
		last = "Press Senzu: all resting fighters are ready again.", lastFind = "Senzu",
		ready = function(d)
			for _, t in pairs(d.TowerDowned or {}) do
				if t > os.time() + 45 then return (d.Senzu or 0) > 0 end
			end
			return false
		end,
		used = veteran },
	{ id = "m_train", kind = "walk", prompt = "OpenTraining", pos = Vector3.new(583, 4.5, 241), window = "Training Yard", title = "TRAINING YARD",
		text = "Your fighter got its first Zenkai XP! A full bar = Zenkai +1: 15% more Ki, 10% more Power. Follow the gold line: in the Training Yard 3 fighters get XP by themselves.",
		ready = function(d) return any(d, function(it) return (it.zxp or 0) > 0 or (it.zk or 0) > 0 end) end,
		used = function(d) return count(d.Training) > 0 end },
	{ id = "m_skill", kind = "menu", button = "ZenkaiButton", window = "Skill Tree", title = "YOU HAVE A ZENKAI POINT",
		text = "Spend it in the Skill Tree. Start with Ki Multiplier: 10% more Ki forever.",
		ready = function(d)
			local z = d.Zenkai or {}
			return (z.Points or 0) >= 1 and (d.RankPoints or 0) >= ZenkaiConfig.RankNeeded(z.Tree) and (d.Coins or 0) >= ZenkaiConfig.SkillKiCost("Ki", 0)
		end,
		used = function(d) return ZenkaiConfig.TreeLevels(d.Zenkai and d.Zenkai.Tree) > 0 end },
	{ id = "m_boost", kind = "menu", button = "ZenkaiButton", window = "Skill Tree", title = "ZENKAI BOOST IS READY",
		text = "Only your Ki goes back to 0. Fighters, slots and upgrades stay. You get a Zenkai Point and more Ki forever.",
		ready = function(d) return (d.Coins or 0) >= ZenkaiConfig.BoostCost(0) end,
		used = function(d) return (d.Rebirths or 0) > 0 end },
	{ id = "m_tower", kind = "menu", button = "TowerButton", door = TOWER_DOOR, window = "Tenkaichi Budokai", title = "YOUR TEAM CAN FIGHT",
		text = "You have 3 fighters. Try the Budokai tower: a win gives Ki and capsules, and every fight makes your fighters stronger.",
		ready = function(d) return count(d.Placed) >= 3 end,
		used = function(d) local t = d.Tower or {} return (t.Highest or 0) > 0 or (t.Best or 0) > 0 or count(d.TowerDowned) > 0 end },
	{ id = "m_weapon", kind = "bag", tab = "Weapons", title = "YOU HAVE A WEAPON",
		text = "A weapon works only on a fighter. Open your Inventory.", last = "Press Equip and choose your strongest fighter.",
		ready = function(d)
			for _, n in pairs(d.Weapons and d.Weapons.Owned or {}) do
				if n > 0 then return true end
			end
			return false
		end,
		used = function(d) return any(d, function(it) return it.weapon ~= nil end) end },
	{ id = "m_trait", kind = "walk", market = true, prompt = "OpenTraitShop", pos = Vector3.new(-33, 8, 156), window = "Trait Shop", title = "YOU HAVE A TRAIT SHARD",
		text = "One shard = one roll for a special bonus on a fighter. The Trait Shop is in the Market.",
		ready = function(d) return (d.Traits and d.Traits.Shards or 0) >= 1 end,
		used = function(d) return (d.Traits and d.Traits.Rolls or 0) > 0 or any(d, function(it) return it.trait ~= nil end) end },
	{ id = "m_evo", kind = "walk", market = true, prompt = "OpenEvolution", pos = Vector3.new(-52, 9, 72), window = "King Kai • Evolution", title = "EVOLUTION ITEM FOUND",
		text = "King Kai uses it to give a fighter a stronger form. He lives next to the Market.",
		ready = function(d)
			for _, n in pairs(d.EvoItems or {}) do
				if n > 0 then return true end
			end
			return false
		end,
		used = function(d) return any(d, function(it) return (it.evo or 0) > 0 or (it.evoP or 1) > 1 end) end },
	{ id = "m_shiny", kind = "bag", tab = "Fighters", title = "5 SAME FIGHTERS",
		text = "Five same fighters can become one Shiny fighter that earns more Ki. Open your Inventory.", last = "Choose the fighter you have 5 times and press Fuse.",
		ready = function(d)
			local n = {}
			return any(d, function(it)
				if (it.variant or "Normal") ~= "Normal" or it.lock then return false end
				n[it.id] = (n[it.id] or 0) + 1
				return n[it.id] >= 5
			end)
		end,
		used = veteran },
}

G.Ids = { capsule = true }
for _, m in ipairs(G.Milestones) do G.Ids[m.id] = true end
for _, h in pairs(G.Windows) do G.Ids[h.id] = true end
for _, h in ipairs(G.Places) do G.Ids[h.id] = true end

return G
