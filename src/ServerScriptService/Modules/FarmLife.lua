-- ModuleScript: ServerScriptService/Modules/FarmLife
-- Farm-life sistemləri (konfiq: Shared/FarmLifeConfig). GameServer require edir, Init(ctx) ilə data/funksiyaları verir,
-- Actions cədvəlini öz Actions-una qatır və hook-ları çağırır:
--   MutMult(item)            itemIncome-da (item.mut)
--   IncomeMult(player, data) globalIncomeMult-da (Ki iksiri × dost bonusu)
--   Boost(data, stat)        luck / variantLuck / zenkai çarpanları
--   Tick(player, data)       income loop-da hər saniyə
--   Client(player, data)     DataUpdate.Life
-- Data: data.Life (tənbəl yaradılır), item.lock (kilid), item.mut (mutasiya).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local BadgeService = game:GetService("BadgeService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("FarmLifeConfig"))
local Config = require(Shared:WaitForChild("GameConfig"))
local TowerConfig = require(Shared:WaitForChild("TowerConfig"))
local ExtrasConfig = require(Shared:WaitForChild("ExtrasConfig"))
local SynergyConfig = require(Shared:WaitForChild("SynergyConfig"))
local GadgetConfig = require(Shared:WaitForChild("GadgetConfig"))

local M = {}
M.Actions = {}
local ctx -- Init-də: sessions, pushData, notify, incomePerSecond, refreshSlot, padHolder, teamPower, dataVersion

-- Redeem kodları (yalnız serverdə; client görmür). Böyük/kiçik hərf fərq etmir.
local CODES = {
	KAMEHAMEHA = { { kind = "ki", minutes = 10, min = 5000 }, { kind = "potion", id = "KiDrink", n = 1 } },
	OVER9000   = { { kind = "potion", id = "DivineWater", n = 1 }, { kind = "potion", id = "SacredWater", n = 1 } },
	SENZU      = { { kind = "senzu", n = 3 } },
	PORUNGA    = { { kind = "namek", n = 1 } },
	KIFIGHTER  = { { kind = "potion", id = "KiDrink", n = 2 }, { kind = "potion", id = "NamekWater", n = 1 } },
}

-- data.Life ------------------------------------------------------------------------
local function life(data)
	local L = data.Life
	if type(L) ~= "table" then
		L = {}
		data.Life = L
	end
	for _, k in ipairs({ "Potions", "Boosts", "Codes", "Ach" }) do
		if type(L[k]) ~= "table" then L[k] = {} end
	end
	L.Namek = math.max(0, math.floor(tonumber(L.Namek) or 0))
	L.PorungaAt = tonumber(L.PorungaAt) or 0
	L.Porunga = tonumber(L.Porunga) or 0
	L.Play = tonumber(L.Play) or 0
	L.Mutations = tonumber(L.Mutations) or 0
	L.PotionsUsed = tonumber(L.PotionsUsed) or 0
	if type(L.M) ~= "table" then L.M = {} end
	return L
end
M.Life = life

-- sayğaclar (missiya / nailiyyət) --------------------------------------------------
local function countKeys(t)
	local n = 0
	for _ in pairs(t or {}) do n += 1 end
	return n
end

function M.Stat(data, stat: string): number
	local L = life(data)
	if stat == "hatch" then return data.CubesOpened or 0
	elseif stat == "tower" then return data.Weapons and data.Weapons.Wins or 0
	elseif stat == "earned" or stat == "total" then return data.TotalEarned or 0
	elseif stat == "aura" then return data.Auras and data.Auras.Rolls or 0
	elseif stat == "trait" then return data.Traits and data.Traits.Rolls or 0
	elseif stat == "play" then return math.floor(L.Play / 60)
	elseif stat == "mutate" or stat == "mutateAll" then return L.Mutations
	elseif stat == "potion" then return L.PotionsUsed
	elseif stat == "discovered" then return countKeys(data.Discovered)
	elseif stat == "towerBest" then return data.Tower and data.Tower.Best or 0
	elseif stat == "boosts" then return data.Rebirths or 0
	elseif stat == "porunga" then return L.Porunga
	elseif stat == "fusions" then
		local n = 0
		for _, it in pairs(data.Inventory) do if it.parts then n += 1 end end
		return n
	end
	local kind, arg = string.match(stat, "^(%a+):(%w+)$")
	if kind == "ownMut" or kind == "ownVariant" then
		for _, it in pairs(data.Inventory) do
			if (kind == "ownMut" and C.HasMut(it, arg)) or (kind == "ownVariant" and it.variant == arg) then return 1 end
		end
	end
	return 0
end

-- mükafat ---------------------------------------------------------------------------
local mysteryRng = Random.new()
local grant

-- ❓ Sirli Kapsul: C.Mystery cədvəlindən bir roll. secret = təsadüfi Secret fighter (Normal)
local function rollMystery(player: Player, data, lines)
	local total = 0
	for _, m in ipairs(C.Mystery) do total += m.chance end
	local pick = mysteryRng:NextNumber() * total
	local chosen = C.Mystery[#C.Mystery]
	for _, m in ipairs(C.Mystery) do
		pick -= m.chance
		if pick <= 0 then chosen = m break end
	end
	if chosen.secret then
		local ids = {}
		for _, f in ipairs(Config.Fighters) do
			if f.rarity == "Secret" and not f.fusion and not f.exclusive then table.insert(ids, f.id) end
		end
		local id = ids[mysteryRng:NextInteger(1, #ids)]
		local name = ctx.giveFighter(player, data, id, "Normal")
		table.insert(lines, "🌈 JACKPOT! " .. name)
		pcall(ctx.notify, player, "❓ Mystery Capsule JACKPOT: " .. name .. "!", "success")
	else
		for _, l in ipairs(grant(player, data, chosen.rewards)) do table.insert(lines, l) end
	end
end

grant = function(player: Player, data, rewards): { string }
	local L = life(data)
	local lines = {}
	for _, r in ipairs(rewards) do
		if r.kind == "ki" then
			local v = math.floor(math.max(r.min or 0, ctx.incomePerSecond(player, data) * 60 * (r.minutes or 0)) * (tonumber(r.mult) or 1))
			data.Coins += v
			data.TotalEarned += v
			table.insert(lines, "💰 " .. Config.FormatKi(v, player) .. " Ki")
		elseif r.kind == "potion" and C.PotionById[r.id] then
			L.Potions[r.id] = (L.Potions[r.id] or 0) + (r.n or 1)
			table.insert(lines, C.RewardText(r))
		elseif r.kind == "dballs" then
			data.DragonBalls = (data.DragonBalls or 0) + r.n
			table.insert(lines, C.RewardText(r))
		elseif r.kind == "namek" then
			L.Namek += r.n
			table.insert(lines, C.RewardText(r))
		elseif r.kind == "senzu" then
			data.Senzu = math.min(TowerConfig.Senzu.max, (data.Senzu or 0) + r.n)
			table.insert(lines, C.RewardText(r))
		elseif r.kind == "shards" then
			data.Traits.Shards = (data.Traits.Shards or 0) + r.n
			table.insert(lines, C.RewardText(r))
		elseif r.kind == "capsule" then
			-- oyunçunun açdığı ən yaxşı kapsul (TotalEarned-ə görə)
			local name = ctx.giveCapsule(player, data, r.n or 1)
			table.insert(lines, "🎁 " .. (r.n or 1) .. "x " .. tostring(name))
		elseif r.kind == "mystery" then
			for _ = 1, (r.n or 1) do rollMystery(player, data, lines) end
		elseif r.kind == "fighter" and Config.FighterById[r.id] then
			local name = ctx.giveFighter(player, data, r.id, r.variant or "Normal")
			table.insert(lines, "⭐ " .. name)
		end
	end
	return lines
end
M.Grant = grant -- GameServer API "GrantRewards" (DailyRewardsServer)

-- Boosts -------------------------------------------------------------------------------
function M.Boost(data, stat: string): number
	local L = data and data.Life
	if type(L) ~= "table" or type(L.Boosts) ~= "table" then return 1 end
	local now = os.time()
	local mult = 1
	for id, untilT in pairs(L.Boosts) do
		local p = C.PotionById[id]
		if p and p.stat == stat and (tonumber(untilT) or 0) > now then mult *= p.mult end
	end
	return mult
end

function M.MutMult(item): number
	return C.MutMult(item)
end

-- Z Fighters Bond: serverdəki dost sayı (attr "Bond")
local friendCache: { [string]: boolean } = {}
local function pairKey(a: number, b: number): string
	return a < b and (a .. ":" .. b) or (b .. ":" .. a)
end
local function recountBond()
	local list = Players:GetPlayers()
	for _, p in ipairs(list) do
		local n = 0
		for _, o in ipairs(list) do
			if o ~= p then
				local k = pairKey(p.UserId, o.UserId)
				if friendCache[k] == nil then
					local ok, res = pcall(p.IsFriendsWith, p, o.UserId)
					friendCache[k] = ok and res == true
				end
				if friendCache[k] then n += 1 end
			end
		end
		p:SetAttribute("Bond", math.min(n, C.Bond.max))
	end
end

function M.BondMult(player: Player): number
	return 1 + C.Bond.per * (tonumber(player:GetAttribute("Bond")) or 0)
end

function M.IncomeMult(player: Player, data): number
	-- DailyBonus: Daily Login seriya bonusu (DailyRewardsServer atributu, 0..0.3)
	local daily = math.clamp(tonumber(player:GetAttribute("DailyBonus")) or 0, 0, 0.5)
	return M.Boost(data, "ki") * M.BondMult(player) * (1 + daily)
end

-- Missions --------------------------------------------------------------------------------
local function missionGoal(def, weekly: boolean, income: number): number
	local g = weekly and def.weekly or def.daily
	if def.goalKi then return math.max(g * 1000, math.floor(income * 60 * g)) end
	return g
end

local function resetMissions(player: Player, data)
	local L = life(data)
	local MS = L.M
	local now = os.time()
	local day, week = C.DayNum(now), C.WeekNum(now)
	local income = ctx.incomePerSecond(player, data)
	if MS.Day ~= day then
		MS.Day = day
		MS.D = {}
		for _, id in ipairs(C.Pick(day * 7 + 1, C.MissionsPer)) do
			local def = C.MissionById[id]
			MS.D[id] = { base = M.Stat(data, def.stat), goal = missionGoal(def, false, income), done = false }
		end
		MS.DAll = false
	end
	if MS.Week ~= week then
		MS.Week = week
		MS.W = {}
		for _, id in ipairs(C.Pick(week * 13 + 5, C.MissionsPer)) do
			local def = C.MissionById[id]
			MS.W[id] = { base = M.Stat(data, def.stat), goal = missionGoal(def, true, income), done = false }
		end
		MS.WAll = false
	end
end

local function missionView(data, set)
	local out = {}
	for id, m in pairs(set or {}) do
		local def = C.MissionById[id]
		if def then
			local prog = math.max(0, M.Stat(data, def.stat) - (m.base or 0))
			table.insert(out, { id = id, prog = math.min(prog, m.goal), goal = m.goal, done = m.done == true })
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

function M.Actions.MissionClaim(player, data, weekly, id)
	resetMissions(player, data)
	local MS = life(data).M
	local set = weekly and MS.W or MS.D
	local m = set and set[tostring(id)]
	local def = C.MissionById[tostring(id)]
	if not m or not def then return { ok = false, msg = "Mission not found" } end
	if m.done then return { ok = false, msg = "Already claimed" } end
	if M.Stat(data, def.stat) - (m.base or 0) < m.goal then return { ok = false, msg = "Not finished yet" } end
	m.done = true
	local lines = grant(player, data, weekly and C.WeeklyReward or C.DailyReward)
	-- hamısı bitəndə bonus
	local all = true
	for _, x in pairs(set) do if not x.done then all = false end end
	local allKey = weekly and "WAll" or "DAll"
	if all and not MS[allKey] then
		MS[allKey] = true
		for _, l in ipairs(grant(player, data, weekly and C.WeeklyAllReward or C.DailyAllReward)) do table.insert(lines, l) end
		ctx.notify(player, "🐢 Master Roshi: " .. (weekly and "Weekly" or "Daily") .. " training complete! Bonus earned.", "success")
	end
	return { ok = true, lines = lines }
end

-- Achievements -----------------------------------------------------------------------------
function M.Actions.AchievementClaim(player, data, id)
	local L = life(data)
	local a = C.AchById[tostring(id)]
	if not a then return { ok = false, msg = "Unknown achievement" } end
	if L.Ach[a.id] then return { ok = false, msg = "Already claimed" } end
	if M.Stat(data, a.stat) < a.goal then return { ok = false, msg = "Not unlocked yet" } end
	L.Ach[a.id] = true
	local lines = grant(player, data, a.reward)
	if a.badge ~= 0 then
		task.spawn(pcall, BadgeService.AwardBadge, BadgeService, player.UserId, a.badge)
	end
	return { ok = true, lines = lines }
end

-- Playtime gifts (GÜNDƏLIK) -------------------------------------------------------------------
-- data.Life.PT = { D = gün nömrəsi (UTC), S = bu gün oynanan saniyə, G = { ["i"] = true } açılmış hədiyyələr }.
-- Çıxıb-girəndə itmir, 00:00 UTC-də yeni gün başlayır: sabah qayıtmaq üçün səbəb.
local function playDay(data)
	local L = life(data)
	local today = C.DayNum(os.time())
	local pt = L.PT
	if type(pt) ~= "table" or pt.D ~= today then
		pt = { D = today, S = 0, G = {} }
		L.PT = pt
	end
	pt.S = math.max(0, tonumber(pt.S) or 0)
	if type(pt.G) ~= "table" then pt.G = {} end
	return pt
end

function M.Actions.PlaytimeClaim(player, data, index)
	index = math.floor(tonumber(index) or 0)
	local g = C.Playtime[index]
	if not g then return { ok = false, msg = "Gift not found" } end
	local pt = playDay(data)
	if pt.G[tostring(index)] then return { ok = false, msg = "Already opened today" } end
	if pt.S < g.min * 60 then return { ok = false, msg = "Not ready yet" } end
	pt.G[tostring(index)] = true
	return { ok = true, lines = grant(player, data, { g.reward }) }
end

-- Potions ----------------------------------------------------------------------------------------
function M.Actions.PotionUse(player, data, id)
	local L = life(data)
	local p = C.PotionById[tostring(id)]
	if not p then return { ok = false, msg = "Unknown potion" } end
	if (L.Potions[p.id] or 0) <= 0 then return { ok = false, msg = "You have no " .. p.name } end
	local now = os.time()
	local cur = math.max(now, tonumber(L.Boosts[p.id]) or 0)
	if cur - now + p.secs > C.PotionMaxSecs then return { ok = false, msg = "That boost is already stacked to the max" } end
	L.Potions[p.id] -= 1
	if L.Potions[p.id] <= 0 then L.Potions[p.id] = nil end
	L.Boosts[p.id] = cur + p.secs
	L.PotionsUsed += 1
	return { ok = true, name = p.name }
end

-- Codes ---------------------------------------------------------------------------------------------
function M.Actions.CodeRedeem(player, data, code)
	code = string.upper(string.gsub(tostring(code or ""), "%s", ""))
	local rewards = CODES[code]
	if not rewards then return { ok = false, msg = "Invalid code" } end
	local L = life(data)
	if L.Codes[code] then return { ok = false, msg = "Code already used" } end
	L.Codes[code] = true
	return { ok = true, lines = grant(player, data, rewards) }
end

-- Fighter Lock + Sell Junk ----------------------------------------------------------------------------
function M.Actions.LockFighter(player, data, uid, on)
	local item = data.Inventory[tostring(uid)]
	if not item then return { ok = false, msg = "Fighter not found" } end
	item.lock = (on == true) or nil
	return { ok = true, locked = item.lock == true }
end

-- kilidsiz, pad / Training / Chamber-də olmayan, Normal, trait/silah/fusion/evolution olmayan, rarity <= maxOrder
local function isJunk(player: Player, data, uid: string, item, maxOrder: number): boolean
	if item.lock or item.parts or item.kiId or item.trait or item.weapon or item.mut or (type(item.muts) == "table" and #item.muts > 0) then return false end
	if Config.ScaleMult(item.scale) > 1 or (tonumber(item.majin) or 0) > 0 then return false end
	if ctx.isTradeBusy and ctx.isTradeBusy(player, uid) then return false end
	if type(data.Expeditions) == "table" then
		for _, exp in pairs(data.Expeditions) do
			if type(exp) == "table" and type(exp.uids) == "table" then
				for _, u in ipairs(exp.uids) do if tostring(u) == uid then return false end end
			end
		end
	end
	if (item.variant or "Normal") ~= "Normal" or (item.zk or 0) > 0 or (item.htcY or 0) > 0 then return false end
	for _, t in ipairs({ data.Placed, data.Training or {}, data.Chamber or {} }) do
		for _, u in pairs(t) do if u == uid then return false end end
	end
	local f = Config.FighterById[item.id]
	local r = f and Config.RarityById[f.rarity]
	return r ~= nil and r.order <= maxOrder
end

function M.Actions.SellJunk(player, data, maxOrder, confirm)
	maxOrder = math.clamp(math.floor(tonumber(maxOrder) or 2), 1, 4) -- Epic-ə qədər
	local list, total = {}, 0
	for uid, item in pairs(data.Inventory) do
		if isJunk(player, data, uid, item, maxOrder) then
			table.insert(list, uid)
			total += Config.GetSellValue(item.id, item.level, item.variant)
		end
	end
	if #list == 0 then return { ok = false, msg = "No junk to sell (locked, placed, variant, trait and weapon fighters are kept)" } end
	if not confirm then return { ok = true, preview = true, count = #list, value = total } end
	for _, uid in ipairs(list) do data.Inventory[uid] = nil end
	data.Coins += total
	return { ok = true, count = #list, value = total }
end

-- Mutations (Multi-Mutation Stacking + Gadget & Synergy hooks) ---------------------------------------------
local function setPadMut(player: Player, slot: string, item: any?)
	local holder = ctx.padHolder(player, slot)
	if not holder then return end
	if type(item) == "table" then
		local ids = C.ParseMuts(item)
		item.muts = #ids > 0 and ids or nil
		item.mut = #ids > 0 and table.concat(ids, ",") or nil
		holder:SetAttribute("Mut", item.mut)
	else
		holder:SetAttribute("Mut", item)
	end
end

local function mutate(player: Player, data, slot: string, item, m): boolean
	if not C.ApplyMut(item, m.id) then return false end
	life(data).Mutations += 1
	setPadMut(player, slot, item)
	local f = Config.FighterById[item.id]
	local stackCount = #(item.muts or {})
	local stackNote = stackCount > 1 and (" [" .. stackCount .. "x STACK -> x" .. string.format("%.2g", C.MutMult(item)) .. " Ki!]") or (" (x" .. m.mult .. " Ki)")
	ctx.notify(player, ("%s %s mutated: %s%s!"):format(m.icon, f and f.name or "Fighter", m.name, stackNote), "success")
	return true
end

local function skyEvent(): string?
	local id = workspace:GetAttribute("SKY_Event")
	if not id or id == "" then return nil end
	if workspace:GetServerTimeNow() >= (workspace:GetAttribute("SKY_Until") or 0) then return nil end
	return id
end

local function canTakeMut(item, m): boolean
	local cur = C.HasSlotMut(item, m.slot or "weather")
	if cur and cur.mult >= m.mult then return false end
	local isSaiyan = ExtrasConfig.SaiyanZenkai.ids[item.id] == true
	if m.saiyan and not isSaiyan then return false end
	if m.nonSaiyan and isSaiyan then return false end
	if m.needsWeather and C.HasSlotMut(item, "weather") == nil then return false end
	return true
end

local mutRng = Random.new()
local function rollMutations()
	local ev = skyEvent()
	local nowT = os.time()
	for player, data in pairs(ctx.sessions) do
		local syn = SynergyConfig.Evaluate(data.Placed, data.Inventory)
		local changed = false
		for slot, uid in pairs(data.Placed) do
			local item = data.Inventory[uid]
			if item then
				local wing = SynergyConfig.WingOfSlot[slot] or 1
				local gad = GadgetConfig.ActiveOnWing(data.Gadgets, wing, nowT)
				local synSlot = syn.slots[slot]
				local chanceMult = (gad and gad.mutMult or 1) * (synSlot and synSlot.mutMult or 1)
				if ev and C.MutsByEvent[ev] then
					for _, m in ipairs(C.MutsByEvent[ev]) do
						if canTakeMut(item, m) and mutRng:NextNumber() < m.chance * chanceMult then
							if mutate(player, data, slot, item, m) then changed = true break end
						end
					end
				end
				if gad and gad.artificialMoon and ev ~= "FullMoon" and C.MutsByEvent["FullMoon"] then
					for _, m in ipairs(C.MutsByEvent["FullMoon"]) do
						if canTakeMut(item, m) and mutRng:NextNumber() < m.chance * 1.15 * (synSlot and synSlot.mutMult or 1) then
							if mutate(player, data, slot, item, m) then changed = true break end
						end
					end
				end
				local hasGodLink = synSlot and synSlot.links and synSlot.links.GodRealm
				if ev and ((gad and gad.godKi) or hasGodLink) then
					local gm = C.MutById.GodKi
					if gm and canTakeMut(item, gm) and mutRng:NextNumber() < gm.chance * chanceMult then
						if mutate(player, data, slot, item, gm) then changed = true end
					end
				end
			end
		end
		if changed then ctx.pushData(player) end
	end
end

-- Porunga ------------------------------------------------------------------------------------------------
local function bestPlaced(data, filter)
	local best, bestSlot, bestV = nil, nil, -1
	for slot, uid in pairs(data.Placed) do
		local item = data.Inventory[uid]
		if item and (not filter or filter(item)) then
			local v = Config.ItemBaseIncome(item)
			if v > bestV then best, bestSlot, bestV = item, slot, v end
		end
	end
	return best, bestSlot
end

local PorungaFX
function M.Actions.PorungaWish(player, data, wishes)
	local L = life(data)
	local P = C.Porunga
	if L.Namek < P.need then return { ok = false, msg = "You need " .. P.need .. " Namek Dragon Balls" } end
	local wait = L.PorungaAt + P.cooldown - os.time()
	if wait > 0 then return { ok = false, msg = ("Porunga is resting... %dm left"):format(math.ceil(wait / 60)) } end
	if type(wishes) ~= "table" then return { ok = false, msg = "Pick 3 wishes" } end
	local picked, seen = {}, {}
	for _, w in ipairs(wishes) do
		w = tostring(w)
		if C.WishById[w] and not seen[w] then seen[w] = true table.insert(picked, w) end
	end
	if #picked ~= P.wishes then return { ok = false, msg = "Pick " .. P.wishes .. " different wishes" } end
	if seen.Eternal and not bestPlaced(data) then return { ok = false, msg = "Place a fighter on your farm for the Eternal wish" } end
	L.Namek -= P.need
	L.PorungaAt = os.time()
	L.Porunga += 1
	local lines = {}
	for _, w in ipairs(picked) do
		if w == "Eternal" then
			local item, slot = bestPlaced(data)
			if item then
				mutate(player, data, slot, item, C.MutById.Eternal)
				local f = Config.FighterById[item.id]
				table.insert(lines, "🐉 " .. (f and f.name or "Fighter") .. " is ETERNAL")
			end
		elseif w == "VariantUp" then
			local item, slot = bestPlaced(data, function(it) return Config.NextVariant(it.variant) ~= nil end)
			if item then
				local nv = Config.NextVariant(item.variant)
				item.variant = nv.id
				ctx.refreshSlot(player, slot)
				if item.mut or item.muts then setPadMut(player, slot, item) end
				local f = Config.FighterById[item.id]
				table.insert(lines, "✨ " .. (f and f.name or "Fighter") .. " -> " .. nv.id)
			else
				for _, l in ipairs(grant(player, data, { { kind = "shards", n = 30 } })) do table.insert(lines, l) end
			end
		elseif w == "Potions" then
			local r = {}
			for _, p in ipairs(C.Potions) do table.insert(r, { kind = "potion", id = p.id, n = 2 }) end
			for _, l in ipairs(grant(player, data, r)) do table.insert(lines, l) end
		elseif w == "Riches" then
			for _, l in ipairs(grant(player, data, { { kind = "ki", minutes = 90, min = 50000 } })) do table.insert(lines, l) end
		elseif w == "Shards" then
			for _, l in ipairs(grant(player, data, { { kind = "shards", n = 30 } })) do table.insert(lines, l) end
		elseif w == "Senzu" then
			for _, l in ipairs(grant(player, data, { { kind = "senzu", n = 5 } })) do table.insert(lines, l) end
		end
	end
	if PorungaFX then PorungaFX:FireAllClients(player.UserId, player.DisplayName) end
	for _, o in ipairs(Players:GetPlayers()) do
		if o ~= player then ctx.notify(o, "🐉 " .. player.DisplayName .. " summoned PORUNGA with the Namek Dragon Balls!", "info") end
	end
	return { ok = true, lines = lines }
end

-- Namek top drop (Tower boss / Invasion və s.)
function M.AddPotion(data, potionId: string, n: number): boolean
	local p = C.PotionById[tostring(potionId)]
	if not p or (tonumber(n) or 0) <= 0 then return false end
	local L = life(data)
	L.Potions[p.id] = (L.Potions[p.id] or 0) + math.floor(n)
	return true
end

function M.AddNamek(player: Player, data, n: number, why: string?)
	n = math.max(0, math.floor(n))
	if n <= 0 then return end
	life(data).Namek += n
	ctx.notify(player, ("🟢 +%d Namek Dragon Ball%s%s"):format(n, n > 1 and "s" or "", why and (" (" .. why .. ")") or ""), "success")
end

local towerRng = Random.new()
M.TowerNamekChance = { mini = 0.08, boss = 0.2 }
function M.OnTowerWin(player: Player, data, kind: string?)
	local ch = kind and M.TowerNamekChance[kind]
	if ch and towerRng:NextNumber() < ch then M.AddNamek(player, data, 1, "Tower") end
end

-- Tick / Client ----------------------------------------------------------------------------------------------
function M.Tick(player: Player, data)
	local L = life(data)
	L.Play += 1
	local pt = playDay(data)
	pt.S += 1
	if L.Play % 30 == 0 then resetMissions(player, data) end
	-- bitmiş boostları sil
	local now = os.time()
	for id, t in pairs(L.Boosts) do
		if (tonumber(t) or 0) <= now then L.Boosts[id] = nil end
	end
end

function M.Client(player: Player, data)
	local L = life(data)
	resetMissions(player, data)
	local ach = {}
	for _, a in ipairs(C.Achievements) do
		ach[a.id] = { prog = math.min(M.Stat(data, a.stat), a.goal), claimed = L.Ach[a.id] == true }
	end
	local pt = playDay(data)
	local claimed = {}
	for i in pairs(pt.G) do claimed[tostring(i)] = true end
	local now = os.time()
	return {
		Potions = L.Potions,
		Boosts = L.Boosts,
		Namek = L.Namek,
		PorungaReady = L.PorungaAt + C.Porunga.cooldown,
		Play = pt.S, -- bu gün oynanan saniyə (günlük hədiyyələr)
		PlayClaimed = claimed,
		Daily = missionView(data, L.M.D),
		Weekly = missionView(data, L.M.W),
		DailyAll = L.M.DAll == true,
		WeeklyAll = L.M.WAll == true,
		DayEnds = C.DayEnds(now),
		WeekEnds = C.WeekEnds(now),
		Ach = ach,
		Bond = tonumber(player:GetAttribute("Bond")) or 0,
		Links = SynergyConfig.Evaluate(data.Placed, data.Inventory).counts,
	}
end

-- Admin (AdminService.Life -> API AdminLife) -------------------------------------------------------------------
function M.Admin(player: Player, data, mode: string)
	local L = life(data)
	if mode == "potions" then
		for _, p in ipairs(C.Potions) do L.Potions[p.id] = (L.Potions[p.id] or 0) + 3 end
	elseif mode == "namek" then
		L.Namek += 7
		L.PorungaAt = 0
	elseif mode == "playtime" then
		playDay(data).S = 200 * 60
	elseif mode == "mutate" then
		local n = 0
		for slot, uid in pairs(data.Placed) do
			local item = data.Inventory[uid]
			if item then
				local pool = {}
				for _, m in ipairs(C.Mutations) do
					if canTakeMut(item, m) then table.insert(pool, m) end
				end
				if #pool > 0 and mutate(player, data, slot, item, pool[mutRng:NextInteger(1, #pool)]) then
					n += 1
				end
			end
		end
		return { ok = true, msg = n .. " fighters mutated (click again to stack!)" }
	elseif mode == "clearMut" then
		for slot, uid in pairs(data.Placed) do
			local item = data.Inventory[uid]
			if item then item.mut, item.muts = nil, nil setPadMut(player, slot, nil) end
		end
	elseif mode == "missions" then
		resetMissions(player, data)
		for _, set in ipairs({ L.M.D or {}, L.M.W or {} }) do
			for id, m in pairs(set) do
				local def = C.MissionById[id]
				if def then m.base = M.Stat(data, def.stat) - m.goal end
			end
		end
	elseif mode == "missionsReset" then
		L.M = {}
		resetMissions(player, data)
	elseif mode == "reset" then
		data.Life = nil
	else
		return { ok = false, msg = "Unknown mode" }
	end
	return { ok = true, msg = "Life: " .. mode }
end

-- Leaderboards: server top 10-u workspace.Leaderboard atributlarına (Data_<key>, JSON), hər oyunçunun öz yerini isə
-- Player atributlarına (LBRank_<key>, LBVal_<key>) yazır. Görünüş və növbə: StarterPlayerScripts.DragonBoard ----------
local BOARDS = {
	{ key = "TotalEarned", title = "TOP KI EARNERS", unit = " Ki", get = function(data) return math.floor(data.TotalEarned or 0) end },
	{ key = "Power", title = "STRONGEST TEAMS", unit = " Power", get = function(data) return math.floor(ctx.teamPower(data)) end },
	{ key = "TowerBest", title = "INFINITY TOWER", unit = " floor", get = function(data) return data.Tower and data.Tower.Best or 0 end },
	{ key = "Boosts", title = "MOST ZENKAI BOOSTS", unit = " boosts", get = function(data) return data.Rebirths or 0 end },
}
local nameCache = {}
local function nameFor(userId: number): string
	if nameCache[userId] then return nameCache[userId] end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	name = ok and name or ("Player " .. userId)
	nameCache[userId] = name
	return name
end

local function boardLoop()
	local published = game.PlaceId ~= 0
	for _, b in ipairs(BOARDS) do
		if published then
			local ok, st = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "KiFighterFarm_" .. b.key .. "_v" .. ctx.dataVersion)
			if ok then b.store = st end
		end
		b.entries = {}
	end
	local function publish(b)
		local model = workspace:FindFirstChild("Leaderboard")
		if model then model:SetAttribute("Data_" .. b.key, game:GetService("HttpService"):JSONEncode(b.entries)) end
		for player, data in pairs(ctx.sessions) do
			player:SetAttribute("LBVal_" .. b.key, b.get(data))
			player:SetAttribute("LBRank_" .. b.key, b.ranks[player.UserId] or 0) -- 0 = ilk 100-də deyil
		end
	end
	local function refresh()
		for _, b in ipairs(BOARDS) do
			local entries = {}
			local ranks = {}
			local got = false
			if b.store then
				for player, data in pairs(ctx.sessions) do
					pcall(b.store.SetAsync, b.store, "u_" .. player.UserId, b.get(data))
				end
				local ok, pages = pcall(b.store.GetSortedAsync, b.store, false, 100)
				if ok and pages then
					got = true
					local place = 0
					for _, it in ipairs(pages:GetCurrentPage()) do
						local uid = tonumber(string.match(it.key, "%d+"))
						if uid then
							place += 1
							ranks[uid] = place
							if place <= 10 then table.insert(entries, { uid = uid, name = nameFor(uid), value = it.value }) end
						end
					end
				end
			end
			if not got then
				for player, data in pairs(ctx.sessions) do
					table.insert(entries, { uid = player.UserId, name = player.DisplayName, value = b.get(data) })
				end
				table.sort(entries, function(a, c) return a.value > c.value end)
				for i, e in ipairs(entries) do ranks[e.uid] = i end
				while #entries > 10 do table.remove(entries) end
			end
			b.entries = entries
			b.ranks = ranks
			publish(b)
		end
	end
	while true do
		local ok, err = pcall(refresh)
		if not ok then warn("[FarmLife] leaderboard refresh:", err) end
		-- yeni qoşulan oyunçu 60 saniyə gözləməsin: LBVal hələ yoxdursa tez yenilə
		local waited, limit = 0, published and 60 or 10
		repeat
			waited += task.wait(5)
			local fresh = false
			for player in pairs(ctx.sessions) do
				if player:GetAttribute("LBVal_TotalEarned") == nil then fresh = true end
			end
		until waited >= limit or (fresh and waited >= (published and 20 or 5))
	end
end

-- Init -------------------------------------------------------------------------------------------------------------
function M.Init(c)
	ctx = c
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	PorungaFX = remotes:FindFirstChild("PorungaSummon") or Instance.new("RemoteEvent")
	PorungaFX.Name = "PorungaSummon"
	PorungaFX.Parent = remotes

	local function added(p: Player)
		task.spawn(recountBond)
	end
	Players.PlayerAdded:Connect(added)
	for _, p in ipairs(Players:GetPlayers()) do added(p) end
	Players.PlayerRemoving:Connect(function(p)
		task.defer(recountBond)
	end)

	task.spawn(function()
		while true do
			task.wait(C.RollEvery)
			pcall(rollMutations)
		end
	end)
	task.spawn(boardLoop)
end

return M
