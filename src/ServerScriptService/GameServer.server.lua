-- src-managed: Ki Fighter Farm - server
-- Kapsul alınır -> inventara düşür (açılmır). Kapsulu boş pad-a qoy -> nadirliyə görə taymer (1-30 dəq) -> bitəndə fighter çıxır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local CapsuleTimers = require(Shared:WaitForChild("CapsuleTimers"))
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local Quests = require(Shared:WaitForChild("QuestConfig")) -- Goku kontraktları (QuestUI client-də)
local TowerConfig = require(Shared:WaitForChild("TowerConfig")) -- Infinity Tower (TowerUI client-də)
local SkyEventConfig = require(Shared:WaitForChild("SkyEventConfig")) -- server-wide sky events (SkyEvents.server.lua)
local IndexRewardConfig = require(Shared:WaitForChild("IndexRewardConfig")) -- Index completion rewards (Action IndexClaim)
local AuraConfig = require(Shared:WaitForChild("AuraConfig")) -- Aura Shop (AuraUI client-də)
local ZenkaiConfig = require(Shared:WaitForChild("ZenkaiConfig")) -- Zenkai bar / boost / skill tree (ZenkaiUI client-də)
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig")) -- Weapon Shop / silahlar (WeaponUI client-də)
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local CapsuleStock = require(Shared:WaitForChild("CapsuleStock")) -- kapsul stoku (5 dəqiqədə yenilənir) -- silahların 3D modeli (Tool + fighter əli)
local BlessingConfig = require(Shared:WaitForChild("BlessingConfig")) -- hər 30 dəq server boost (BlessingUI client-də)
local TraitConfig = require(Shared:WaitForChild("TraitConfig")) -- Trait Shop (TraitUI client-də)
local TrainingConfig = require(Shared:WaitForChild("TrainingConfig")) -- Training Yard (TrainingUI client-də)
local PlotTraining = require(Shared:WaitForChild("PlotTraining")) -- hər plotun öz Training Yard-ı
local ShenronConfig = require(Shared:WaitForChild("ShenronConfig")) -- 7 Dragon Ball -> Shenron arzusu (ShenronUI client-də)
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig")) -- King Kai Evolution (EvolutionUI client-də)
local FusionConfig = require(Shared:WaitForChild("FusionConfig")) -- Piccolo Fusion: cütlər, xərc, nəticə (FusionUI client-də)
local TimeChamberConfig = require(Shared:WaitForChild("TimeChamberConfig")) -- Time Chamber illəri (TimeChamber.client.lua)
local ExtrasConfig = require(Shared:WaitForChild("ExtrasConfig")) -- Dragon Radar / Kaioken / Nimbus / Gravity Room (ExtrasUI client-də)
local SynergyConfig = require(Shared:WaitForChild("SynergyConfig")) -- Z-Squad Pad Synergies (SynergyFX client-də)
local GadgetConfig = require(Shared:WaitForChild("GadgetConfig")) -- Capsule Corp Plot Gadgets (GadgetUI client-də)
local ExpeditionConfig = require(Shared:WaitForChild("ExpeditionConfig")) -- Saiyan Space Pod Expeditions (ExpeditionUI client-də)
local MajinConfig = require(Shared:WaitForChild("MajinConfig")) -- Babidi's Hardcore Majin Altar (MajinUI client-də)
local FarmLifeConfig = require(Shared:WaitForChild("FarmLifeConfig"))
local FarmLife = require(script.Parent:WaitForChild("Modules"):WaitForChild("FarmLife")) -- mutasiya / iksir / missiya / Porunga / kilid (FarmLifeUI client-də)
local TradeMarket = require(script.Parent:WaitForChild("Modules"):WaitForChild("TradeMarket")) -- Faza 3B: CoastMarket Zeni Booths & Barter (TradeUI client-də)
local HttpService = game:GetService("HttpService")

-- Fighter nüsxəsinin gəliri: səviyyə + variant + rank + fighter Zenkai + silah + trait + mutasiya + Majin
local function itemIncome(item): number
	return Config.ItemBaseIncome(item) * RankConfig.Mult(item.rank) * ZenkaiConfig.FighterIncomeMult(item.zk)
		* WeaponConfig.KiMult(item.weapon) * TraitConfig.KiMult(item.trait) * FarmLife.MutMult(item) * MajinConfig.KiMult(item.majin)
end

-- Remotes -------------------------------------------------------------------
local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local function remote(class, name)
	local r = remotes:FindFirstChild(name) or Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end

local RequestFn: RemoteFunction = remote("RemoteFunction", "Request")
local DataEvent: RemoteEvent = remote("RemoteEvent", "DataUpdate")
local NotifyEvent: RemoteEvent = remote("RemoteEvent", "Notify")
local RevealEvent: RemoteEvent = remote("RemoteEvent", "CapsuleRevealed") -- pad-da kapsul açılanda reveal kartı

-- Data store ----------------------------------------------------------------
local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("KiFighterFarm_v" .. Config.DataVersion)
	end)
	if ok then store = result else warn("[KFF] DataStore unavailable, progress will not save:", result) end
end

local sessions: { [Player]: any } = {}
local plotOf: { [Player]: Model } = {}
local lastRequest: { [Player]: { [string]: number } } = {} -- [Player][action] = os.clock(); hər action öz throttle-ı var
local passesOf: { [Player]: { [string]: boolean } } = {}
local noSave: { [Player]: boolean } = {} -- yükləmə alınmayıbsa saxlama YOX (boş data real saxlanışın üstünə yazılmasın)

-- Session lock: data._Lock = { job, t }. Başqa server kilidi tutubsa gözləyirik (o, çıxışda saxlayıb buraxır),
-- STEAL_TRIES-dən sonra kilidi götürürük; köhnə server artıq kilidin sahibi olmadığı üçün üstünə yaza bilmir.
local SERVER_ID = game.JobId ~= "" and game.JobId or ("studio-" .. HttpService:GenerateGUID(false))
local LOCK_TTL = 300 -- autosave (90s) kilidi yeniləyir; bundan köhnə kilid ölü serverindir
local LOCK_TRIES, LOCK_WAIT = 10, 4
local STEAL_TRIES = RunService:IsStudio() and 2 or 7 -- Studio crash-dan qalan kilidi tez götür

do
	local problems = Config.Validate()
	for _, p in ipairs(problems) do warn("[KFF] Config problem: " .. p) end
end

local function defaultData()
	return {
		Coins = Config.StartingCurrency,
		Zeni = 0, -- Faza 3B: inflyasiyadan qorunan ticarət valyutası (💎 Zeni)
		TotalEarned = 0,
		CubesOpened = 0,
		Rebirths = 0,
		NextUid = 1,
		Inventory = {}, -- [uid string] = { id = fighterId, level = n, variant = "Normal" }
		Placed = {},    -- [slot string] = uid string
		Capsules = {},  -- [uid string] = capsuleId (alınıb, hələ pad-a qoyulmayıb)
		Eggs = {},      -- [slot string] = { cap = capsuleId, readyAt = os.time() } (pad-da taymerdə)
		Discovered = {}, -- [fighterId] = true
		ConveyorLevel = 1,
		UnlockedSlots = Config.StartingSlots,
		Floor2 = false, -- 2-ci mərtəbə açılıbmı (Pad9..16)
		Upgrades = {}, -- [upgradeKey] = level
		RankPity = {}, -- [rankId] = rolls since last (Rankings stendi)
		DragonBalls = 0, -- xəritədən toplanır, rank roll üçün xərclənir
		Quest = { Index = 1, Progress = 0 }, -- Goku kontraktı (Progress yalnız "event" növü üçün)
		Tower = { Highest = 0, Cycle = 1 }, -- Infinity Tower: keçilmiş ən yüksək mərtəbə, dövr (200-dən sonra artır)
		Auras = { Owned = {}, Pity = 0, Rolls = 0 },
		-- Aura Shop: Equipped = auraId (yoxdursa nil)
		Zenkai = { Points = 0, Earned = 0, Tree = {} }, RankPoints = 0, -- Zenkai: xərclənməmiş / ümumi qazanılan pointlər, skill səviyyələri (Rebirths = boost sayı)
		-- Silahlar: Owned = [id] = say (taxılanlar da daxil), Seen = heç olmasa bir dəfə alınıb, Wins = tower qələbələri,
		-- Stock = cari 15 dəq pəncərəsində alınanlar, Secret = verilmiş secret silahlar. Fighterdə: item.weapon = id
		Weapons = { Owned = {}, Seen = {}, Wins = 0, Stock = { Window = 0, Bought = {} }, Secret = {} },
		-- Trait Shop: Shards = Trait Shard, Pity = PityTier-dən bəri reroll sayı. Fighterdə: item.trait = id
		Traits = { Shards = 0, Pity = 0, Rolls = 0 },
		Training = {}, -- Training Yard: ["1".."3"] = uid (məşq edən fighterlər)
		Senzu = TowerConfig.Senzu.start, -- Senzu Bean (Tower KO-nu sağaldır)
		EvoItems = {}, -- King Kai Evolution: [itemId] = say (boss drop-ları)
		Chamber = {}, -- Time Chamber: ["1".."2"] = uid (içəridə məşq edən fighterlər; il = item.htcY)
	}
end

local function loadData(player: Player)
	local data
	if store then
		local loaded, errors = false, 0
		for attempt = 1, LOCK_TRIES do
			if not player.Parent then break end
			local locked, got = false, nil
			local ok, err = pcall(function()
				store:UpdateAsync("u_" .. player.UserId, function(old)
					local lock = type(old) == "table" and old._Lock
					if type(lock) == "table" and lock.job ~= SERVER_ID
						and os.time() - (tonumber(lock.t) or 0) < LOCK_TTL and attempt < STEAL_TRIES then
						locked = true
						return nil -- yazma: başqa server hələ saxlayır
					end
					locked = false
					local v = type(old) == "table" and old or {}
					v._Lock = { job = SERVER_ID, t = os.time() }
					got = v
					return v
				end)
			end)
			if ok and not locked then
				data = got
				loaded = true
				if attempt >= STEAL_TRIES then warn("[KFF] " .. player.Name .. ": köhnə session kilidi götürüldü") end
				break
			end
			if not ok then
				errors += 1
				warn("[KFF] Load failed for", player.Name, "(attempt " .. errors .. ")", err)
				if errors >= 3 then break end
			end
			if attempt < LOCK_TRIES then task.wait(ok and LOCK_WAIT or 1.5) end
		end
		if not loaded then
			-- boş data ilə oynamaq olar, amma çıxanda real saxlanışın üstünə yazılmamalıdır
			noSave[player] = true
			warn("[KFF] " .. player.Name .. ": data yüklənmədi, bu sessiya SAXLANMAYACAQ")
		end
	else
		noSave[player] = true
	end
	local d = defaultData()
	if type(data) == "table" then
		for k, v in pairs(data) do d[k] = v end
	end
	d._Lock = nil
	if type(d.Capsules) ~= "table" then d.Capsules = {} end
	if type(d.Eggs) ~= "table" then d.Eggs = {} end
	if type(d.RankPity) ~= "table" then d.RankPity = {} end
	d.DragonBalls = math.max(0, math.floor(tonumber(d.DragonBalls) or 0))
	d.Zeni = math.max(0, math.floor(tonumber(d.Zeni) or 0))
	if type(d.Quest) ~= "table" then d.Quest = { Index = 1, Progress = 0 } end
	d.Quest.Index = math.max(1, math.floor(tonumber(d.Quest.Index) or 1))
	d.Quest.Progress = math.max(0, math.floor(tonumber(d.Quest.Progress) or 0))
	if type(d.Tower) ~= "table" then d.Tower = { Highest = 0, Cycle = 1 } end
	d.Tower.Highest = math.clamp(math.floor(tonumber(d.Tower.Highest) or 0), 0, TowerConfig.MaxFloor)
	-- Best = bu dövrdə ən yüksək keçilmiş mərtəbə (uduzanda Highest 0 olur, Best qalır: ilk keçid bonusları təkrar farm olunmasın)
	d.Tower.Best = math.clamp(math.max(math.floor(tonumber(d.Tower.Best) or 0), d.Tower.Highest), 0, TowerConfig.MaxFloor)
	d.Tower.Cycle = math.max(1, math.floor(tonumber(d.Tower.Cycle) or 1))
	if type(d.Tower.Downed) ~= "table" then d.Tower.Downed = {} end -- KO fighter-lər: uid -> bərpa vaxtı (os.time)
	d.Senzu = math.clamp(math.floor(tonumber(d.Senzu) or TowerConfig.Senzu.start), 0, TowerConfig.Senzu.max)
	d.ShenronAt = math.max(0, tonumber(d.ShenronAt) or 0) -- son Shenron arzusu (os.time)
	-- lore əlavələri (ExtrasConfig)
	d.Radar = d.Radar == true or nil
	d.Nimbus = d.Nimbus == true or nil
	d.Kaioken = math.clamp(math.floor(tonumber(d.Kaioken) or 0), 0, #ExtrasConfig.Kaioken.Levels)
	d.GravityLevel = math.clamp(math.floor(tonumber(d.GravityLevel) or 1), 1, #ExtrasConfig.Gravity.Levels)
	do
		local old = type(d.EvoItems) == "table" and d.EvoItems or {}
		d.EvoItems = {}
		for id, n in pairs(old) do
			n = math.floor(tonumber(n) or 0)
			if EvolutionConfig.ItemById[id] and n > 0 then d.EvoItems[id] = n end
		end
	end
	if type(d.Auras) ~= "table" then d.Auras = {} end
	if type(d.Auras.Owned) ~= "table" then d.Auras.Owned = {} end
	for id in pairs(d.Auras.Owned) do
		if not AuraConfig.ById[id] then d.Auras.Owned[id] = nil end
	end
	d.Auras.Pity = math.max(0, math.floor(tonumber(d.Auras.Pity) or 0))
	d.Auras.Rolls = math.max(0, math.floor(tonumber(d.Auras.Rolls) or 0))
	d.Auras.PeakIncome = math.max(0, tonumber(d.Auras.PeakIncome) or 0)
	if not (d.Auras.Equipped and d.Auras.Owned[d.Auras.Equipped]) then d.Auras.Equipped = nil end
	if type(d.Zenkai) ~= "table" then d.Zenkai = {} end
	d.RankPoints = math.max(0, math.floor(tonumber(d.RankPoints) or 0))
	d.Zenkai.Points = math.max(0, math.floor(tonumber(d.Zenkai.Points) or 0))
	d.Zenkai.Earned = math.max(0, math.floor(tonumber(d.Zenkai.Earned) or 0))
	if type(d.Zenkai.Tree) ~= "table" then d.Zenkai.Tree = {} end
	for key, lvl in pairs(d.Zenkai.Tree) do
		local s = ZenkaiConfig.SkillByKey[key]
		if not s then d.Zenkai.Tree[key] = nil else d.Zenkai.Tree[key] = math.clamp(math.floor(tonumber(lvl) or 0), 0, s.max) end
	end
	d.Rebirths = math.max(0, math.floor(tonumber(d.Rebirths) or 0))
	-- sanity: drop unknown fighters / broken placements
	for uid, item in pairs(d.Inventory) do
		if type(item) ~= "table" or not Config.FighterById[item.id] then
			d.Inventory[uid] = nil
		else
			if not Config.VariantById[item.variant or ""] then
				item.variant = "Normal"
			end
			if not RankConfig.ById[item.rank or ""] then
				item.rank = "E"
			end
			item.zk = math.clamp(math.floor(tonumber(item.zk) or 0), 0, ZenkaiConfig.FighterMax)
			item.zxp = math.max(0, math.floor(tonumber(item.zxp) or 0))
			if item.trait ~= nil and not TraitConfig.ById[item.trait] then item.trait = nil end
			-- King Kai Evolution: gəlir mənbəyi (kiId) + çarpanlar
			if item.kiId ~= nil and not Config.FighterById[item.kiId] then item.kiId = nil end
			item.kiMult = item.kiId and math.clamp(tonumber(item.kiMult) or 1, 1, 10) or nil
			item.evoP = tonumber(item.evoP) and math.clamp(item.evoP, 1, 100) or nil
			item.fuseUntil, item.fuseRole = nil, nil -- köhnə müvəqqəti fusion
			do -- fusion uniti: Split üçün saxlanan valideynlər
				local p = item.parts
				local function valid(x) return type(x) == "table" and Config.FighterById[x.id] ~= nil end
				if p ~= nil and not (type(p) == "table" and valid(p.a) and (p.b == nil or valid(p.b))) then item.parts = nil end
			end
			local y = math.floor(tonumber(item.htcY) or 0) -- Time Chamber illəri
			item.htcY = y > 0 and math.min(y, TimeChamberConfig.MaxYears) or nil
			-- fighterə özəl pity: rp = rank pity, tp = trait pity
			if type(item.rp) == "table" then
				for k, v in pairs(item.rp) do item.rp[k] = math.max(0, math.floor(tonumber(v) or 0)) end
			else
				item.rp = nil
			end
			-- tp = { [tier] = n } (köhnə rəqəm formatı Legendary sayğacına çevrilir)
			local tp = TraitConfig.PityOf(item)
			item.tp = {}
			for _, p in ipairs(TraitConfig.Pity) do item.tp[p.tier] = math.max(0, math.floor(tonumber(tp[p.tier]) or 0)) end
			-- Multi-Mutation, Latent Scale & Majin normallaşdırması
			local mutIds = FarmLifeConfig.ParseMuts(item)
			item.muts = #mutIds > 0 and mutIds or nil
			item.mut = #mutIds > 0 and table.concat(mutIds, ",") or nil
			item.scale = tonumber(item.scale) and math.clamp(tonumber(item.scale) :: number, 0.85, 2.5) or nil
			local mj = math.floor(tonumber(item.majin) or 0)
			item.majin = (mj == 1 or mj == 2) and mj or nil
		end
	end
	d.Fusion = nil -- köhnə müvəqqəti fusion
	if type(d.Traits) ~= "table" then d.Traits = {} end
	for _, k in ipairs({ "Shards", "Pity", "Rolls" }) do
		d.Traits[k] = math.max(0, math.floor(tonumber(d.Traits[k]) or 0))
	end
	-- silahlar: naməlum id-ləri at, taxılan say sahib olunandan çox olmasın
	if type(d.Weapons) ~= "table" then d.Weapons = {} end
	local wp = d.Weapons
	for _, k in ipairs({ "Owned", "Seen", "Secret" }) do
		if type(wp[k]) ~= "table" then wp[k] = {} end
		for id in pairs(wp[k]) do
			if not WeaponConfig.ById[id] then wp[k][id] = nil end
		end
	end
	for id, n in pairs(wp.Owned) do
		n = math.max(0, math.floor(tonumber(n) or 0))
		wp.Owned[id] = n > 0 and n or nil
	end
	wp.Wins = math.max(0, math.floor(tonumber(wp.Wins) or 0))
	if type(wp.Stock) ~= "table" or type(wp.Stock.Bought) ~= "table" then wp.Stock = { Window = 0, Bought = {} } end
	local used = {}
	for _, item in pairs(d.Inventory) do
		local id = item.weapon
		if id ~= nil then
			used[id] = (used[id] or 0) + 1
			if not WeaponConfig.ById[id] or used[id] > (wp.Owned[id] or 0) then item.weapon = nil end
		end
	end
	for slot, uid in pairs(d.Placed) do
		if not d.Inventory[uid] then d.Placed[slot] = nil end
	end
	-- Training Yard: yalnız "1".."Slots" açarları, mövcud və təkrarsız uid-lər
	do
		local old = type(d.Training) == "table" and d.Training or {}
		d.Training = {}
		local seen = {}
		for i = 1, TrainingConfig.Slots do
			local uid = old[tostring(i)]
			if type(uid) == "string" and d.Inventory[uid] and not seen[uid] then
				seen[uid] = true
				d.Training[tostring(i)] = uid
			end
		end
	end
	-- Time Chamber: yalnız "1".."Slots", mövcud və təkrarsız uid-lər
	do
		local old = type(d.Chamber) == "table" and d.Chamber or {}
		d.Chamber = {}
		local seen = {}
		for i = 1, TimeChamberConfig.Slots do
			local uid = old[tostring(i)]
			if type(uid) == "string" and d.Inventory[uid] and not seen[uid] then
				seen[uid] = true
				d.Chamber[tostring(i)] = uid
			end
		end
	end
	for uid, capId in pairs(d.Capsules) do
		if not Config.CapsuleById[capId] then d.Capsules[uid] = nil end
	end
	for slot, egg in pairs(d.Eggs) do
		if type(egg) ~= "table" or not Config.CapsuleById[egg.cap] or type(egg.readyAt) ~= "number" or d.Placed[slot] then
			d.Eggs[slot] = nil
		end
	end
	local highest = Config.StartingSlots
	for slot in pairs(d.Placed) do highest = math.max(highest, tonumber(slot) or 0) end
	for slot in pairs(d.Eggs) do highest = math.max(highest, tonumber(slot) or 0) end
	d.UnlockedSlots = math.clamp(math.max(d.UnlockedSlots or Config.StartingSlots, highest), 1, Config.SlotsPerPlot)
	d.Floor2 = d.Floor2 == true or d.UnlockedSlots >= Config.FloorSlots
	-- Capsule Corp Gadgets normallaşdırması
	do
		local g = type(d.Gadgets) == "table" and d.Gadgets or {}
		local owned, placed = {}, {}
		if type(g.Owned) == "table" then
			for id, n in pairs(g.Owned) do
				n = math.floor(tonumber(n) or 0)
				if GadgetConfig.ById[id] and n > 0 then owned[id] = math.min(n, GadgetConfig.MaxStackOwned) end
			end
		end
		local nowT = os.time()
		if type(g.Placed) == "table" then
			for wStr, entry in pairs(g.Placed) do
				local w = tonumber(wStr)
				if w and w >= 1 and w <= 4 and type(entry) == "table" and GadgetConfig.ById[tostring(entry.id or "")] and (tonumber(entry.untilT) or 0) > nowT then
					placed[tostring(w)] = { id = tostring(entry.id), untilT = math.floor(tonumber(entry.untilT) :: number) }
				end
			end
		end
		d.Gadgets = { Owned = owned, Placed = placed }
	end
	-- Space Pod Expeditions normallaşdırması
	do
		local oldExp = type(d.Expeditions) == "table" and d.Expeditions or {}
		d.Expeditions = {}
		local busy = {}
		for _, u in pairs(d.Placed) do busy[tostring(u)] = true end
		for _, u in pairs(d.Training) do busy[tostring(u)] = true end
		for _, u in pairs(d.Chamber) do busy[tostring(u)] = true end
		for i = 1, #ExpeditionConfig.PodSlots do
			local key = tostring(i)
			local e = oldExp[key]
			if type(e) == "table" and ExpeditionConfig.ById[tostring(e.planet or "")] and type(e.uids) == "table" then
				local uids = {}
				for _, u in ipairs(e.uids) do
					u = tostring(u)
					if d.Inventory[u] and not busy[u] and #uids < ExpeditionConfig.MaxSquad then
						busy[u] = true
						table.insert(uids, u)
					end
				end
				if #uids > 0 then
					d.Expeditions[key] = { planet = tostring(e.planet), uids = uids, endsAt = math.floor(tonumber(e.endsAt) or os.time()) }
				end
			end
		end
	end
	return d
end

-- release = true: çıxışda kilidi burax. Kilid başqa serverə keçibsə yazmırıq (dupe/rollback olmasın).
-- data verilməsə yalnız kilid buraxılır (yükləmə vaxtı çıxan oyunçu).
-- Qaytarır: true = DataStore-a yazıldı (ProcessReceipt bunu gözləyir)
local function writeData(player: Player, data, release: boolean?): boolean
	if not store or noSave[player] then return false end
	local lost = false
	local ok, err = pcall(function()
		store:UpdateAsync("u_" .. player.UserId, function(old)
			local lock = type(old) == "table" and old._Lock
			if type(lock) == "table" and lock.job ~= SERVER_ID then
				lost = true
				return nil
			end
			lost = false
			local v = data and table.clone(data) or (type(old) == "table" and old) or {}
			v._Lock = (not release) and { job = SERVER_ID, t = os.time() } or nil
			return v
		end)
	end)
	if not ok then warn("[KFF] Save failed for", player.Name, err) return false end
	if lost then
		noSave[player] = true
		warn("[KFF] " .. player.Name .. ": session kilidi başqa serverdədir, saxlama dayandırıldı")
		if not release and player.Parent then
			task.defer(function()
				player:Kick("Your data was opened in another server. Please rejoin.")
			end)
		end
	end
	return not lost
end

local function saveData(player: Player, release: boolean?): boolean
	local data = sessions[player]
	if not data then return false end
	return writeData(player, data, release)
end

local function releaseLock(player: Player)
	writeData(player, nil, true)
end

-- Helpers -------------------------------------------------------------------
-- Temporary boosts handed out by EventsServer (Gravity Dome training).
local function eventIncomeMult(player: Player): number
	local untilT = player:GetAttribute("TrainBoostUntil") or 0
	local blessing = BlessingConfig.Mult("ki")
	if untilT > os.time() then return (player:GetAttribute("TrainBoostMult") or 1) * blessing end
	return blessing
end

-- Broly's Wrath (boss qələbəsi): aktivdirsə 2x (KI, drop, rankings, speed, damage). Atribut: WrathUntil (os.time)
local function wrathMult(player: Player): number
	if os.time() < (tonumber(player:GetAttribute("WrathUntil")) or 0) then
		return require(Shared:WaitForChild("LegendaryBossConfig")).Wrath.mult
	end
	return 1
end

-- Kaioken (ExtrasConfig): aktivdirsə Tower / boss Power çarpanı. Atributlar: KaiokenUntil (os.time), KaiokenLvl
local function kaiokenMult(player: Player): number
	if os.time() < (tonumber(player:GetAttribute("KaiokenUntil")) or 0) then
		local lv = ExtrasConfig.Kaioken.Levels[tonumber(player:GetAttribute("KaiokenLvl")) or 0]
		return lv and lv.mult or 1
	end
	return 1
end

local function globalIncomeMult(player: Player, data): number
	local upgradeMult = 1 + Config.UpgradeBonus("Income", (data.Upgrades or {}).Income or 0)
	-- Index: hər 10 kəşf edilmiş fighter üçün Ki ×1.1 (cumulative)
	local discovered = 0
	for _ in pairs(data.Discovered or {}) do discovered += 1 end
	local indexMult = 1.1 ^ math.floor(discovered / 10)
	local auraMult = AuraConfig.Stat(data.Auras and data.Auras.Equipped, "ki")
	local zenkaiMult = ZenkaiConfig.KiMult(data.Zenkai and data.Zenkai.Tree)
	-- Budokai saga-ları: hər keçilmiş saga həmişəlik +SagaKiBonus
	local sagas = 0
	for _ in pairs(data.Sagas or {}) do sagas += 1 end
	zenkaiMult *= 1 + TowerConfig.SagaKiBonus * sagas
	-- Beerus (Beerus.server.lua): razı qalsa +, Hakai olsa - (müvəqqəti, atributlar BeerusMult / BeerusUntil = os.time)
	if os.time() < (tonumber(player:GetAttribute("BeerusUntil")) or 0) then
		zenkaiMult *= tonumber(player:GetAttribute("BeerusMult")) or 1
	end
	-- Sky events (SkyEvents.server.lua): server-wide Ki boost while active
	zenkaiMult *= SkyEventConfig.Mult()
	return Config.IncomeScale * Config.GetIncomeMultiplier(passesOf[player]) * Config.GetRebirthMultiplier(data.Rebirths) * eventIncomeMult(player) * upgradeMult * auraMult * zenkaiMult * wrathMult(player) * indexMult * ((tonumber(data.KiBoostUntil) or 0) > os.time() and 2 or 1) -- 2x Ki dev product * FarmLife.IncomeMult(player, data)
end

-- Verilmiş pad slotu üçün Z-Squad Synergy + Wing Gadget Ki çarpanı
local function slotKiMult(data, syn, slot: string, nowT: number): number
	local st = syn and syn.slots and syn.slots[slot]
	local synMult = st and st.kiMult or 1
	local wing = SynergyConfig.WingOfSlot[slot] or 1
	local gad = GadgetConfig.ActiveOnWing(data.Gadgets, wing, nowT)
	local gadMult = 1 + (gad and gad.kiBonus or 0)
	return synMult * gadMult
end

local function expeditionUids(data): { [string]: boolean }
	local out = {}
	if type(data.Expeditions) == "table" then
		for _, exp in pairs(data.Expeditions) do
			if type(exp) == "table" and type(exp.uids) == "table" then
				for _, u in ipairs(exp.uids) do out[tostring(u)] = true end
			end
		end
	end
	return out
end

local function incomePerSecond(player: Player, data): number
	local total = 0
	local placedItems = {}
	local syn = SynergyConfig.Evaluate(data.Placed, data.Inventory)
	local nowT = os.time()
	for slot, uid in pairs(data.Placed) do
		local item = data.Inventory[uid]
		if item then
			total += itemIncome(item) * slotKiMult(data, syn, slot, nowT)
			table.insert(placedItems, item)
		end
	end
	total *= TraitConfig.TeamKiMult(placedItems) -- Team Spirit / Overlord
	return math.floor(total * globalIncomeMult(player, data))
end

-- Hər fighterə ümumi çarpanlar (team bonusu xaric): Trait Team Spirit hesabı incomePerSecond-dədir
function fighterStats(player: Player, data, item): (number, number)
	local f = Config.FighterById[item.id]
	local ki = itemIncome(item) * globalIncomeMult(player, data)
	local pw = 0
	if f then
		-- Tower ilə eyni düstur (level, variant, rank, Zenkai, silah, trait) + Damage Boost
		pw = TowerConfig.ItemPower(item) * (1 + Config.UpgradeBonus("Damage", (data.Upgrades or {}).Damage or 0))
	end
	return math.floor(ki), math.floor(pw)
end

local function slotOfUid(data, uid: string): string?
	for slot, u in pairs(data.Placed) do
		if u == uid then return slot end
	end
	return nil
end

local function countKeys(t): number
	local n = 0
	for _ in pairs(t) do n += 1 end
	return n
end

-- Index kitabı: fighter + variant kəşfi. Discovered[id] = true (köhnə), DiscoveredVariants[id][variant] = true (yeni).
local function markDiscovered(data, id: string, variant: string?): boolean
	local isNew = not data.Discovered[id]
	data.Discovered[id] = true
	data.DiscoveredVariants = data.DiscoveredVariants or {}
	local dv = data.DiscoveredVariants[id] or {}
	data.DiscoveredVariants[id] = dv
	dv[variant or "Normal"] = true
	return isNew
end

local function unlockedOf(data): number
	return math.clamp(data.UnlockedSlots or Config.StartingSlots, 1, Config.SlotsPerPlot)
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Quests ----------------------------------------------------------------------
-- Cari kontraktın vəziyyəti (QuestUI bunu DataUpdate.Quest kimi gözləyir)
local function questStatus(data)
	local q = data.Quest
	local def = Quests.Chain[q.Index]
	if not def then
		return { index = q.Index, cur = 0, goal = 1, done = false, total = #Quests.Chain }
	end
	local cur = 0
	if def.kind == "event" then
		cur = q.Progress or 0
	elseif def.kind == "placed" then
		cur = countKeys(data.Placed)
	elseif def.kind == "slots" then
		cur = unlockedOf(data)
	elseif def.kind == "upgrade" then
		cur = (data.Upgrades or {})[def.key] or 0
	elseif def.kind == "earned" then
		cur = math.floor(data.TotalEarned)
	elseif def.kind == "rarity" then
		for _, item in pairs(data.Inventory) do
			local f = Config.FighterById[item.id]
			local r = f and Config.RarityById[f.rarity]
			if r and r.order > cur then cur = r.order end
		end
	elseif def.kind == "tower" then
		local t = data.Tower or {}
		cur = math.max(tonumber(t.Best) or 0, tonumber(t.Highest) or 0)
	elseif def.kind == "boosts" then
		cur = tonumber(data.Rebirths) or 0
	elseif def.kind == "discovered" then
		cur = countKeys(data.Discovered)
	elseif def.kind == "level" then
		for _, item in pairs(data.Inventory) do
			if (item.level or 1) > cur then cur = item.level or 1 end
		end
	end
	return { index = q.Index, cur = cur, goal = def.goal, done = cur >= def.goal, total = #Quests.Chain }
end

-- "event" növlü kontrakt üçün sayğac (Capsule, Gravity, Raid, Tournament, Rift)
local function questEvent(data, event: string)
	local def = Quests.Chain[data.Quest.Index]
	if def and def.kind == "event" and def.event == event then
		data.Quest.Progress = (data.Quest.Progress or 0) + 1
	end
end

-- Əldə tutulan əşyalar (Backpack Tool-ları) -------------------------------------
-- Hər kapsul ("C"..uid), pad-a qoyulmamış hər fighter ("F"..uid) və taxılmamış hər silah nüsxəsi
-- ("W"..weaponId.."#"..n) oyunçunun Backpack-ində Tool olur.
-- Tool atributları: HeldKey, Sig (dəyişəndə Tool yenidən qurulur). Pad-a qoyma / silah taxma: HeldPlace.client.lua -> Actions.PlaceHeld.
local function toolSig(key: string, v): string
	if key:sub(1, 1) ~= "F" then
		return tostring(v)
	end
	return ("%s|%d|%s|%s"):format(v.id, v.level or 1, tostring(v.variant), tostring(v.rank))
end

local function weldAll(handle: BasePart, root: Instance)
	for _, p in ipairs(root:GetDescendants()) do
		if p:IsA("BasePart") and p ~= handle then
			p.Anchored = false
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = p
			w.Parent = handle
		end
	end
end

local function newHandle(size: Vector3): Part
	local h = Instance.new("Part")
	h.Name = "Handle"
	h.Size = size
	h.Transparency = 1
	h.CanCollide = false
	h.CanTouch = false
	h.CanQuery = false
	h.Massless = true
	return h
end

local function makeCapsuleTool(key: string, capId: string): Tool?
	local cube = Config.CapsuleById[capId]
	if not cube then return nil end
	local tool = Instance.new("Tool")
	tool.Name = cube.name
	tool.ToolTip = "Place on an empty pad to hatch"
	tool.CanBeDropped = false
	local h = newHandle(Vector3.new(1.8, 1.8, 1.8))
	h.Transparency = 0
	h.Shape = Enum.PartType.Ball
	h.Color = cube.color
	h.Material = Enum.Material.SmoothPlastic
	h.Parent = tool
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(0.3, 1.9, 1.9)
	band.CFrame = h.CFrame * CFrame.Angles(0, 0, math.pi / 2)
	band.Color = cube.accent or cube.color
	band.Material = Enum.Material.Neon
	band.Parent = tool
	weldAll(h, tool)
	local light = Instance.new("PointLight")
	light.Color = cube.accent or cube.color
	light.Range = 8
	light.Parent = h
	return tool
end

local function makeFighterTool(key: string, item): Tool?
	local def = Config.FighterById[item.id]
	if not def then return nil end
	local model = Builder.Build(item.id, item.level, CFrame.new(), item.variant, item.rank)
	if not model then return nil end
	CollectionService:RemoveTag(model, "KFF_Fighter")
	Builder.Pose(model)
	local info = model:FindFirstChild("Info")
	if info then info:Destroy() end
	model:ScaleTo(model:GetScale() * 0.42)
	model:PivotTo(CFrame.new())
	local tool = Instance.new("Tool")
	tool.Name = def.name .. " Lv" .. (item.level or 1)
	tool.ToolTip = "[" .. tostring(item.rank or "E") .. "] " .. def.name .. " - place it on a pad"
	tool.CanBeDropped = false
	local h = newHandle(Vector3.new(0.6, 0.6, 0.6))
	h.CFrame = CFrame.new(0, 0.9, 0) -- fighteri belindən tutur (ayaqlar Y=0)
	h.Parent = tool
	model.Parent = tool
	weldAll(h, model)
	return tool
end

-- Silah Tool-u: əldə irəli baxır (WeaponModels: tiyə +Y, Grip identity)
local WEAPON_TOOL_SCALE = 0.8
local function makeWeaponTool(key: string, id: string): Tool?
	local w = WeaponConfig.ById[id]
	if not w then return nil end
	local model = WeaponModels.Build(id)
	if not model then return nil end
	model:ScaleTo(WEAPON_TOOL_SCALE)
	model:PivotTo(CFrame.new())
	local tool = Instance.new("Tool")
	tool.Name = w.name
	tool.ToolTip = "[" .. w.tier .. "] " .. WeaponConfig.BonusText(w) .. " - walk to a fighter to equip"
	tool.CanBeDropped = false
	tool:SetAttribute("WeaponId", id)
	for _, c in ipairs(model:GetChildren()) do
		c.Parent = tool
	end
	model:Destroy()
	local h = tool:FindFirstChild("Handle") :: BasePart
	weldAll(h, tool)
	h.Anchored = false
	return tool
end

local function heldTools(player: Player): { Tool }
	local list = {}
	for _, container in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") and t:GetAttribute("HeldKey") then
					table.insert(list, t)
				end
			end
		end
	end
	return list
end

local HELD_WEAPONS = false
-- Inventory-dən "ələ götür" seçilmiş açarlar (oyunçu başına, sessiya boyu, yaddaşa yazılmır)
local handKeys: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" })
-- Backpack-i data ilə uyğunlaşdırır (yalnız fərqləri yaradır/silir)
local function syncTools(player: Player)
	local data = sessions[player]
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then return end
	local want = {}
	local placed = {}
	for _, u in pairs(data.Placed) do placed[u] = true end
	local inPod = expeditionUids(data)
	-- fighterlər həmişə Backpack-dədir (pad və ya ekspedisiyada olanlar xaric); kapsullar yalnız oyunçu "ələ götür" seçəndə
	for uid, item in pairs(data.Inventory) do
		if not placed[uid] and not inPod[uid] then want["F" .. uid] = item end
	end
	local hk = handKeys[player]
	if hk then
		local used = {}
		for _, item in pairs(data.Inventory) do
			if item.weapon then used[item.weapon] = (used[item.weapon] or 0) + 1 end
		end
		for k in pairs(hk) do
			local kind = k:sub(1, 1)
			local v = nil
			if kind == "C" then
				v = data.Capsules and data.Capsules[k:sub(2)]
			elseif kind == "W" then
				local id, n = k:match("^W(.-)#(%d+)$")
				local owned = data.Weapons and type(data.Weapons.Owned) == "table" and data.Weapons.Owned or {}
				if id and WeaponConfig.ById[id] and (tonumber(owned[id]) or 0) - (used[id] or 0) >= tonumber(n) then
					v = id
				end
			end
			if v then want[k] = v else hk[k] = nil end -- istifadə olunub / yoxdur -> açar silinir
		end
	end
	-- taxılmamış silah nüsxələri (HELD_WEAPONS = true olsa yenə Tool kimi verilir)
	local wp = data.Weapons
	if HELD_WEAPONS and wp and type(wp.Owned) == "table" then
		local used = {}
		for _, item in pairs(data.Inventory) do
			if item.weapon then used[item.weapon] = (used[item.weapon] or 0) + 1 end
		end
		for id, n in pairs(wp.Owned) do
			if WeaponConfig.ById[id] then
				for i = 1, math.max(0, (tonumber(n) or 0) - (used[id] or 0)) do
					want["W" .. id .. "#" .. i] = id
				end
			end
		end
	end
	local have = {}
	for _, t in ipairs(heldTools(player)) do
		local k = t:GetAttribute("HeldKey")
		local v = want[k]
		if v == nil or have[k] or t:GetAttribute("Sig") ~= toolSig(k, v) then
			t:Destroy()
		else
			have[k] = t
		end
	end
	-- sabit sıra: əvvəl kapsullar, sonra fighterlər (uid artan), sonra silahlar (tier azalan)
	local keys = {}
	for k in pairs(want) do
		if not have[k] then table.insert(keys, k) end
	end
	local KIND_ORDER = { C = 1, F = 2, W = 3 }
	table.sort(keys, function(a, b)
		local ka, kb = a:sub(1, 1), b:sub(1, 1)
		if ka ~= kb then return (KIND_ORDER[ka] or 9) < (KIND_ORDER[kb] or 9) end
		if ka == "W" then
			local oa, ob = WeaponConfig.ById[want[a]].order, WeaponConfig.ById[want[b]].order
			if oa ~= ob then return oa > ob end
			return a < b
		end
		return (tonumber(a:sub(2)) or 0) < (tonumber(b:sub(2)) or 0)
	end)
	local MAKERS = { C = makeCapsuleTool, F = makeFighterTool, W = makeWeaponTool }
	for _, k in ipairs(keys) do
		local ok, tool = pcall(MAKERS[k:sub(1, 1)], k, want[k])
		if ok and tool then
			tool:SetAttribute("HeldKey", k)
			tool:SetAttribute("Sig", toolSig(k, want[k]))
			tool.Parent = backpack
			if k:sub(1, 1) ~= "F" then
				-- inventardan ələ götürülmüş əşya: əldən buraxılanda (Backpack-ə qayıdanda) yenə inventara qayıdır
				local wasHeld = false
				tool:GetPropertyChangedSignal("Parent"):Connect(function()
					if tool.Parent and tool.Parent == player.Character then
						wasHeld = true
					elseif wasHeld and tool.Parent == player:FindFirstChildOfClass("Backpack") then
						local h = handKeys[player]
						if h then h[k] = nil end
						task.defer(tool.Destroy, tool)
					end
				end)
			end
		elseif not ok then
			warn("[KFF] tool build failed", k, tool)
		end
	end
end

-- Əldəki fighter Tool-larına Ki/s ("KiPS") və Power ("Power") atributları (HeldStats.client.lua göstərir)
do
	local _syncTools = syncTools
	syncTools = function(player: Player)
		_syncTools(player)
		local data = sessions[player]
		if not data then return end
		for _, t in ipairs(heldTools(player)) do
			local k = t:GetAttribute("HeldKey")
			local item = type(k) == "string" and k:sub(1, 1) == "F" and data.Inventory[k:sub(2)]
			if item then
				local ki, pw = fighterStats(player, data, item)
				t:SetAttribute("KiPS", ki)
				t:SetAttribute("Power", pw)
				local def = Config.FighterById[item.id]
				t:SetAttribute("FName", def and def.name or item.id)
				t:SetAttribute("Rarity", def and def.rarity or "")
				t:SetAttribute("Level", item.level or 1)
				t:SetAttribute("Rank", tostring(item.rank or "E"))
				t:SetAttribute("Variant", tostring(item.variant or "Normal"))
				t:SetAttribute("Zk", item.zk or 0)
				local tr = item.trait and TraitConfig.ById[item.trait]
				t:SetAttribute("TraitName", tr and (tr.icon .. " " .. tr.name .. " (" .. tr.tier .. ")") or "")
				local w = item.weapon and WeaponConfig.ById[item.weapon]
				t:SetAttribute("WeaponName", w and w.name or "")
			end
		end
	end
end

local function equipHeld(player: Player, key: string)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	for _, t in ipairs(heldTools(player)) do
		if t:GetAttribute("HeldKey") == key then
			hum:EquipTool(t)
			return
		end
	end
end

local function pushData(player: Player)
	local data = sessions[player]
	pcall(syncTools, player)
	if not data then return end
	local income = incomePerSecond(player, data)
	-- Ki səviyyəsi: DataUpdate-dən əvvəl yazılır ki, klient yeni rəqəmlərlə göstərsin
	local _, kiMult = Config.KiTier(data.TotalEarned)
	if player:GetAttribute("KiTierMult") ~= kiMult then player:SetAttribute("KiTierMult", kiMult) end
	-- pad-dakı yumurtaların qalan müddəti (klient öz saatından sayır)
	local now = os.time()
	local eggs = {}
	for slot, egg in pairs(data.Eggs) do
		eggs[slot] = { cap = egg.cap, remaining = math.max(0, egg.readyAt - now) }
	end
	DataEvent:FireClient(player, {
		Coins = data.Coins,
		Zeni = data.Zeni or 0,
		TotalEarned = data.TotalEarned,
		CubesOpened = data.CubesOpened,
		Rebirths = data.Rebirths,
		Discovered = data.Discovered,
		DiscoveredVariants = data.DiscoveredVariants or {},
		IndexClaimed = data.IndexClaimed or {},
		Inventory = data.Inventory,
		Placed = data.Placed,
		Capsules = data.Capsules,
		Eggs = eggs,
		Income = income,
		Owned = passesOf[player] or {},
		MaxInventory = Config.GetMaxInventory(passesOf[player]),
		PlotIndex = plotOf[player] and plotOf[player]:GetAttribute("PlotIndex") or 0,
		UnlockedSlots = unlockedOf(data),
		Floor2 = data.Floor2 == true,
		Upgrades = data.Upgrades or {},
		RankPity = data.RankPity or {},
		DragonBalls = data.DragonBalls or 0,
		Quest = questStatus(data),
		Tower = data.Tower,
		Auras = data.Auras,
		Zenkai = data.Zenkai,
		RankPoints = data.RankPoints or 0,
		TowerDowned = data.Tower and data.Tower.Downed or {},
		CapStock = (function()
			local w = CapsuleStock.Window(os.time())
			local st = data.CapStock or {}
			return { Stock = CapsuleStock.Stock(w), Bought = (st.Window == w) and (st.Bought or {}) or {}, Ends = CapsuleStock.WindowEnds(w) }
		end)(),
		Weapons = data.Weapons,
		Traits = data.Traits,
		Settings = data.Settings or {},
		Guide = data.Guide or {}, -- GuideCoach: göstərilmiş izahlar
		Training = data.Training or {},
		Senzu = data.Senzu or 0,
		ShenronReadyAt = (data.ShenronAt or 0) + ShenronConfig.Cooldown,
		EvoItems = data.EvoItems or {},
		Chamber = data.Chamber or {},
		Radar = data.Radar == true,
		Kaioken = data.Kaioken or 0,
		GravityLevel = data.GravityLevel or 1,
		FusionLearned = data.FusionLearned == true, -- Piccolo öyrədib
		Life = FarmLife.Client(player, data), -- FarmLifeUI
		Gadgets = data.Gadgets or { Owned = {}, Placed = {} },
		Expeditions = data.Expeditions or {},
		Nimbus =data.Nimbus == true or ((data.Quest and data.Quest.Index or 1) >= ExtrasConfig.Nimbus.questIndex),
	})
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls.Ki.Value = math.floor(math.min(data.Coins * kiMult, 9e18)) -- yalnız görüntü (Config.KiTiers)
		ls["Ki/s"].Value = math.floor(math.min(income * kiMult, 9e18))
	end
end

local function notify(player: Player, text: string, kind: string?)
	NotifyEvent:FireClient(player, text, kind or "info")
end

-- Plot visuals --------------------------------------------------------------
local function getPad(plot: Model, slot: string): BasePart?
	return plot.Pads:FindFirstChild("Pad" .. slot)
end

-- Kapsul Overcharge (Ki Resonance) mümkünlüyü
local MAX_EGG_CHARGE = 3
local function canEggSurge(egg, nowT: number): boolean
	if type(egg) ~= "table" then return false end
	if (tonumber(egg.charge) or 0) >= MAX_EGG_CHARGE then return false end
	if (egg.readyAt - nowT) <= 3 then return false end
	return nowT >= (tonumber(egg.nextSurgeAt) or 0)
end

-- Pad-da kapsul yumurtası + qalan vaxt (BillboardGui "Timer" hər saniyə yenilənir)
local function buildEgg(pad: BasePart, egg)
	local cube = Config.CapsuleById[egg.cap]
	local holder = Instance.new("Folder")
	holder.Name = "Egg"
	local nowT = os.time()
	local charge = tonumber(egg.charge) or 0
	holder:SetAttribute("Cap", egg.cap) -- CapsuleLife.client.lua: titrəmə və çatlar taymerə görə
	holder:SetAttribute("ReadyAt", egg.readyAt)
	holder:SetAttribute("Charge", charge)
	holder:SetAttribute("CanSurge", canEggSurge(egg, nowT))
	local shell = Instance.new("Part")
	shell.Name = "Shell"
	shell.Shape = Enum.PartType.Ball
	shell.Size = Vector3.new(2.6, 2.6, 2.6)
	shell.CFrame = CFrame.new(pad.Position + Vector3.new(0, pad.Size.Y / 2 + 1.6, 0))
	shell.Color = cube.color
	shell.Material = Enum.Material.SmoothPlastic
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = cube.accent
	light.Range = 6
	light.Brightness = 0.4
	light.Parent = shell

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 80)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 150
	bb.Parent = shell
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.Text = (charge > 0 and ("⚡x" .. charge .. " ") or "") .. cube.name
	title.TextColor3 = charge > 0 and Color3.fromRGB(255, 225, 85) or cube.accent
	title.TextStrokeTransparency = 0.3
	title.Parent = bb
	local timer = title:Clone()
	timer.Name = "Timer"
	timer.Position = UDim2.fromScale(0, 0.5)
	timer.Text = formatTime(egg.readyAt - nowT)
	timer.TextColor3 = Color3.fromRGB(255, 255, 255)
	timer.Parent = bb

	holder.Parent = pad
end

-- Fighterin qabağında, pad-ın üstündə uzununa yatan level-up paneli. Yazılar/düymələr client-də
-- (UpgradePads.client.lua) atributlardan qurulur: Slot, FighterId, Level, Variant, OwnerUserId.
local PANEL_DEPTH = 2.4 -- panelin əyilmiş üzünün hündürlüyü
local PANEL_TILT = math.rad(68) -- üst kənar fighterə tərəf yatır (90 = tam düz)
local PANEL_GAP = 1.4 -- pad-ın qabaq kənarından içəri məsafə
local function addPadUpgrade(plot: Model, pad: BasePart, holder: Folder, slot: string, item, look: Vector3)
	-- pad-ın istənilən istiqamətdə yarım uzunluğu (pad necə fırlanmış olsa da)
	local cf = pad.CFrame
	local function extent(dir: Vector3): number
		return math.abs(dir:Dot(cf.RightVector)) * pad.Size.X / 2
			+ math.abs(dir:Dot(cf.UpVector)) * pad.Size.Y / 2
			+ math.abs(dir:Dot(cf.LookVector)) * pad.Size.Z / 2
	end
	local flat = Vector3.new(look.X, 0, look.Z).Unit
	local side = flat:Cross(Vector3.yAxis)
	local width = math.clamp(extent(side) * 2 - 1.5, 6, 12) -- pad-ın eninə uzununa
	local PANEL_SIZE = Vector3.new(width, PANEL_DEPTH, 0.35)
	local topY = pad.Position.Y + pad.Size.Y / 2
	local base = pad.Position + flat * math.max(2.6, extent(flat) - PANEL_GAP)
	local pos = Vector3.new(base.X, topY + math.cos(PANEL_TILT) * PANEL_DEPTH / 2 + 0.2, base.Z)
	-- ön üz (-Z) oyunçuya (look) baxır, sonra fighterə tərəf yatır
	local panelCF = CFrame.lookAt(pos, pos + flat) * CFrame.Angles(PANEL_TILT, 0, 0)

	local panel = Instance.new("Part")
	panel.Name = "UpgradePanel"
	panel.Size = PANEL_SIZE
	panel.CFrame = panelCF
	panel.Color = Color3.fromRGB(34, 44, 72)
	panel.Material = Enum.Material.SmoothPlastic
	panel.Anchored = true
	panel.CanCollide = false
	panel.CanTouch = false
	panel.CastShadow = false
	panel:SetAttribute("Slot", slot)
	panel:SetAttribute("FighterId", item.id)
	panel:SetAttribute("Level", item.level)
	panel:SetAttribute("Variant", item.variant or "Normal")
	panel:SetAttribute("OwnerUserId", plot:GetAttribute("OwnerUserId") or 0)
	-- ChampionStatue.server.lua heykəli tam eyni qurur (rank aurası, trait, silah, mutasiya, evolution gücü)
	panel:SetAttribute("Rank", item.rank)
	panel:SetAttribute("Zk", item.zk)
	panel:SetAttribute("Weapon", item.weapon)
	panel:SetAttribute("Trait", item.trait)
	panel:SetAttribute("Mut", item.mut)
	panel:SetAttribute("KiId", item.kiId)
	panel:SetAttribute("KiMult", item.kiMult)
	panel:SetAttribute("EvoP", item.evoP)

	local rim = Instance.new("Part")
	rim.Name = "Rim"
	rim.Size = PANEL_SIZE + Vector3.new(0.3, 0.3, -0.1)
	rim.CFrame = panelCF * CFrame.new(0, 0, 0.1)
	rim.Color = item.level >= Config.MaxLevel and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(80, 200, 255)
	rim.Material = Enum.Material.Neon
	rim.Anchored = true
	rim.CanCollide = false
	rim.CanTouch = false
	rim.CanQuery = false
	rim.CastShadow = false
	rim.Parent = holder

	panel.Parent = holder
	CollectionService:AddTag(panel, "KFF_UpgradePanel")

end

-- Trait işarəsi: fighterin başının üstündə tier rəngli yüngül parıltı (yalnız pad-dakı modeldə)
local function addTraitFx(model: Model, trait: string?)
	local tr = TraitConfig.Get(trait)
	local head = model:FindFirstChild("Head")
	if not tr or not head then return end
	local att = Instance.new("Attachment")
	att.Name = "TraitFx"
	att.Position = Vector3.new(0, 2.1, 0)
	att.Parent = head
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(TraitConfig.TierColor(tr.id))
	pe.LightEmission = 0.6
	pe.Size = NumberSequence.new(0.3, 0.1)
	pe.Transparency = NumberSequence.new(0.2, 1)
	pe.Lifetime = NumberRange.new(0.9, 1.4)
	pe.Rate = 4
	pe.Speed = NumberRange.new(0.5, 1)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.Acceleration = Vector3.new(0, 1.2, 0)
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Parent = att
end

-- Capsule Corp Gadget Soketləri (4 qanad mərkəzində) --------------------------------------
local function ensureGadgetSockets(plot: Model)
	if not plot.PrimaryPart then return end
	for w, info in ipairs(SynergyConfig.Wings) do
		local name = "GadgetSocket" .. w
		local sock = plot:FindFirstChild(name) :: BasePart?
		if not sock then
			sock = Instance.new("Part")
			sock.Name = name
			sock.Shape = Enum.PartType.Cylinder
			sock.Size = Vector3.new(0.9, 5.4, 5.4)
			sock.CFrame = plot.PrimaryPart.CFrame * CFrame.new(info.rel.X, info.rel.Y - 0.55, info.rel.Z) * CFrame.Angles(0, 0, math.pi / 2)
			sock.Color = Color3.fromRGB(45, 58, 92)
			sock.Material = Enum.Material.Metal
			sock.Anchored = true
			sock.CanCollide = false
			sock.CanTouch = false
			sock.CanQuery = false
			sock:SetAttribute("Wing", w)

			local ring = Instance.new("Part")
			ring.Name = "Rim"
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(0.96, 5.75, 5.75)
			ring.CFrame = sock.CFrame
			ring.Color = Color3.fromRGB(70, 200, 255)
			ring.Material = Enum.Material.Neon
			ring.Transparency = 0.45
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanTouch = false
			ring.CanQuery = false
			ring.Parent = sock

			local bb = Instance.new("BillboardGui")
			bb.Name = "GadgetSign"
			bb.Size = UDim2.fromOffset(185, 44)
			bb.StudsOffset = Vector3.new(0, 4.8, 0)
			bb.MaxDistance = 80
			bb.LightInfluence = 0
			bb.Parent = sock
			local t1 = Instance.new("TextLabel")
			t1.Name = "Title"
			t1.Size = UDim2.new(1, 0, 0.56, 0)
			t1.BackgroundTransparency = 1
			t1.Font = Enum.Font.FredokaOne
			t1.TextScaled = true
			t1.TextColor3 = Color3.fromRGB(140, 225, 255)
			t1.Text = "🔧 CAPSULE SOCKET"
			local st1 = Instance.new("UIStroke"); st1.Thickness = 1.8; st1.Parent = t1
			t1.Parent = bb
			local t2 = t1:Clone()
			t2.Name = "Sub"
			t2.Position = UDim2.fromScale(0, 0.56)
			t2.Size = UDim2.new(1, 0, 0.44, 0)
			t2.TextColor3 = Color3.fromRGB(220, 230, 245)
			t2.Text = info.name
			t2.Parent = bb

			local pp = Instance.new("ProximityPrompt")
			pp.Name = "GadgetPrompt"
			pp.ActionText = "Capsule Gadgets"
			pp.ObjectText = info.name
			pp.HoldDuration = 0
			pp.MaxActivationDistance = 16
			pp.RequiresLineOfSight = false
			pp.KeyboardKeyCode = Enum.KeyCode.G
			pp.GamepadKeyCode = Enum.KeyCode.ButtonY
			pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			pp.Enabled = false
			pp.Parent = sock

			sock.Parent = plot
		end
	end
end

local function updateGadgetSockets(player: Player?, data, plotOverride: Model?)
	local plot = plotOverride or (player and plotOf[player])
	if not plot then return end
	ensureGadgetSockets(plot)
	local nowT = os.time()
	local hasOwner = player ~= nil and data ~= nil
	for w, info in ipairs(SynergyConfig.Wings) do
		local sock = plot:FindFirstChild("GadgetSocket" .. w) :: BasePart?
		if sock then
			local visible = (info.floor == 1) or (hasOwner and data.Floor2 == true)
			local rim = sock:FindFirstChild("Rim") :: BasePart?
			local sign = sock:FindFirstChild("GadgetSign") :: BillboardGui?
			local pp = sock:FindFirstChild("GadgetPrompt") :: ProximityPrompt?
			local def, left = nil, 0
			if hasOwner and visible then
				def, left = GadgetConfig.ActiveOnWing(data.Gadgets, w, nowT)
				if not def and data.Gadgets and data.Gadgets.Placed then
					data.Gadgets.Placed[tostring(w)] = nil
				end
			end
			sock.Transparency = visible and 0 or 1
			if rim then
				rim.Transparency = visible and (def and 0.15 or 0.55) or 1
				rim.Color = def and def.color or Color3.fromRGB(70, 200, 255)
			end
			local gid = def and def.id or ""
			local untilVal = (def and data.Gadgets.Placed[tostring(w)]) and data.Gadgets.Placed[tostring(w)].untilT or 0
			if sock:GetAttribute("GadgetId") ~= gid then sock:SetAttribute("GadgetId", gid) end
			if sock:GetAttribute("Until") ~= untilVal then sock:SetAttribute("Until", untilVal) end
			if sign then
				sign.Enabled = hasOwner and visible
				local title = sign:FindFirstChild("Title") :: TextLabel?
				local sub = sign:FindFirstChild("Sub") :: TextLabel?
				if title and sub then
					if def then
						title.Text = def.icon .. " " .. string.upper(def.name)
						title.TextColor3 = def.color
						sub.Text = formatTime(left) .. "  •  +" .. math.floor(def.kiBonus * 100 + 0.5) .. "% Ki"
					else
						title.Text = "🔧 GADGET SOCKET"
						title.TextColor3 = Color3.fromRGB(140, 225, 255)
						sub.Text = info.name .. " (Press G)"
					end
				end
			end
			if pp then
				pp.Enabled = hasOwner and visible
				pp.ActionText = def and ("Manage (" .. def.name .. ")") or "Place Gadget"
			end
		end
	end
end

function updateFighterKiLabels(player: Player, data)
	local plot = plotOf[player]
	if not plot then return end
	local mult = globalIncomeMult(player, data)
	local placedItems = {}
	for _, uid in pairs(data.Placed) do
		local item = data.Inventory[uid]
		if item then table.insert(placedItems, item) end
	end
	local team = TraitConfig.TeamKiMult(placedItems)
	local syn = SynergyConfig.Evaluate(data.Placed, data.Inventory)
	local edgesJson = HttpService:JSONEncode(syn.edges)
	if plot:GetAttribute("SynergyEdges") ~= edgesJson then
		plot:SetAttribute("SynergyEdges", edgesJson)
	end
	local nowT = os.time()
	for slot, uid in pairs(data.Placed) do
		local item = data.Inventory[uid]
		local pad = item and getPad(plot, slot)
		local holder = pad and pad:FindFirstChild("Fighter")
		local model = holder and holder:FindFirstChildWhichIsA("Model")
		local info = model and model:FindFirstChild("Info")
		if holder then
			local st = syn.slots[slot]
			local badge = SynergyConfig.BadgeText(st)
			local lid = (st and st.best) and st.best.id or ""
			if (holder:GetAttribute("SynergyBadge") or "") ~= badge then holder:SetAttribute("SynergyBadge", badge) end
			if (holder:GetAttribute("SynergyId") or "") ~= lid then holder:SetAttribute("SynergyId", lid) end
		end
		if info then
			local real = math.floor(itemIncome(item) * slotKiMult(data, syn, slot, nowT) * team * mult)
			holder:SetAttribute("KiRate", real) -- FarmDuel.client.lua: bu pad-ın bir tikdə aldığı Ki (yalnız görüntü)
			for _, d in ipairs(info:GetDescendants()) do
				if d:IsA("TextLabel") and string.find(d.Text, "Ki/s", 1, true) then
					d.Text = "+" .. Config.FormatKi(real, player) .. " Ki/s"
				end
			end
		end
	end
	updateGadgetSockets(player, data, plot)
end

local function refreshSlot(player: Player, slot: string, hatched: boolean?)
	local plot = plotOf[player]
	local data = sessions[player]
	if not plot or not data then return end
	local pad = getPad(plot, slot)
	if not pad then return end
	for _, name in ipairs({ "Fighter", "Egg" }) do
		local old = pad:FindFirstChild(name)
		if old then old:Destroy() end
	end
	local rp = pad:FindFirstChild("RemovePrompt") :: ProximityPrompt?
	if rp then rp.Enabled = data.Placed[slot] ~= nil and data.Eggs[slot] == nil end
	local egg = data.Eggs[slot]
	if egg then
		buildEgg(pad, egg)
		return
	end
	local uid = data.Placed[slot]
	if not uid then
		pcall(updateFighterKiLabels, player, data)
		return
	end
	local item = data.Inventory[uid]
	if not item then return end
	-- face the plot's front (towards the centre of the map)
	local look = plot.PrimaryPart.CFrame.LookVector
	local pos = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)
	local auraPower = AuraConfig.Stat(data.Auras and data.Auras.Equipped, "power")
	local model = Builder.Build(item.id, item.level, CFrame.lookAt(pos, pos + look), item.variant, item.rank, item.zk, item.weapon, auraPower, item.trait,
		{ kiId = item.kiId, kiMult = item.kiMult, evoP = item.evoP, scale = item.scale, majin = item.majin })
	if model then
		local holder = Instance.new("Folder")
		holder.Name = "Fighter"
		holder:SetAttribute("Uid", uid) -- client: eyni fighterin yenidən qurulmasını yenidən qoyulmaqdan ayırır
		if hatched then holder:SetAttribute("Hatched", true) end
		local mutIds = FarmLifeConfig.ParseMuts(item)
		if #mutIds > 0 then holder:SetAttribute("Mut", table.concat(mutIds, ",")) end -- MutationFX.client.lua
		if (tonumber(item.majin) or 0) > 0 then holder:SetAttribute("Majin", item.majin) end -- MajinUI.client.lua
		local evoStars = EvolutionConfig.Stars(item)
		if evoStars > 0 then -- EvolutionWorldFX.client.lua: pad aurası
			holder:SetAttribute("EvoId", item.id)
			holder:SetAttribute("EvoStars", evoStars)
		end
		addTraitFx(model, item.trait)
		model.Parent = holder
		holder.Parent = pad
		addPadUpgrade(plot, pad, holder, slot, item, look)
		pcall(updateFighterKiLabels, player, data)
	else
		pcall(updateFighterKiLabels, player, data)
	end
end

-- Locked pads get a dark glass cover and a price sign; the next one to buy
-- gets an "Unlock Slot" prompt (handled in the pad-prompt section below).
local function padLockParts(pad: BasePart)
	local cover = pad:FindFirstChild("LockCover") :: BasePart?
	if not cover then
		local c = Instance.new("Part")
		c.Name = "LockCover"
		c.Size = Vector3.new(pad.Size.X - 1, 6, pad.Size.Z - 1)
		c.CFrame = pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + 3, 0)
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false
		c.Material = Enum.Material.ForceField
		c.Color = Color3.fromRGB(120, 140, 200)
		c.Transparency = 1
		c.Parent = pad
		local bb = Instance.new("BillboardGui")
		bb.Name = "LockSign"; bb.Size = UDim2.fromOffset(220, 70); bb.StudsOffset = Vector3.new(0, 4, 0)
		bb.MaxDistance = 90; bb.LightInfluence = 0; bb.Enabled = false; bb.Parent = c
		local t = Instance.new("TextLabel")
		t.Name = "Title"; t.BackgroundTransparency = 1; t.Size = UDim2.new(1, 0, 0.55, 0); t.Font = Enum.Font.FredokaOne
		t.TextScaled = true; t.TextColor3 = Color3.fromRGB(255, 255, 255); t.TextStrokeTransparency = 0.2; t.Parent = bb
		local p2 = t:Clone(); p2.Name = "Price"; p2.Size = UDim2.new(1, 0, 0.45, 0); p2.Position = UDim2.fromScale(0, 0.55)
		p2.TextColor3 = Color3.fromRGB(255, 215, 80); p2.Parent = bb
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "UnlockPrompt"; pp.ActionText = "Unlock Slot"; pp.HoldDuration = 0.3
		pp.MaxActivationDistance = 16; pp.RequiresLineOfSight = false; pp.Enabled = false; pp.Parent = c
		cover = c
	end
	-- xəritədən gələn köhnə LockSign-lərdə standart "Label" mətni qalırsa təmizlə (söndürülü olsa da)
	local oldSign = cover:FindFirstChild("LockSign")
	if oldSign and oldSign:IsA("BillboardGui") then
		oldSign.Enabled = false
		for _, name in ipairs({ "Title", "Price" }) do
			local lbl = oldSign:FindFirstChild(name)
			if lbl and lbl:IsA("TextLabel") and lbl.Text == "Label" then
				lbl.Text = ""
			end
		end
	end
	return cover :: BasePart
end

local function setPadLock(pad: BasePart, slot: number, state: string, price: number?, who: Player?)
	local cover = padLockParts(pad)
	local bb = cover:FindFirstChild("LockSign") :: BillboardGui
	local pp = cover:FindFirstChild("UnlockPrompt") :: ProximityPrompt
	if state == "open" then
		cover.Transparency = 1; bb.Enabled = false; pp.Enabled = false
		return
	end
	cover.Transparency = 0.25
	bb.Enabled = true
	bb.Title.Text = "🔒 SLOT " .. slot
	if state == "next" then
		bb.Price.Text = "Unlock: " .. Config.FormatKi(price or 0, who) .. " " .. Config.CurrencyName
		pp.Enabled = true
		pp.ObjectText = "Slot " .. slot .. " - " .. Config.FormatKi(price or 0, who) .. " " .. Config.CurrencyName
	else
		bb.Price.Text = "Unlock slot " .. (slot - 1) .. " first"
		pp.Enabled = false
	end
end

-- 2-ci mərtəbənin görünüşü (build atributları: FloorT/FloorC/FloorQ, FloorGui)
local function setFloor2(plot: Model, on: boolean)
	local roots = {}
	local floor = plot:FindFirstChild("Floor2")
	local upper = floor and floor:FindFirstChild("Upper")
	if upper then table.insert(roots, upper) end
	for i = Config.FloorSlots + 1, Config.SlotsPerPlot do
		local pad = getPad(plot, tostring(i))
		if pad then table.insert(roots, pad) end
	end
	for _, root in ipairs(roots) do
		local list = root:GetDescendants()
		table.insert(list, root)
		for _, d in ipairs(list) do
			if d:IsA("BasePart") and d:GetAttribute("FloorT") ~= nil then
				d.Transparency = on and d:GetAttribute("FloorT") or 1
				d.CanCollide = on and d:GetAttribute("FloorC") or false
				d.CanQuery = on and d:GetAttribute("FloorQ") or false
			elseif (d:IsA("SurfaceGui") or d:IsA("BillboardGui")) and d:GetAttribute("FloorGui") then
				d.Enabled = on
			elseif d:IsA("ProximityPrompt") and d.Name == "LiftPrompt" then
				d.Enabled = on
			elseif d:IsA("Light") and d:GetAttribute("FloorLight") then
				d.Enabled = on
			end
		end
	end
end

-- 1-ci mərtəbədəki lift: kilidli / açmağa hazır / yuxarı qalx
local function updateLift(plot: Model, data)
	local floor = plot:FindFirstChild("Floor2")
	local lift = floor and floor:FindFirstChild("Lift1")
	if not lift then return end
	local pp = lift:FindFirstChild("LiftPrompt") :: ProximityPrompt?
	local sign = lift:FindFirstChild("LiftSign")
	local title = sign and sign:FindFirstChild("Title") :: TextLabel?
	if not pp or not title then return end
	if data == nil then
		pp.ActionText = "Go Up"
		title.Text = "🔒 2ND FLOOR"
	elseif data.Floor2 then
		pp.ActionText = "Go Up"
		title.Text = "⬆ 2ND FLOOR"
	else
		pp.ActionText = "Go Up"
		title.Text = "🔒 2ND FLOOR (unlock " .. Config.FloorSlots .. " slots)"
	end
end

local function updatePadLocks(player: Player)
	local plot = plotOf[player]
	local data = sessions[player]
	if not plot or not data then return end
	local unlocked = unlockedOf(data)
	setFloor2(plot, data.Floor2 == true)
	updateLift(plot, data)
	for i = 1, Config.SlotsPerPlot do
		local pad = getPad(plot, tostring(i))
		if pad then
			if i <= unlocked or (i > Config.FloorSlots and not data.Floor2) then
				setPadLock(pad, i, "open")
			elseif i == unlocked + 1 then
				setPadLock(pad, i, "next", Config.GetSlotPrice(i), player)
			else
				setPadLock(pad, i, "locked")
			end
		end
	end
end

local function refreshAllSlots(player: Player)
	updatePadLocks(player)
	for i = 1, Config.SlotsPerPlot do
		refreshSlot(player, tostring(i))
	end
end

local function clearPlot(plot: Model)
	plot:SetAttribute("OwnerUserId", 0)
	plot:SetAttribute("TrainingData", nil)
	plot:SetAttribute("SynergyEdges", nil)
	updateGadgetSockets(nil, nil, plot)
	setFloor2(plot, false)
	updateLift(plot, nil)
	for _, pad in ipairs(plot.Pads:GetChildren()) do
		for _, name in ipairs({ "Fighter", "Egg" }) do
			local f = pad:FindFirstChild(name)
			if f then f:Destroy() end
		end
		local cover = pad:FindFirstChild("LockCover")
		if cover then
			cover.Transparency = 1
			cover.LockSign.Enabled = false
			cover.UnlockPrompt.Enabled = false
		end
	end
	local lbl = plot.Sign:FindFirstChildWhichIsA("SurfaceGui"):FindFirstChild("OwnerLabel")
	lbl.Text = "Empty Plot"
end

local function assignPlot(player: Player): Model?
	for _, plot in ipairs(workspace.Plots:GetChildren()) do
		if plot:GetAttribute("OwnerUserId") == 0 then
			plot:SetAttribute("OwnerUserId", player.UserId)
			local lbl = plot.Sign:FindFirstChildWhichIsA("SurfaceGui"):FindFirstChild("OwnerLabel")
			lbl.Text = player.DisplayName .. "'s Farm"
			return plot
		end
	end
	return nil
end

local function teleportToPlot(player: Player)
	local plot = plotOf[player]
	local char = player.Character
	if not plot or not char then return end
	local hrp = char:WaitForChild("HumanoidRootPart", 5)
	if hrp then
		local sp = plot.SpawnPoint
		char:PivotTo(CFrame.lookAt(sp.Position + Vector3.new(0, 3, 0), plot.PrimaryPart.Position + Vector3.new(0, 3, 0)))
	end
end

-- Actions -------------------------------------------------------------------
local rng = Random.new()

-- luck: Normal-dan başqa variantların şansını artırır (Config.VariantChances)
local function rollVariant(luck: number?): string
	local chances = Config.VariantChances(luck)
	local roll = rng:NextNumber() * 100
	for _, v in ipairs(Config.Variants) do
		roll -= chances[v.id]
		if roll <= 0 then return v.id end
	end
	return "Normal"
end

-- Variant Luck upgrade × Gods' Blessing (2x Variant Luck)
local function variantLuckOf(data): number
	return (1 + Config.UpgradeBonus("VariantLuck", (data.Upgrades or {}).VariantLuck or 0)) * BlessingConfig.Mult("variantLuck") * FarmLife.Boost(data, "variantLuck")
end

-- Step 1: pick a rarity from the capsule's table. Step 2: pick a fighter of
-- that rarity from the capsule's own pool.
local function rollFighter(cube, lucky: boolean?, luckMult: number?)
	local weights = {}
	local total = 0
	for rarity, w in pairs(cube.weights) do
		if lucky and Config.LuckyRarities[rarity] then w *= 2 end
		if luckMult and Config.LuckyRarities[rarity] then w *= luckMult end -- aura Luck bonusu
		weights[rarity] = w
		total += w
	end
	local roll = rng:NextNumber() * total
	local chosenRarity
	-- iterate in rarity order so results are deterministic per roll
	for _, r in ipairs(Config.Rarities) do
		local w = weights[r.id]
		if w then
			roll -= w
			if roll <= 0 then chosenRarity = r.id break end
		end
	end
	if not chosenRarity then
		for _, r in ipairs(Config.Rarities) do
			if cube.weights[r.id] then chosenRarity = r.id end
		end
	end
	local pool = {}
	for _, id in ipairs(cube.pool) do
		local f = Config.FighterById[id]
		if f and f.rarity == chosenRarity then table.insert(pool, f) end
	end
	return pool[rng:NextInteger(1, #pool)]
end

-- Studio-only: lets tests sample the real roll code (never exists in live games)
if RunService:IsStudio() then
	local debugRoll = Instance.new("BindableFunction")
	debugRoll.Name = "KFF_DebugRoll"
	debugRoll.OnInvoke = function(capsuleId, n, lucky)
		local cube = Config.CapsuleById[capsuleId]
		local rarities, variants, fighters = {}, {}, {}
		for _ = 1, n do
			local f = rollFighter(cube, lucky)
			rarities[f.rarity] = (rarities[f.rarity] or 0) + 1
			fighters[f.id] = true
			local v = rollVariant()
			variants[v] = (variants[v] or 0) + 1
		end
		return rarities, variants, fighters
	end
	debugRoll.Parent = game:GetService("ServerStorage")
end

local Actions = {}

-- Kapsul alınır: pul ödənir, kapsul inventara (Capsules) düşür. Açılmır.
-- Boş əməliyyat: client stok pəncərəsi bitəndə məlumatı yeniləmək üçün (RequestFn hər dəfə DataUpdate göndərir)
function Actions.Sync(player, data)
	return { ok = true }
end

-- fromConveyor = true: konveyerdən alış (yalnız server API) - stok yoxlanılmır və xərclənmir.
-- Client-in Actions.OpenCapsule-u həmişə false ötürür (RemoteFunction ilə stoku keçmək olmasın).
-- Konveyerdən limitli kapsul: Shop stokundan ayrı, hər stok pəncərəsində (5 dəq) kapsul başına CONVEYOR_LIMITED dənə.
-- Əvvəl limitsiz idi: pulsuz ROLL ilə Shop-un limitli stoku tamamilə keçilirdi.
local CONVEYOR_LIMITED = 1
local function convStock(data)
	local window = CapsuleStock.Window(os.time())
	if type(data.ConvStock) ~= "table" or data.ConvStock.Window ~= window then
		data.ConvStock = { Window = window, Bought = {} }
	end
	return data.ConvStock
end

local function openCapsule(player, data, capsuleId, fromConveyor)
	local cube = Config.CapsuleById[capsuleId]
	if not cube then return { ok = false, msg = "Unknown capsule" } end
	local useStock = CapsuleStock.IsLimited(capsuleId) and fromConveyor ~= true
	local useConv = CapsuleStock.IsLimited(capsuleId) and fromConveyor == true
	if useConv and (convStock(data).Bought[capsuleId] or 0) >= CONVEYOR_LIMITED then
		local mins = math.ceil((CapsuleStock.WindowEnds(CapsuleStock.Window(os.time())) - os.time()) / 60)
		return { ok = false, msg = cube.name .. ": conveyor limit reached - back in " .. mins .. " min" }
	end
	-- stoklu kapsul (Capsule Shop): bu 5 dəqiqə pəncərəsində stok və oyunçunun aldığı say yoxlanılır
	if useStock then
		local window = CapsuleStock.Window(os.time())
		data.CapStock = data.CapStock or { Window = 0, Bought = {} }
		if data.CapStock.Window ~= window then
			data.CapStock.Window = window
			data.CapStock.Bought = {}
		end
		local left = (CapsuleStock.Stock(window)[capsuleId] or 0) - (data.CapStock.Bought[capsuleId] or 0)
		if left <= 0 then
			return { ok = false, msg = cube.name .. " is sold out - restocks in " .. math.ceil((CapsuleStock.WindowEnds(window) - os.time()) / 60) .. " min" }
		end
	end
	if data.TotalEarned < cube.unlockEarned then
		return { ok = false, msg = "Earn " .. Config.FormatKiTotal(cube.unlockEarned) .. " total " .. Config.CurrencyName .. " to unlock" }
	end
	-- kapsullar limitsizdir (yalnız fighterlər Inventory limitinə daxildir)
	local price = cube.price
	if data.Coins < price then
		return { ok = false, msg = "Not enough " .. Config.CurrencyName }
	end
	data.Coins -= price
	local uid = tostring(data.NextUid)
	data.NextUid += 1
	if useStock then
		data.CapStock.Bought[capsuleId] = (data.CapStock.Bought[capsuleId] or 0) + 1
	end
	if useConv then
		local cs = convStock(data)
		cs.Bought[capsuleId] = (cs.Bought[capsuleId] or 0) + 1
	end
		data.Capsules[uid] = capsuleId
	notify(player, cube.name .. " added to your inventory (E)! Place it on an empty pad to hatch it.", "success")
	return { ok = true, stored = true, uid = uid, capsuleId = capsuleId }
end
function Actions.OpenCapsule(player, data, capsuleId)
	return openCapsule(player, data, capsuleId, false)
end
Actions.OpenCube = Actions.OpenCapsule -- old name

-- İnventardakı kapsulu boş pad-a qoyur: taymer başlayır (FastHatch + Android Reactor sinerjisi + Wing Gadget sürətləndirir)
function Actions.PlaceCapsule(player, data, uid, slot)
	uid = tostring(uid)
	slot = tostring(slot)
	local capId = data.Capsules[uid]
	if not capId then return { ok = false, msg = "Capsule not found" } end
	if TradeMarket.IsCapsuleBusy(player, uid) then return { ok = false, msg = "Unlist this capsule from your Market Booth / Barter first!" } end
	local n = tonumber(slot)
	if not n or n < 1 or n > Config.SlotsPerPlot or n % 1 ~= 0 then return { ok = false, msg = "Bad slot" } end
	if n > unlockedOf(data) then return { ok = false, msg = "That slot is locked - unlock it on your base!" } end
	if data.Placed[slot] or data.Eggs[slot] then return { ok = false, msg = "That pad is busy" } end
	local fast = passesOf[player] and passesOf[player].FastHatch and 0.5 or 1 -- Fast Hatch pass
	local syn = SynergyConfig.Evaluate(data.Placed, data.Inventory)
	local floor = SynergyConfig.FloorOfSlot[slot] or 1
	local floorMult = syn.floorHatch[floor] or 1
	local wing = SynergyConfig.WingOfSlot[slot] or 1
	local gad = GadgetConfig.ActiveOnWing(data.Gadgets, wing, os.time())
	local gadSpeed = gad and gad.hatchSpeed or 1
	local seconds = math.max(5, math.floor(CapsuleTimers.Seconds(capId) * ZenkaiConfig.HatchMult(data.Zenkai and data.Zenkai.Tree) * fast * floorMult / gadSpeed))
	local nowT = os.time()
	data.Capsules[uid] = nil
	data.Eggs[slot] = { cap = capId, readyAt = nowT + seconds, charge = 0, nextSurgeAt = nowT + 4 }
	refreshSlot(player, slot)
	local cube = Config.CapsuleById[capId]
	local speedNote = (floorMult < 1 or gadSpeed > 1) and " ⚡(Boosted!)" or ""
	notify(player, cube.name .. " is hatching: " .. formatTime(seconds) .. speedNote, "info")
	return { ok = true, slot = slot }
end

-- Fisch-stil Ki Resonance (Capsule Overcharge) mini-oyun nəticəsi
function Actions.CapsuleOvercharge(player, data, slot, score)
	slot = tostring(slot)
	local egg = data.Eggs[slot]
	if not egg then return { ok = false, msg = "Capsule already hatched!" } end
	local nowT = os.time()
	if not canEggSurge(egg, nowT) then return { ok = false, msg = "Ki Resonance is recharging..." } end
	local sc = math.clamp(tonumber(score) or 0, 0, 1)
	local rem = math.max(0, egg.readyAt - nowT)
	local cut = 0
	if sc >= 0.85 then
		cut = math.max(15, math.floor(rem * 0.35))
		egg.charge = math.min(MAX_EGG_CHARGE, (tonumber(egg.charge) or 0) + 1)
		egg.nextSurgeAt = nowT + 15
		notify(player, ("⚡ PERFECT RESONANCE! -%ds & Overcharge x%d (+Variant & Giant Scale Luck!)"):format(cut, egg.charge), "success")
	elseif sc >= 0.45 then
		cut = math.max(7, math.floor(rem * 0.18))
		if (tonumber(egg.charge) or 0) < 2 then
			egg.charge = (tonumber(egg.charge) or 0) + 1
		end
		egg.nextSurgeAt = nowT + 15
		notify(player, ("⚡ Good Ki Resonance! -%ds hatch time!"):format(cut), "success")
	else
		cut = 2
		egg.nextSurgeAt = nowT + 9
		notify(player, "💨 Ki slipped out of focus! Recharging in 9s...", "info")
	end
	egg.readyAt = math.max(nowT, egg.readyAt - cut)
	local plot = plotOf[player]
	local pad = plot and getPad(plot, slot)
	local eggFolder = pad and pad:FindFirstChild("Egg")
	if eggFolder then
		eggFolder:SetAttribute("ReadyAt", egg.readyAt)
		eggFolder:SetAttribute("Charge", egg.charge or 0)
		eggFolder:SetAttribute("CanSurge", canEggSurge(egg, nowT))
		local title = eggFolder:FindFirstChild("Title", true) :: TextLabel?
		local cube = Config.CapsuleById[egg.cap]
		if title and cube and (egg.charge or 0) > 0 then
			title.Text = "⚡x" .. egg.charge .. " " .. cube.name
			title.TextColor3 = Color3.fromRGB(255, 225, 85)
		end
	end
	if egg.readyAt <= nowT then
		pcall(hatch, player, data, slot)
	end
	return { ok = true, cut = cut, charge = egg.charge or 0 }
end

-- Capsule Corp Gadget alışı və yerləşdirməsi
function Actions.GadgetBuy(player, data, gadgetId)
	gadgetId = tostring(gadgetId)
	local g = GadgetConfig.ById[gadgetId]
	if not g then return { ok = false, msg = "Unknown gadget" } end
	data.Gadgets = data.Gadgets or { Owned = {}, Placed = {} }
	local cur = tonumber(data.Gadgets.Owned[g.id]) or 0
	if cur >= GadgetConfig.MaxStackOwned then
		return { ok = false, msg = "Max stack owned (" .. GadgetConfig.MaxStackOwned .. ")" }
	end
	if data.Coins < g.price then
		return { ok = false, msg = "Not enough " .. Config.CurrencyName .. " (" .. Config.FormatKi(g.price, player) .. ")" }
	end
	data.Coins -= g.price
	data.Gadgets.Owned[g.id] = cur + 1
	notify(player, g.icon .. " Bought " .. g.name .. "! Deploy it on any Wing Socket.", "success")
	return { ok = true, id = g.id, owned = data.Gadgets.Owned[g.id] }
end

function Actions.GadgetDeploy(player, data, wing, gadgetId)
	local w = math.floor(tonumber(wing) or 0)
	if w < 1 or w > 4 then return { ok = false, msg = "Invalid wing" } end
	if w >= 3 and not data.Floor2 then return { ok = false, msg = "Unlock 2nd Floor first!" } end
	gadgetId = tostring(gadgetId)
	local g = GadgetConfig.ById[gadgetId]
	if not g then return { ok = false, msg = "Unknown gadget" } end
	data.Gadgets = data.Gadgets or { Owned = {}, Placed = {} }
	local have = tonumber(data.Gadgets.Owned[g.id]) or 0
	if have <= 0 then
		if data.Coins < g.price then
			return { ok = false, msg = "Need " .. Config.FormatKi(g.price, player) .. " " .. Config.CurrencyName .. " for " .. g.name }
		end
		data.Coins -= g.price
	else
		data.Gadgets.Owned[g.id] = have > 1 and (have - 1) or nil
	end
	local nowT = os.time()
	local existing = data.Gadgets.Placed[tostring(w)]
	local baseTime = nowT
	if type(existing) == "table" and existing.id == g.id and (tonumber(existing.untilT) or 0) > nowT then
		baseTime = tonumber(existing.untilT) :: number
		if baseTime - nowT + g.duration > g.duration * 2.5 then
			data.Gadgets.Owned[g.id] = (tonumber(data.Gadgets.Owned[g.id]) or 0) + 1
			return { ok = false, msg = g.name .. " timer is already maxed on this wing!" }
		end
	end
	data.Gadgets.Placed[tostring(w)] = { id = g.id, untilT = baseTime + g.duration }
	updateGadgetSockets(player, data)
	pcall(updateFighterKiLabels, player, data)
	notify(player, g.icon .. " " .. g.name .. " deployed on " .. SynergyConfig.Wings[w].name .. "!", "success")
	return { ok = true, wing = w, id = g.id, untilT = data.Gadgets.Placed[tostring(w)].untilT }
end

-- Faza 2A: Saiyan Space Pod Expeditions -----------------------------------------------------
function Actions.ExpeditionStart(player, data, podIndex, planetId, uids)
	local pod = math.floor(tonumber(podIndex) or 0)
	local podDef = ExpeditionConfig.PodSlots[pod]
	if not podDef then return { ok = false, msg = "Invalid Space Pod" } end
	if data.TotalEarned < podDef.unlockEarned then
		return { ok = false, msg = "Earn " .. Config.FormatKiTotal(podDef.unlockEarned) .. " total Ki to unlock " .. podDef.name }
	end
	data.Expeditions = data.Expeditions or {}
	local podKey = tostring(pod)
	if data.Expeditions[podKey] then
		return { ok = false, msg = podDef.name .. " is already on an expedition!" }
	end
	local planet = ExpeditionConfig.ById[tostring(planetId or "")]
	if not planet then return { ok = false, msg = "Unknown planet" } end
	if type(uids) ~= "table" or #uids == 0 then return { ok = false, msg = "Select 1-3 idle fighters" } end

	local busy = expeditionUids(data)
	for _, u in pairs(data.Placed) do busy[tostring(u)] = true end
	for _, u in pairs(data.Training or {}) do busy[tostring(u)] = true end
	for _, u in pairs(data.Chamber or {}) do busy[tostring(u)] = true end
	for u in pairs(data.Inventory) do
		if TradeMarket.IsFighterBusy(player, u) then busy[tostring(u)] = true end
	end

	local picked, power = {}, 0
	for _, rawU in ipairs(uids) do
		local u = tostring(rawU)
		local it = data.Inventory[u]
		if not it then return { ok = false, msg = "Fighter not found" } end
		if busy[u] then return { ok = false, msg = "One of the selected fighters is busy on farm/training/pod!" } end
		if #picked < ExpeditionConfig.MaxSquad then
			busy[u] = true
			table.insert(picked, u)
			power += TowerConfig.ItemPower(it)
		end
	end
	if #picked == 0 then return { ok = false, msg = "Select at least 1 idle fighter" } end
	if power < planet.minPower then
		return { ok = false, msg = ("Squad needs %s Power for %s (have %s)"):format(Config.FormatNumber(planet.minPower), planet.name, Config.FormatNumber(power)) }
	end

	data.Expeditions[podKey] = {
		planet = planet.id,
		uids = picked,
		endsAt = os.time() + planet.duration,
	}
	syncTools(player)
	notify(player, ("🚀 %s launched to %s (%s)!"):format(podDef.name, planet.name, formatTime(planet.duration)), "success")
	return { ok = true, pod = pod, endsAt = data.Expeditions[podKey].endsAt }
end

function Actions.ExpeditionRecall(player, data, podIndex)
	local podKey = tostring(math.floor(tonumber(podIndex) or 0))
	if not (data.Expeditions and data.Expeditions[podKey]) then
		return { ok = false, msg = "No expedition on that pod" }
	end
	data.Expeditions[podKey] = nil
	syncTools(player)
	return { ok = true }
end

function Actions.ExpeditionClaim(player, data, podIndex)
	local podKey = tostring(math.floor(tonumber(podIndex) or 0))
	local exp = data.Expeditions and data.Expeditions[podKey]
	if type(exp) ~= "table" then return { ok = false, msg = "No expedition on that pod" } end
	local left = (tonumber(exp.endsAt) or 0) - os.time()
	if left > 0 then
		return { ok = false, msg = "Space Pod returns in " .. formatTime(left) }
	end
	local planet = ExpeditionConfig.ById[tostring(exp.planet or "")] or ExpeditionConfig.Planets[1]
	local fIds = {}
	for _, u in ipairs(exp.uids or {}) do
		local it = data.Inventory[tostring(u)]
		if it then table.insert(fIds, it.id) end
	end
	local mult = ExpeditionConfig.LootMult(planet, fIds)
	local rw = planet.rewards
	local lines = {}

	-- 1) Ki + 💎 Zeni mükafatı
	local kiGain = math.floor(math.max(rw.minKi or 5000, incomePerSecond(player, data) * 60 * (rw.kiMinutes or 15)) * mult)
	data.Coins += kiGain
	data.TotalEarned += kiGain
	table.insert(lines, "+" .. Config.FormatKi(kiGain, player) .. " Ki")
	local zeniGain = math.max(15, math.floor((planet.order or 1) * 25 * mult + 0.5))
	data.Zeni = (tonumber(data.Zeni) or 0) + zeniGain
	table.insert(lines, "+" .. zeniGain .. " 💎 Zeni")

	-- 2) Trait Shards
	if rw.shards then
		local sh = math.max(1, math.floor(rng:NextInteger(rw.shards[1], rw.shards[2]) * mult + 0.5))
		data.Traits.Shards = (data.Traits.Shards or 0) + sh
		table.insert(lines, "+" .. sh .. " Shards")
	end

	-- 3) Earth Dragon Balls
	if rw.dballs then
		local db = rng:NextInteger(rw.dballs[1], rw.dballs[2])
		data.DragonBalls = (data.DragonBalls or 0) + db
		table.insert(lines, "+" .. db .. " Dragon Balls")
	end

	-- 4) Namek Dragon Ball şansı
	if rw.namekChance and rng:NextNumber() < math.min(0.95, rw.namekChance * mult) then
		FarmLife.AddNamek(player, data, 1, planet.name)
		table.insert(lines, "+1 Namek Ball")
	end

	-- 5) İksir şansı
	if rw.potionChance and rw.potions and rng:NextNumber() < math.min(0.95, rw.potionChance * mult) then
		local pid = rw.potions[rng:NextInteger(1, #rw.potions)]
		if FarmLife.AddPotion(data, pid, 1) then
			local pDef = FarmLifeConfig.PotionById[pid]
			table.insert(lines, "+1 " .. (pDef and pDef.name or pid))
		end
	end

	-- 6) Capsule Corp Gadget şansı
	if rw.gadgetChance and rw.gadget and GadgetConfig.ById[rw.gadget] and rng:NextNumber() < math.min(0.90, rw.gadgetChance * mult) then
		data.Gadgets = data.Gadgets or { Owned = {}, Placed = {} }
		local cur = tonumber(data.Gadgets.Owned[rw.gadget]) or 0
		if cur < GadgetConfig.MaxStackOwned then
			data.Gadgets.Owned[rw.gadget] = cur + 1
			table.insert(lines, "+1 " .. GadgetConfig.ById[rw.gadget].name)
		end
	end

	-- 7) Nadir Kapsul şansı
	if rw.capsuleChance and rw.capsules and rng:NextNumber() < math.min(0.85, rw.capsuleChance * mult) then
		local cid = rw.capsules[rng:NextInteger(1, #rw.capsules)]
		if Config.CapsuleById[cid] then
			local cuid = tostring(data.NextUid)
			data.NextUid += 1
			data.Capsules[cuid] = cid
			table.insert(lines, "+1 " .. Config.CapsuleById[cid].name)
		end
	end

	-- 8) Komandadakı 3 döyüşçüyə Zenkai XP
	if rw.zenkaiXP then
		local xpAdd = math.floor(rw.zenkaiXP * mult * ZenkaiConfig.XPMult(data.Zenkai and data.Zenkai.Tree))
		for _, u in ipairs(exp.uids or {}) do
			local it = data.Inventory[tostring(u)]
			if it and (it.zk or 0) < ZenkaiConfig.FighterMax then
				it.zk = it.zk or 0
				it.zxp = (it.zxp or 0) + xpAdd
				while it.zk < ZenkaiConfig.FighterMax and it.zxp >= ZenkaiConfig.XPNeed(it.zk) do
					it.zxp -= ZenkaiConfig.XPNeed(it.zk)
					it.zk += 1
					if it.zk % ZenkaiConfig.FighterPointEvery == 0 then
						data.Zenkai.Points += 1
						data.Zenkai.Earned += 1
					end
				end
				if it.zk >= ZenkaiConfig.FighterMax then it.zxp = 0 end
			end
		end
		table.insert(lines, "+" .. xpAdd .. " Zenkai XP")
	end

	data.Expeditions[podKey] = nil
	syncTools(player)
	notify(player, "🪐 " .. planet.name .. " Expedition Loot: " .. table.concat(lines, ", "), "success")
	return { ok = true, lines = lines }
end

-- Faza 2B: Babidi's Hardcore Majin Altar ---------------------------------------------------
function Actions.MajinWarp(player, data)
	local altar = workspace:FindFirstChild("BabidiAltar")
	local tp = altar and altar:FindFirstChild("TeleportPoint") :: BasePart?
	local char = player.Character
	if tp and char then
		char:PivotTo(CFrame.lookAt(tp.Position + Vector3.new(0, 3, 0), altar:GetPivot().Position + Vector3.new(0, 3, 0)))
		return { ok = true }
	end
	return { ok = false, msg = "Babidi's ship not found" }
end

function Actions.MajinRitual(player, data, uid)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	if TradeMarket.IsFighterBusy(player, uid) then return { ok = false, msg = "Unlist this fighter from your Booth / Barter first!" } end
	if expeditionUids(data)[uid] then
		return { ok = false, msg = "Fighter is currently in space on an Expedition!" }
	end
	local okElig, whyNot = MajinConfig.Eligibility(item)
	if not okElig then return { ok = false, msg = whyNot or "Not eligible" } end

	local def = Config.FighterById[item.id]
	local curTier = tonumber(item.majin) or 0
	local kiCost, shardCost = MajinConfig.Cost(def and def.rarity, curTier)
	if data.Coins < kiCost then
		return { ok = false, msg = "Need " .. Config.FormatKi(kiCost, player) .. " " .. Config.CurrencyName }
	end
	if (data.Traits.Shards or 0) < shardCost then
		return { ok = false, msg = "Need " .. shardCost .. " Trait Shards (have " .. (data.Traits.Shards or 0) .. ")" }
	end

	data.Coins -= kiCost
	data.Traits.Shards -= shardCost

	local r = rng:NextNumber()
	local outcome = "fail"
	if curTier == 0 then
		if r < MajinConfig.ChancesBase.pure then
			outcome = "pure"
		elseif r < MajinConfig.ChancesBase.pure + MajinConfig.ChancesBase.mark then
			outcome = "mark"
		end
	else
		if r < MajinConfig.ChancesFromMark.pure then
			outcome = "pure"
		elseif r < MajinConfig.ChancesFromMark.pure + MajinConfig.ChancesFromMark.keep then
			outcome = "keep"
		end
	end

	local penaltyMsg = nil
	if outcome == "pure" then
		item.majin = 2
		notify(player, "👑😈 PURE MAJIN OVERLORD! " .. (def and def.name or "Fighter") .. " reached x3.0 Ki & x2.4 Power!", "success")
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				notify(other, "👑😈 BABIDI'S MAGIC! " .. player.DisplayName .. " awakened PURE MAJIN OVERLORD on " .. (def and def.name or "Fighter") .. "!", "info")
			end
		end
	elseif outcome == "mark" then
		item.majin = 1
		notify(player, "😈 MAJIN MARK! " .. (def and def.name or "Fighter") .. " gained x1.85 Ki & x1.6 Power!", "success")
	elseif outcome == "keep" then
		notify(player, "⚡ Babidi's spell surged without breaking your Majin Mark!", "info")
	else
		-- HARDCORE BACKLASH (40%): Rank > E isə Rank 1 pillə düşür; Rank E isə Level -10 düşür!
		local rOrder = RankConfig.Order(item.rank)
		local parts = {}
		if rOrder > 1 then
			local prevRank = RankConfig.Ranks[rOrder - 1].id
			table.insert(parts, ("Rank %s -> %s"):format(tostring(item.rank or "E"), prevRank))
			item.rank = prevRank
		else
			local oldLv = tonumber(item.level) or 1
			local newLv = math.max(1, oldLv - MajinConfig.LevelPenalty)
			table.insert(parts, ("Lv %d -> Lv %d"):format(oldLv, newLv))
			item.level = newLv
		end
		if curTier == 1 and rng:NextNumber() < 0.5 then
			item.majin = nil
			table.insert(parts, "Majin Mark shattered!")
		end
		penaltyMsg = (def and def.name or "Fighter") .. " suffered Majin Backlash: " .. table.concat(parts, " & ")
		notify(player, "💥 " .. penaltyMsg, "error")
	end

	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	syncTools(player)
	return { ok = true, outcome = outcome, majin = item.majin or 0, rank = item.rank, level = item.level, penaltyMsg = penaltyMsg }
end

-- Yumurta açılır: fighter rollanır (Overcharge + Wing Gadget + FastHatch/LuckBoost ilə), inventara düşür, həmin pad-da qoyulur
local function hatch(player: Player, data, slot: string)
	local egg = data.Eggs[slot]
	if not egg then return end
	local cube = Config.CapsuleById[egg.cap]
	if not cube then data.Eggs[slot] = nil; return end
	local owned = passesOf[player] or {}
	local riftLucky = (player:GetAttribute("RiftLuckUntil") or 0) > os.time()
	local charge = math.clamp(tonumber(egg.charge) or 0, 0, MAX_EGG_CHARGE)
	local wing = SynergyConfig.WingOfSlot[slot] or 1
	local gad = GadgetConfig.ActiveOnWing(data.Gadgets, wing, os.time())
	-- ümumi luck: aura Luck × Luck Boost upgrade × 2x Luck dev product × FarmLife potion × Overcharge
	local luckMult = AuraConfig.Stat(data.Auras and data.Auras.Equipped, "luck") * (1 + Config.UpgradeBonus("Luck", (data.Upgrades or {}).Luck or 0)) * FarmLife.Boost(data, "luck") * (1 + 0.15 * charge)
	if (tonumber(data.LuckBoostUntil) or 0) > os.time() then luckMult *= 2 end
	local f = rollFighter(cube, owned.Lucky or riftLucky, luckMult)
	local variant = rollVariant(variantLuckOf(data) * (1 + 0.40 * charge))
	local scaleLuck = (gad and gad.scaleLuck or 1) * (1 + 0.55 * charge)
	local fScale, scaleTier = Config.RollScale(rng, scaleLuck)
	local uid = tostring(data.NextUid)
	data.NextUid += 1
	data.Inventory[uid] = { id = f.id, level = 1, variant = variant, rank = "E", scale = fScale }
	local isNew = markDiscovered(data, f.id, variant)
	data.CubesOpened += 1
	questEvent(data, "Capsule")
	data.Eggs[slot] = nil
	data.Placed[slot] = uid
	refreshSlot(player, slot, true)
	if scaleTier and scaleTier.id == "Titanic" then
		notify(player, ("🔥 TITANIC HATCH! %.2fx %s (x%g Ki & Power)!"):format(fScale, f.name, scaleTier.mult), "success")
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				notify(other, ("🔥 %s hatched a %.2fx TITANIC %s!"):format(player.DisplayName, fScale, f.name), "info")
			end
		end
	elseif scaleTier and scaleTier.id == "Giant" then
		notify(player, ("⚡ GIANT HATCH! %.2fx %s (x%g Ki & Power)!"):format(fScale, f.name, scaleTier.mult), "success")
	end
	RevealEvent:FireClient(player, egg.cap, { ok = true, fighterId = f.id, variant = variant, scale = fScale, uid = uid, placed = true, isNew = isNew, slot = slot })
end

-- Vaxtı çatmış yumurtaları açır; aktiv Wing Gadget taymeri sürətləndirir; CanSurge yeniləyir
local function tickEggs(player: Player, data)
	local now = os.time()
	local due = {}
	for slot, egg in pairs(data.Eggs) do
		local wing = SynergyConfig.WingOfSlot[slot] or 1
		local gad = GadgetConfig.ActiveOnWing(data.Gadgets, wing, now)
		if gad and gad.hatchSpeed > 1 then
			egg.frac = (tonumber(egg.frac) or 0) + (gad.hatchSpeed - 1) * 0.5
			if egg.frac >= 1 then
				local step = math.floor(egg.frac)
				egg.frac -= step
				egg.readyAt -= step
			end
		end
		if now >= egg.readyAt then table.insert(due, slot) end
	end
	for _, slot in ipairs(due) do
		local ok, err = pcall(hatch, player, data, slot)
		if not ok then warn("[KFF] hatch failed", err) end
	end
	local plot = plotOf[player]
	if plot then
		for slot, egg in pairs(data.Eggs) do
			local pad = getPad(plot, slot)
			local eggFolder = pad and pad:FindFirstChild("Egg")
			if eggFolder then
				local surge = canEggSurge(egg, now)
				if eggFolder:GetAttribute("CanSurge") ~= surge then
					eggFolder:SetAttribute("CanSurge", surge)
				end
				if eggFolder:GetAttribute("ReadyAt") ~= egg.readyAt then
					eggFolder:SetAttribute("ReadyAt", egg.readyAt)
				end
				local lbl = eggFolder:FindFirstChild("Timer", true) :: TextLabel?
				if lbl then lbl.Text = formatTime(egg.readyAt - now) end
			end
		end
	end
end

function Actions.Place(player, data, uid, slot)
	uid = tostring(uid)
	slot = tostring(slot)
	local n = tonumber(slot)
	if not data.Inventory[uid] then return { ok = false, msg = "Fighter not found" } end
	if expeditionUids(data)[uid] then return { ok = false, msg = "This fighter is away on a Space Pod Expedition!" } end
	if not n or n < 1 or n > Config.SlotsPerPlot or n % 1 ~= 0 then return { ok = false, msg = "Bad slot" } end
	if n > unlockedOf(data) then return { ok = false, msg = "That slot is locked - unlock it on your base!" } end
	if data.Eggs[slot] then return { ok = false, msg = "That pad is hatching a capsule" } end
	local oldSlot = slotOfUid(data, uid)
	if oldSlot then
		data.Placed[oldSlot] = nil
		refreshSlot(player, oldSlot)
	end
	data.Placed[slot] = uid
	refreshSlot(player, slot)
	return { ok = true }
end

function Actions.PlaceBest(player, data)
	-- en yaxşılar: həm Ki/s (pul), həm Power-a görə; ekspedisiyada olanlara toxunmuruq
	local inPod = expeditionUids(data)
	local list = {}
	for uid, item in pairs(data.Inventory) do
		if not inPod[uid] then
			local ki, pw = fighterStats(player, data, item)
			table.insert(list, { uid = uid, score = (ki or 0) * math.max(1, pw or 0) })
		end
	end
	table.sort(list, function(a, b) return a.score > b.score end)
	-- yumurtası olan pad-lar boş deyil: onlara toxunmuruq
	local freeSlots = {}
	for i = 1, unlockedOf(data) do
		local s = tostring(i)
		if not data.Eggs[s] then table.insert(freeSlots, s) end
	end
	data.Placed = {}
	for i = 1, math.min(#list, #freeSlots) do
		data.Placed[freeSlots[i]] = list[i].uid
	end
	refreshAllSlots(player)
	return { ok = true }
end

function Actions.BuySlot(player, data)
	local nextSlot = unlockedOf(data) + 1
	if nextSlot > Config.SlotsPerPlot then return { ok = false, msg = "All slots are unlocked!" } end
	if nextSlot > Config.FloorSlots and not data.Floor2 then return { ok = false, msg = "Unlock the 2nd floor first!" } end
	local price = Config.GetSlotPrice(nextSlot) or 0
	if data.Coins < price then return { ok = false, msg = "Not enough " .. Config.CurrencyName .. " (" .. Config.FormatKi(price, player) .. ")" } end
	data.Coins -= price
	data.UnlockedSlots = nextSlot
	-- 1-ci mərtəbənin son slotu alınan kimi 2-ci mərtəbə açılır (fighter qoymaq lazım deyil)
	if nextSlot >= Config.FloorSlots and not data.Floor2 then
		data.Floor2 = true
		notify(player, "2nd floor unlocked! Use the lift to go up and unlock more slots.", "success")
	end
	updatePadLocks(player)
	return { ok = true, slot = nextSlot }
end

function Actions.BuyUpgrade(player, data, key)
	local u = Config.UpgradeByKey[key]
	if not u then return { ok = false, msg = "Unknown upgrade" } end
	data.Upgrades = data.Upgrades or {}
	local level = data.Upgrades[key] or 0
	local cost = Config.UpgradeCost(key, level)
	if not cost then return { ok = false, msg = u.name .. " is maxed!" } end
	if data.Coins < cost then return { ok = false, msg = "Not enough " .. Config.CurrencyName .. " (" .. Config.FormatKi(cost, player) .. ")" } end
	data.Coins -= cost
	data.Upgrades[key] = level + 1
	if key == "Scouter" then
		player:SetAttribute("HasScouter", true)
		notify(player, "📡 Scouter unlocked! Press T to scan power levels.", "success")
	end
	return { ok = true, key = key, level = level + 1 }
end

function Actions.Unplace(player, data, uid)
	uid = tostring(uid)
	local slot = slotOfUid(data, uid)
	if not slot then return { ok = false, msg = "Not placed" } end
	data.Placed[slot] = nil
	refreshSlot(player, slot)
	return { ok = true }
end

-- Əldəki Tool-u (HeldKey "C<uid>" kapsul / "F<uid>" fighter) pad-a qoyur.
-- Fighter dolu pad-a qoyulanda köhnəsi ələ keçir (yer dəyişmə).
function Actions.PlaceHeld(player, data, key, slot, replace)
	key = tostring(key)
	slot = tostring(slot)
	local kind, uid = key:sub(1, 1), key:sub(2)
	if kind == "C" then
		return Actions.PlaceCapsule(player, data, uid, slot)
	elseif kind == "F" then
		if data.Placed[slot] == uid then return { ok = true } end
		local old = data.Placed[slot]
		local result = Actions.Place(player, data, uid, slot)
		if result.ok then
			local def = Config.FighterById[data.Inventory[uid].id]
			notify(player, (def and def.name or "Fighter") .. " placed on slot " .. slot .. "!", "success")
			if old then
				syncTools(player)
				equipHeld(player, "F" .. old)
			end
		end
		return result
	elseif kind == "W" then
		-- əldəki silahı pad-dakı fighterə taxır (köhnə silahı varsa Backpack-ə qayıdır)
		local id = key:match("^W(.-)#%d+$")
		local fuid = data.Placed[slot]
		if not id or not WeaponConfig.ById[id] then return { ok = false, msg = "Unknown weapon" } end
		if not fuid or not data.Inventory[fuid] then return { ok = false, msg = "No fighter on this pad" } end
		local result
		if data.Inventory[fuid].weapon == id then
			result = { ok = false, msg = "This fighter already has " .. WeaponConfig.ById[id].name }
		else
			result = Actions.WeaponEquip(player, data, fuid, id, replace)
		end
		if result.ok then
			local w = WeaponConfig.ById[id]
			local def = Config.FighterById[data.Inventory[fuid].id]
			notify(player, (def and def.name or "Fighter") .. " equipped " .. w.name .. "!  " .. WeaponConfig.BonusText(w), "success")
		elseif result.confirm then
			-- klient təsdiq dialoqu açır, sonra replace = true ilə yenidən göndərir
		else
			notify(player, result.msg, "error")
		end
		return result
	end
	return { ok = false, msg = "Nothing to place" }
end

-- Inventory (E) -> "Hold": kapsulu ("C<uid>") və ya silahı ("W<id>") ələ verir (Tool). Əldən buraxılanda inventara qayıdır.
function Actions.HoldItem(player, data, key)
	key = tostring(key)
	local kind = key:sub(1, 1)
	local hk = handKeys[player]
	if not hk then
		hk = {}
		handKeys[player] = hk
	end
	if kind == "C" then
		if not data.Capsules[key:sub(2)] then return { ok = false, msg = "Capsule not found" } end
	elseif kind == "W" then
		local id = key:match("^W([^#]+)")
		if not id or not WeaponConfig.ById[id] then return { ok = false, msg = "Unknown weapon" } end
		local free = tonumber(data.Weapons and data.Weapons.Owned and data.Weapons.Owned[id]) or 0
		for _, item in pairs(data.Inventory) do
			if item.weapon == id then free -= 1 end
		end
		if free <= 0 then return { ok = false, msg = "No free " .. WeaponConfig.ById[id].name } end
		local n = 1
		while hk["W" .. id .. "#" .. n] do n += 1 end
		if n > free then return { ok = false, msg = "All your " .. WeaponConfig.ById[id].name .. " are already in hand" } end
		key = "W" .. id .. "#" .. n
	else
		return { ok = false, msg = "Can't hold that" }
	end
	hk[key] = true
	syncTools(player)
	equipHeld(player, key)
	return { ok = true, key = key }
end

-- Pad-dakı fighteri ələ götürür
function Actions.PickUp(player, data, slot)
	slot = tostring(slot)
	local uid = data.Placed[slot]
	if not uid then return { ok = false, msg = "No fighter on this pad" } end
	data.Placed[slot] = nil
	refreshSlot(player, slot)
	syncTools(player)
	equipHeld(player, "F" .. uid)
	return { ok = true }
end

-- Slotlar arası yer dəyişmə: fromSlot-dakı döyüşçü toSlot-a keçir, toSlot-dakı varsa yerini alır
function Actions.Swap(player, data, fromSlot, toSlot)
	fromSlot = tostring(fromSlot)
	toSlot = tostring(toSlot)
	local n = tonumber(toSlot)
	if not n or n < 1 or n > Config.SlotsPerPlot or n % 1 ~= 0 then return { ok = false, msg = "Bad slot" } end
	if n > unlockedOf(data) then return { ok = false, msg = "That slot is locked!" } end
	if fromSlot == toSlot then return { ok = false, msg = "Same pad" } end
	if data.Eggs[fromSlot] or data.Eggs[toSlot] then return { ok = false, msg = "That pad is hatching a capsule" } end
	local a = data.Placed[fromSlot]
	if not a then return { ok = false, msg = "No fighter here" } end
	local b = data.Placed[toSlot]
	data.Placed[toSlot] = a
	data.Placed[fromSlot] = b
	refreshSlot(player, fromSlot)
	refreshSlot(player, toSlot)
	return { ok = true }
end

-- Toplu level qiyməti: count = 1 / 10 (tam məbləğ lazımdır) və ya "max" (pulun çatdığı qədər)
local function bulkUpgrade(item, coins: number, count)
	local isMax = count == "max"
	local want = isMax and math.huge or math.clamp(math.floor(tonumber(count) or 1), 1, 100)
	local lv, total, n = item.level, 0, 0
	while n < want and lv < Config.MaxLevel do
		local c = Config.GetUpgradeCost(item.id, lv, item.variant)
		if isMax and total + c > coins then break end
		total += c
		lv += 1
		n += 1
	end
	return n, total
end

function Actions.Upgrade(player, data, uid, count)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	if item.level >= Config.MaxLevel then return { ok = false, msg = "Max level!" } end
	local n, cost = bulkUpgrade(item, data.Coins, count)
	if n == 0 then
		cost = Config.GetUpgradeCost(item.id, item.level, item.variant)
	end
	if n == 0 or data.Coins < cost then
		return { ok = false, msg = "Not enough " .. Config.CurrencyName .. " (" .. Config.FormatKi(cost, player) .. ")" }
	end
	data.Coins -= cost
	item.level += n
	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	return { ok = true, level = item.level, gained = n, cost = cost }
end

-- Slot qarşısındakı mini upgrade paneli (UpgradePads.client.lua): mode = 1 / 10 / "max"
function Actions.PadUpgrade(player, data, slot, mode)
	slot = tostring(slot)
	local uid = data.Placed[slot]
	if not uid then return { ok = false, msg = "No fighter here" } end
	if mode ~= "max" then mode = (tonumber(mode) == 10) and 10 or 1 end
	local result = Actions.Upgrade(player, data, uid, mode)
	if result.ok then
		notify(player, "Upgraded to Lv " .. result.level .. "!  (+" .. result.gained .. ")", "success")
	else
		notify(player, result.msg, "error")
	end
	return result
end

-- Variant Fusion: seçilən fighter (uid) qalır və növbəti varianta keçir; eyni id + eyni variantdan
-- Config.VariantFuseCost - 1 başqa nüsxə xərclənir (5 Normal -> Shiny, sonra 3 Shiny -> Golden ...).
-- Qalan fighter xərclənənlərin ən yaxşı level / rank / Zenkai-sini götürür. Xərclənənlərin silahları Backpack-ə qayıdır.
function Actions.Fuse(player, data, uid)
	uid = tostring(uid)
	local keeper = data.Inventory[uid]
	if not keeper then return { ok = false, msg = "Fighter not found" } end
	local cur = keeper.variant or "Normal"
	local nextV = Config.NextVariant(cur)
	if not nextV then return { ok = false, msg = "Already the best variant!" } end
	local need = Config.VariantFuseCost(cur)
	local def = Config.FighterById[keeper.id]
	local inPod = expeditionUids(data)
	if inPod[uid] then return { ok = false, msg = "Take this fighter back from Space Pod Expedition first!" } end
	if TradeMarket.IsFighterBusy(player, uid) then return { ok = false, msg = "Unlist this fighter from your Booth / Barter first!" } end
	local others = {}
	for u, it in pairs(data.Inventory) do
		if u ~= uid and it.id == keeper.id and (it.variant or "Normal") == cur and not it.lock and not inPod[u] and not TradeMarket.IsFighterBusy(player, u) then
			table.insert(others, { uid = u, item = it, placed = slotOfUid(data, u) ~= nil })
		end
	end
	if #others + 1 < need then
		return { ok = false, msg = ("Need %d %s %s to fuse (have %d)"):format(need, cur, def and def.name or "fighters", #others + 1) }
	end
	-- əvvəl pad-da olmayanlar, sonra aşağı level, sonra aşağı rank xərclənir
	table.sort(others, function(a, b)
		if a.placed ~= b.placed then return not a.placed end
		if (a.item.level or 1) ~= (b.item.level or 1) then return (a.item.level or 1) < (b.item.level or 1) end
		return RankConfig.Order(a.item.rank) < RankConfig.Order(b.item.rank)
	end)
	for i = 1, need - 1 do
		local o = others[i]
		local it = o.item
		keeper.level = math.min(Config.MaxLevel, math.max(keeper.level or 1, it.level or 1))
		if RankConfig.Order(it.rank) > RankConfig.Order(keeper.rank) then keeper.rank = it.rank end
		if (it.zk or 0) > (keeper.zk or 0) then
			keeper.zk, keeper.zxp = it.zk, it.zxp
		end
		if TraitConfig.TierOrder(it.trait) > TraitConfig.TierOrder(keeper.trait) then keeper.trait = it.trait end
		-- pity: hər iki fighterin ən yüksək sayğacı qalır
		do
			local a, b = TraitConfig.PityOf(keeper), TraitConfig.PityOf(it)
			keeper.tp = {}
			for _, p in ipairs(TraitConfig.Pity) do keeper.tp[p.tier] = math.max(tonumber(a[p.tier]) or 0, tonumber(b[p.tier]) or 0) end
		end
		if type(it.rp) == "table" then
			keeper.rp = type(keeper.rp) == "table" and keeper.rp or {}
			for k, v in pairs(it.rp) do keeper.rp[k] = math.max(tonumber(keeper.rp[k]) or 0, tonumber(v) or 0) end
		end
		local s = slotOfUid(data, o.uid)
		data.Inventory[o.uid] = nil
		if s then
			data.Placed[s] = nil
			refreshSlot(player, s)
		end
	end
	keeper.variant = nextV.id
	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	syncTools(player)
	notify(player, "✨ Fused into " .. nextV.id .. " " .. (def and def.name or "fighter") .. "!  (x" .. nextV.mult .. " Ki & Power)", "success")
	return { ok = true, variant = nextV.id }
end

function Actions.Sell(player, data, uid)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	if item.lock then return { ok = false, msg = "This fighter is locked 🔒" } end
	if expeditionUids(data)[uid] then return { ok = false, msg = "Fighter is away on a Space Pod Expedition!" } end
	if TradeMarket.IsFighterBusy(player, uid) then return { ok = false, msg = "Unlist this fighter from your Booth / Barter first!" } end
	local value = Config.GetSellValue(item.id, item.level, item.variant)
	local slot = slotOfUid(data, uid)
	-- fighterə taxılan silah da birbaşa silinir (Backpack-ə qayıtmır)
	if item.weapon and data.Weapons.Owned[item.weapon] then
		data.Weapons.Owned[item.weapon] = math.max(0, data.Weapons.Owned[item.weapon] - 1)
		if data.Weapons.Owned[item.weapon] <= 0 then data.Weapons.Owned[item.weapon] = nil end
	end
	data.Inventory[uid] = nil
	if slot then
		data.Placed[slot] = nil
		refreshSlot(player, slot)
	end
	data.Coins += value
	return { ok = true, value = value }
end

-- Fighteri yaxındakı oyunçuya hədiyyə et (məsafə ≤ GIFT_RANGE stud). Silah sahibində qalır (fighterdən çıxarılır).
local GIFT_RANGE = 18
function Actions.GiftFighter(player, data, uid, targetId)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	local target = Players:GetPlayerByUserId(tonumber(targetId) or 0)
	if not target or target == player then return { ok = false, msg = "No player selected" } end
	if item.lock then return { ok = false, msg = "Unlock this fighter first 🔒" } end
	if expeditionUids(data)[uid] then return { ok = false, msg = "Fighter is away on a Space Pod Expedition!" } end
	if TradeMarket.IsFighterBusy(player, uid) then return { ok = false, msg = "Unlist this fighter from your Booth / Barter first!" } end
	local tdata = sessions[target]
	if not tdata then return { ok = false, msg = "Player is still loading" } end
	local a = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local b = target.Character and target.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (a and b) or (a.Position - b.Position).Magnitude > GIFT_RANGE then
		return { ok = false, msg = "Walk closer to " .. target.DisplayName .. " (within " .. GIFT_RANGE .. " studs)" }
	end
	for _, u in pairs(data.Training or {}) do
		if u == uid then return { ok = false, msg = "Take it off the Training Yard first" } end
	end
	if countKeys(tdata.Inventory) >= Config.GetMaxInventory(passesOf[target]) then
		return { ok = false, msg = target.DisplayName .. "'s inventory is full" }
	end
	local slot = slotOfUid(data, uid)
	data.Inventory[uid] = nil
	if slot then
		data.Placed[slot] = nil
		refreshSlot(player, slot)
	end
	item.weapon = nil
	local tuid = tostring(tdata.NextUid)
	tdata.NextUid += 1
	tdata.Inventory[tuid] = item
	pushData(target)
	local def = Config.FighterById[item.id]
	local name = def and def.name or item.id
	notify(target, player.DisplayName .. " gifted you " .. name .. "!", "success")
	-- hər iki tərəf dərhal saxlanır: rejoin ilə fighter qayıtmasın / itməsin
	task.spawn(saveData, player)
	task.spawn(saveData, target)
	return { ok = true, msg = name .. " gifted to " .. target.DisplayName }
end

-- Trader (SellShop): prompt client-də pəncərə açır; kapsulları seçib və ya hamısını satır (qiymətin yarısı)
local CAPSULE_SELL_RATE = 0.5
local TraderOpen: RemoteEvent = remote("RemoteEvent", "TraderOpen")

function Actions.ExchangeSelection(player,data,mode,order,total)
 local r=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
 if not r then return {ok=false,msg="No character."} end
 local stand=workspace:FindFirstChild("SellShop")
 local counter=stand and stand:FindFirstChild("Counter")
 if not counter or (counter.Position-r.Position).Magnitude>=25 then
  return {ok=false,msg="Come closer to the exchange."}
 end
 return require(Shared.KiExchange).sell(data,mode,order,total)
end

function Actions.SellCapsules(player, data, uids)
	if type(uids) ~= "table" then return { ok = false, msg = "Nothing selected" } end
	local total, n = 0, 0
	local seen = {}
	for _, u in ipairs(uids) do
		local uid = tostring(u)
		local capId = data.Capsules[uid]
		local cube = capId and Config.CapsuleById[capId]
		if cube and cube.price and not seen[uid] and not TradeMarket.IsCapsuleBusy(player, uid) then
			seen[uid] = true
			total += math.floor(cube.price * CAPSULE_SELL_RATE)
			n += 1
			data.Capsules[uid] = nil
		end
	end
	if n == 0 then return { ok = false, msg = "No capsules sold" } end
	data.Coins += total
	return { ok = true, sold = n, value = total }
end

task.spawn(function()
	local shop = workspace:WaitForChild("SellShop", 60)
	local prompt = shop and shop:FindFirstChild("SellPrompt", true)
	if not (prompt and prompt:IsA("ProximityPrompt")) then return end
	prompt.ActionText = "Review sales"
	prompt.Triggered:Connect(function(player)
		TraderOpen:FireClient(player)
	end)
end)

-- Goku: bitmiş kontraktın mükafatını verir və növbətisinə keçir
function Actions.ClaimQuest(player, data)
	local def = Quests.Chain[data.Quest.Index]
	if not def then return { ok = false, msg = "No more contracts" } end
	if not questStatus(data).done then return { ok = false, msg = "Contract not finished yet" } end
	data.Coins += def.reward
	data.Quest.Index += 1
	data.Quest.Progress = 0
	return { ok = true, reward = def.reward, done = def.done }
end

-- Rankings stendi: fighterin rankını reroll edir (yeni rank köhnəni tamamilə əvəz edir) + pity
local rankRng = Random.new()
function Actions.RankRoll(player, data, uid, useBalls, confirm)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	local f = Config.FighterById[item.id]
	-- S-dən yuxarı rank (SS, X, EX, UR) itməsin: reroll-dan əvvəl təsdiq
	if confirm ~= true and RankConfig.Order(item.rank) > RankConfig.Order("S") then
		local r = RankConfig.Get(item.rank)
		return { ok = false, confirm = true, msg = f.name .. " has rank " .. r.id .. " (" .. r.form .. "). Rolling will replace it. Are you sure?" }
	end
	local cost, luck = 0, 1
	if useBalls == true then
		-- Dragon Ball ilə: Ki xərclənmir, yüksək ranklar BallLuck dəfə daha çox çıxır
		if (data.DragonBalls or 0) < RankConfig.BallCost then
			return { ok = false, msg = "No Dragon Balls! Find them around the map." }
		end
		data.DragonBalls -= RankConfig.BallCost
		luck = RankConfig.BallLuck
	else
		cost = RankConfig.RollCost(f.income)
		if data.Coins < cost then
			return { ok = false, msg = "Not enough " .. Config.CurrencyName .. " (" .. Config.FormatKi(cost, player) .. ")" }
		end
		data.Coins -= cost
	end
	-- pity hər fighterə özəldir: item.rp = { [rankId] = son çıxandan bəri roll sayı }
	if type(item.rp) ~= "table" then item.rp = {} end
	local pity = item.rp
	for _, p in ipairs(RankConfig.Pity) do
		pity[p.rank] = (tonumber(pity[p.rank]) or 0) + 1
	end
	-- ən güclü dolmuş pity qaydası
	local minOrder, forced = 1, false
	for _, p in ipairs(RankConfig.Pity) do
		if pity[p.rank] >= p.every then
			minOrder, forced = RankConfig.Order(p.rank), true
			break
		end
	end
	luck *= AuraConfig.Stat(data.Auras and data.Auras.Equipped, "luck") -- aura Luck bonusu
	luck *= BlessingConfig.Mult("rankLuck") -- Gods' Blessing
	luck *= wrathMult(player) -- Broly's Wrath
	local rank = RankConfig.Roll(rankRng, minOrder, luck)
	local got = RankConfig.Order(rank)
	for _, p in ipairs(RankConfig.Pity) do
		if got >= RankConfig.Order(p.rank) then pity[p.rank] = 0 end
	end
	item.rank = rank
	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	if got >= RankConfig.Order("SS") then
		local r = RankConfig.Get(rank)
		notify(player, f.name .. " reached " .. rank .. " - " .. r.form .. "!", "success")
		-- EX və UR bütün serverə elan olunur
		if got >= RankConfig.Order("EX") then
			for _, other in ipairs(Players:GetPlayers()) do
				if other ~= player then
					notify(other, player.DisplayName .. " rolled " .. rank .. " - " .. r.form .. " on " .. f.name .. "!", "success")
				end
			end
		end
	end
	return { ok = true, rank = rank, pity = forced, cost = cost, balls = data.DragonBalls }
end

-- Weapons ---------------------------------------------------------------------
-- Weapon Shop (WeaponUI.client.lua): stok hər 15 dəq (WeaponConfig.Stock, seed = pəncərə), Ki ilə alınır.
-- Silah fighterə taxılır: item.weapon = id. Sahib olunan say - taxılanlar = boş silah.
local weaponRng = Random.new()
local weaponLast: { [Player]: number } = {}

-- Evolution item-i ver (boss drop / admin). Divine+ üçün lazım olan nadir item-lər hamıya elan olunur.
local evoLast: { [Player]: number } = {}
local function grantEvoItem(player: Player, data, id: string, n: number, from: string?)
	local it = EvolutionConfig.ItemById[id]
	if not it or n <= 0 then return end
	data.EvoItems = data.EvoItems or {}
	data.EvoItems[id] = (data.EvoItems[id] or 0) + n
	notify(player, it.icon .. " Evolution item: " .. it.name .. (n > 1 and (" x" .. n) or "") .. (from and (" (" .. from .. ")") or "")
		.. " - bring it to King Kai!", "success")
end

local function weaponFree(data, id: string, exceptUid: string?): number
	local used = 0
	for uid, item in pairs(data.Inventory) do
		if item.weapon == id and uid ~= exceptUid then used += 1 end
	end
	return (data.Weapons.Owned[id] or 0) - used
end

local announceWeapon -- irəli elan (grantWeapon <-> checkSecretWeapons)

-- Secret silahların şərtləri: yerinə yetəndə bir dəfə verilir
local function checkSecretWeapons(player: Player, data)
	local wp = data.Weapons
	local hasMythical, allSeen = false, true
	for _, w in ipairs(WeaponConfig.List) do
		if w.tier == "Mythical" and (wp.Owned[w.id] or 0) > 0 then hasMythical = true end
		if w.tier ~= "Secret" and not wp.Seen[w.id] then allSeen = false end
	end
	local function give(id)
		if wp.Secret[id] then return end
		wp.Secret[id] = true
		wp.Owned[id] = (wp.Owned[id] or 0) + 1
		wp.Seen[id] = true
		announceWeapon(player, id, "unlocked")
	end
	-- 150-ci mərtəbə keçilib (və ya artıq tower dövrü bitirilib) + Mythical silah
	local towerOk = (data.Tower.Best or data.Tower.Highest) >= WeaponConfig.SecretFloor or (data.Tower.Cycle or 1) > 1
	if hasMythical and towerOk then give("SuperSaiyanNyoibo") end
	if allSeen then give("KaioshinSword") end
end

local function grantWeapon(player: Player, data, id: string, how: string)
	local wp = data.Weapons
	wp.Owned[id] = (wp.Owned[id] or 0) + 1
	wp.Seen[id] = true
	announceWeapon(player, id, how)
	checkSecretWeapons(player, data)
	syncTools(player) -- silah Backpack-ə Tool kimi düşür
end

announceWeapon = function(player: Player, id: string, how: string)
	local w = WeaponConfig.ById[id]
	local verb = how == "bought" and "Bought" or (how == "unlocked" and "SECRET UNLOCKED:" or "Weapon drop!")
	notify(player, verb .. " " .. w.name .. " (" .. w.tier .. ")", "success")
	if how ~= "bought" and WeaponConfig.TierById[w.tier].order >= WeaponConfig.TierById.Mythical.order then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				notify(other, player.DisplayName .. " got the " .. w.tier .. " weapon " .. w.name .. "!", "success")
			end
		end
	end
end

-- Tower / boss drop roll (DropGap ilə məhdud). Düşən silahın id-si və ya nil.
local function rollWeaponDrop(player: Player, data, source: string, floor: number?, traitLuck: number?, share: number?): string?
	local now = os.clock()
	if now - (weaponLast[player] or 0) < WeaponConfig.DropGap then return nil end
	weaponLast[player] = now
	local id = WeaponConfig.RollDrop(weaponRng, source, floor, share)
	if not id and wrathMult(player) > 1 then id = WeaponConfig.RollDrop(weaponRng, source, floor, share) end -- Wrath: 2x şans
	if not id and traitLuck and traitLuck > 0 and weaponRng:NextNumber() < traitLuck then id = WeaponConfig.RollDrop(weaponRng, source, floor, share) end -- Scavenger trait
	if id then grantWeapon(player, data, id, "drop") end
	return id
end

function Actions.WeaponBuy(player, data, id)
	id = tostring(id)
	local w = WeaponConfig.ById[id]
	if not w or not w.price then return { ok = false, msg = "Not for sale" } end
	local window = WeaponConfig.Window(os.time())
	local st = data.Weapons.Stock
	if st.Window ~= window then
		st.Window = window
		st.Bought = {}
	end
	local left = (WeaponConfig.Stock(window)[id] or 0) - (st.Bought[id] or 0)
	if left <= 0 then return { ok = false, msg = w.name .. " is sold out - wait for the restock!" } end
	if data.Coins < w.price then
		return { ok = false, msg = "Not enough " .. Config.CurrencyName .. " (" .. Config.FormatKi(w.price, player) .. ")" }
	end
	data.Coins -= w.price
	st.Bought[id] = (st.Bought[id] or 0) + 1
	grantWeapon(player, data, id, "bought")
	return { ok = true, id = id, left = left - 1 }
end

-- Silah fighterə 1 dəfə taxılır, çıxarılmır. Dəyişmək üçün replace = true lazımdır (köhnə silah silinir).
function Actions.WeaponEquip(player, data, uid, id, replace)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	if id == nil or id == false then return { ok = false, msg = "Weapons cannot be removed from a fighter" } end
	id = tostring(id)
	if not WeaponConfig.ById[id] then return { ok = false, msg = "Unknown weapon" } end
	if item.weapon == id then return { ok = true, weapon = item.weapon } end
	local old = item.weapon
	if old and replace ~= true then
		return { ok = false, confirm = true, msg = "Previous weapon (" .. WeaponConfig.ById[old].name .. ") will be deleted. Are you sure?" }
	end
	if weaponFree(data, id, uid) <= 0 then return { ok = false, msg = "No free " .. WeaponConfig.ById[id].name } end
	if old then
		data.Weapons.Owned[old] = math.max(0, (data.Weapons.Owned[old] or 0) - 1)
	end
	item.weapon = id
	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	syncTools(player) -- taxılan silah Backpack-dən çıxır
	return { ok = true, weapon = item.weapon }
end

-- Infinity Tower ------------------------------------------------------------
-- Client 4 fighter uid-i və mərtəbəni göndərir; nəticəni server hesablayır.
local towerLast: { [Player]: number } = {}
local zenkaiLast: { [Player]: number } = {}

local function grantTowerRewards(player: Player, data, floor: number, cycle: number?)
	local rewards = TowerConfig.Rewards(floor, cycle)
	for _, r in ipairs(rewards) do
		if r.kind == "Ki" then
			data.Coins += r.amount
			data.TotalEarned += r.amount
		elseif r.kind == "DragonBalls" then
			data.DragonBalls = (data.DragonBalls or 0) + r.amount
		elseif r.kind == "Senzu" then
			data.Senzu = math.min(TowerConfig.Senzu.max, (data.Senzu or 0) + r.amount)
		elseif r.kind == "Capsule" then
			-- inventar dolu olsa belə verilir (mükafat itməsin)
			local uid = tostring(data.NextUid)
			data.NextUid += 1
			data.Capsules[uid] = r.id
		end
	end
	return rewards
end

local TOWER_LOSS_COOLDOWN = 60 -- uduzandan sonra yenidən döyüşmək üçün gözləmə (saniyə)
local towerLossUntil: { [Player]: number } = {}

function Actions.TowerFight(player, data, uids, floor)
	floor = math.floor(tonumber(floor) or 0)
	local highest = data.Tower.Highest
	if floor < 1 or floor > TowerConfig.MaxFloor then return { ok = false, msg = "Bad floor" } end
	if floor > highest + 1 then return { ok = false, msg = "Clear floor " .. (highest + 1) .. " first" } end
	local now = os.clock()
	if now - (towerLast[player] or 0) < TowerConfig.FightCooldown then return { ok = false, msg = "Catch your breath..." } end
	local lossLeft = (towerLossUntil[player] or 0) - now
	if lossLeft > 0 then return { ok = false, msg = "Team lost - retry in " .. math.ceil(lossLeft) .. "s" } end

	if type(uids) ~= "table" then return { ok = false, msg = "Pick your fighters" } end
	local isBoss = TowerConfig.Bosses[floor] ~= nil -- trait bossPower
	local seen, team, power, teamItems = {}, {}, 0, {}
	for i = 1, TowerConfig.TeamSize do
		local uid = uids[i]
		if uid ~= nil then
			uid = tostring(uid)
			local item = data.Inventory[uid]
			if item and not seen[uid] then
				seen[uid] = true
				table.insert(team, uid)
				table.insert(teamItems, item)
				power += TowerConfig.ItemPower(item, isBoss)
			end
		end
	end
	if #team == 0 then return { ok = false, msg = "Pick your fighters" } end
	-- KO olmuş fighter döyüşə çıxa bilməz (bərpa vaxtı bitənə qədər)
	data.Tower.Downed = data.Tower.Downed or {}
	local nowT = os.time()
	for uid, t in pairs(data.Tower.Downed) do
		if t <= nowT then data.Tower.Downed[uid] = nil end
	end
	for _, uid in ipairs(team) do
		local t = data.Tower.Downed[uid]
		if t then
			local f = Config.FighterById[data.Inventory[uid].id]
			return { ok = false, msg = (f and f.name or "Fighter") .. " is knocked out - ready in " .. math.ceil((t - nowT) / 60) .. " min (or eat a Senzu Bean 🫘)" }
		end
	end
	power = math.floor(power * AuraConfig.Stat(data.Auras and data.Auras.Equipped, "power")) -- aura Power bonusu
	power = math.floor(power * ZenkaiConfig.PowerMult(data.Zenkai.Tree)) -- Zenkai skill Power bonusu
	power = math.floor(power * (1 + Config.UpgradeBonus("Damage", (data.Upgrades or {}).Damage or 0)) * wrathMult(player) * kaiokenMult(player)) -- Damage Boost upgrade + Wrath + Kaioken
	towerLast[player] = now

	local cycle = data.Tower.Cycle or 1
	local enemy = TowerConfig.Enemy(floor, cycle)
	local win = power >= enemy.power
	local firstClear = win and floor > highest -- cari climb-da irəliləyiş
	local newBest = win and floor > (data.Tower.Best or 0) -- bu dövrdə ilk dəfə (rank point, x2 shard, secret)

	-- KO: uduzanda komandanın hamısı yıxılır; qalib gələndə ardıcıl döyüşdə enemy ölənə qədər vuran fighterlər yıxılır (qatil sağ qalır)
	local knocked = {}
	do
		local list, raw = {}, 0
		for _, uid in ipairs(team) do
			local p = TowerConfig.ItemPower(data.Inventory[uid], isBoss)
			raw += p
			table.insert(list, { uid = uid, p = p })
		end
		table.sort(list, function(a, b) return a.p > b.p end)
		local k = raw > 0 and power / raw or 1
		local cum = 0
		for _, e in ipairs(list) do
			if win then
				cum += e.p * k
				if cum >= enemy.power then break end
			end
			table.insert(knocked, e.uid)
		end
	end
	for _, uid in ipairs(knocked) do
		data.Tower.Downed[uid] = os.time() + TowerConfig.KORecoverSeconds
	end

	-- Zenkai XP: hər döyüş komandadakı fighterlərin barını doldurur (məğlubiyyət daha çox)
	local zenkai = {}
	if now - (zenkaiLast[player] or 0) >= ZenkaiConfig.FightGap then
		zenkaiLast[player] = now
		local xp = math.floor(ZenkaiConfig.FightXP(floor, win, highest) * ZenkaiConfig.XPMult(data.Zenkai.Tree) * BlessingConfig.Mult("zenkai") * FarmLife.Boost(data, "zenkai"))
		for _, uid in ipairs(team) do
			local item = data.Inventory[uid]
			local f = Config.FighterById[item.id]
			local before = item.zk or 0
			if before < ZenkaiConfig.FighterMax then
				item.zxp = (item.zxp or 0) + math.floor(xp * Config.VariantXPMult(item.variant) * TraitConfig.XPMult(item.trait)) -- variant + trait Zenkai XP bonusu
				item.zk = before
				while item.zk < ZenkaiConfig.FighterMax and item.zxp >= ZenkaiConfig.XPNeed(item.zk) do
					item.zxp -= ZenkaiConfig.XPNeed(item.zk)
					item.zk += 1
					if item.zk % ZenkaiConfig.FighterPointEvery == 0 then
						data.Zenkai.Points += 1
						data.Zenkai.Earned += 1
					end
				end
				if item.zk >= ZenkaiConfig.FighterMax then item.zxp = 0 end
				if item.zk > before then
					notify(player, "ZENKAI! " .. (f and f.name or "Fighter") .. " reached Zenkai " .. item.zk .. " (+" .. (item.zk - before) .. " point)", "success")
					local slot = slotOfUid(data, uid)
					if slot then refreshSlot(player, slot) end
				end
			end
			table.insert(zenkai, { uid = uid, xp = math.floor(xp * Config.VariantXPMult(item.variant) * TraitConfig.XPMult(item.trait)), zk = item.zk, zxp = item.zxp, up = item.zk > before })
		end
	end
	-- Silah drop: yalnız boss / mini-boss otağı keçiləndə (DropGap ilə), boss cədvəli
	local weaponDrop
	if win then
		data.Weapons.Wins += 1
		if enemy.kind == "boss" or enemy.kind == "mini" then
			weaponDrop = rollWeaponDrop(player, data, "boss", floor, TraitConfig.DropLuck(teamItems))
			FarmLife.OnTowerWin(player, data, enemy.kind) -- Namek Dragon Ball şansı
		end
		checkSecretWeapons(player, data)
	end
	-- Evolution item: lore boss-u (EvolutionConfig.TowerDrops). Bu dövrdə ilk keçid zəmanətli, sonra şans + DropGap
	local evoItem
	if win and EvolutionConfig.TowerDrops[floor] then
		local guaranteed = newBest
		if guaranteed or now - (evoLast[player] or 0) >= EvolutionConfig.DropGap then
			evoItem = EvolutionConfig.RollTower(weaponRng, floor, enemy.kind, guaranteed)
			if not evoItem and wrathMult(player) > 1 then evoItem = EvolutionConfig.RollTower(weaponRng, floor, enemy.kind, false) end
			if evoItem then
				evoLast[player] = now
				grantEvoItem(player, data, evoItem, 1, enemy.name)
			end
		end
	end
	-- Trait Shard: hər qələbə (grunt/mini/boss), ilk keçid × FirstClearMult
	local shards = 0
	if win then
		local S = TraitConfig.Shards
		shards = S[enemy.kind] or S.grunt
		if newBest then shards *= S.FirstClearMult end
		data.Traits.Shards += shards
	end
	local rewards
	-- 200-ü bitirmək dövrü tamamlayır: növbəti dövr 1-dən, düşmənlər daha güclü
	local cycled = win and floor >= TowerConfig.MaxFloor
	if cycled then
		data.Tower.Cycle = cycle + 1
	end
	-- Mükafatlar (Ki / Dragon Ball / Kapsul) HƏR qələbədə verilir; rank point-lər yalnız ilk keçiddə
	if win then
		rewards = grantTowerRewards(player, data, floor, cycle)
	end
	if firstClear then
		data.Tower.Highest = floor
	end
	if newBest then
		data.Tower.Best = floor
		local rr = ZenkaiConfig.RankRewards[enemy.kind] -- oyunçu rankı (yalnız mini/boss)
		if rr then data.RankPoints = (data.RankPoints or 0) + rr end
		if enemy.kind == "boss" then
			notify(player, "Floor " .. floor .. ": " .. enemy.name .. " defeated!", "success")
		end
		-- Saga: zona bossu ilk dəfə (bütün dövrlərdə bir dəfə) -> hekayə + titul + həmişəlik Ki bonusu
		local saga = TowerConfig.Sagas and TowerConfig.Sagas[floor]
		data.Sagas = type(data.Sagas) == "table" and data.Sagas or {}
		if saga and not data.Sagas[tostring(floor)] then
			data.Sagas[tostring(floor)] = true
			pcall(function() remote("RemoteEvent", "StoryDialog"):FireClient(player, saga.speaker, saga.lines) end)
			notify(player, ("🏆 %s complete! Title: \"%s\" + %d%% Ki forever"):format(saga.name, saga.title, math.floor(TowerConfig.SagaKiBonus * 100 + 0.5)), "success")
			pcall(sagaTitle, player, data)
		end
	end
	-- uduzanda climb 1-ci mərtəbədən yenidən başlayır (Best qalır)
	if not win then
		data.Tower.Highest = 0
		towerLossUntil[player] = now + TOWER_LOSS_COOLDOWN
	end
	if cycled then
		data.Tower.Highest = 0 -- yeni dövr: mərtəbələr 1-dən
		data.Tower.Best = 0
		notify(player, "Tower cycle " .. cycle .. " complete! Cycle " .. (cycle + 1) .. ": enemies are ~11% stronger", "success")
	end
	if newBest or cycled then checkSecretWeapons(player, data) end -- yeni Best ilə secret şərti
	return {
		ok = true, win = win, floor = floor, team = team,
		power = power, enemyPower = enemy.power,
		firstClear = firstClear, rewards = rewards,
		highest = data.Tower.Highest, cycle = cycle, cycled = cycled,
		zenkai = zenkai,
		weapon = weaponDrop,
		evoItem = evoItem,
		knocked = knocked,
		traitShards = shards,
	}
end

-- Settings (SettingsUI.client.lua): oyunçunun görüntü ayarları DataStore-da saxlanır -----------
-- Offline earnings pəncərəsində "Take": gözləyən Ki verilir
function Actions.OfflineClaim(player, data)
	local p = data.OfflinePending
	local ki = type(p) == "table" and math.floor(tonumber(p.ki) or 0) or 0
	data.OfflinePending = nil
	player:SetAttribute("OfflineKi", nil)
	player:SetAttribute("OfflineSecs", nil)
	if ki <= 0 then return { ok = false, msg = "No offline earnings" } end
	data.Coins += ki
	data.TotalEarned += ki
	return { ok = true, msg = "+" .. Config.FormatKi(ki, player) .. " " .. Config.CurrencyName .. " (offline earnings)" }
end

-- Index completion reward: all fighters of a rarity discovered -> one claim (IndexRewardConfig)
function Actions.IndexClaim(player, data, rarityId)
	rarityId = tostring(rarityId)
	local reward = IndexRewardConfig.Rewards[rarityId]
	if not reward then return { ok = false, msg = "Unknown rarity" } end
	data.IndexClaimed = type(data.IndexClaimed) == "table" and data.IndexClaimed or {}
	if data.IndexClaimed[rarityId] then return { ok = false, msg = "Already claimed" } end
	local have, total = IndexRewardConfig.Progress(Config, rarityId, data.Discovered, data.DiscoveredVariants)
	if total == 0 or have < total then return { ok = false, msg = ("Discover all %s fighters first (%d/%d)"):format(rarityId, have, total) } end
	data.IndexClaimed[rarityId] = true
	local ki = IndexRewardConfig.KiAmount(rarityId, incomePerSecond(player, data))
	data.Coins += ki
	data.TotalEarned += ki
	local parts = { "+" .. Config.FormatKi(ki, player) .. " " .. Config.CurrencyName }
	if reward.shards > 0 then
		data.Traits.Shards += reward.shards
		table.insert(parts, "+" .. reward.shards .. " Trait Shards")
	end
	if reward.db > 0 then
		data.DragonBalls = (data.DragonBalls or 0) + reward.db
		table.insert(parts, "+" .. reward.db .. " Dragon Balls")
	end
	if reward.senzu > 0 then
		data.Senzu = math.min(TowerConfig.Senzu.max, (data.Senzu or 0) + reward.senzu)
		table.insert(parts, "+" .. reward.senzu .. " Senzu")
	end
	return { ok = true, msg = "📖 " .. rarityId .. " Index complete! " .. table.concat(parts, ", ") }
end

function Actions.SaveSettings(player, data, t)
	if type(t) ~= "table" then return { ok = false, msg = "Bad settings" } end
	local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
	data.Settings = type(data.Settings) == "table" and data.Settings or {}
	for _, s in ipairs(VisualSettings.List) do
		if type(t[s.key]) == "boolean" then data.Settings[s.key] = t[s.key] end
	end
	return { ok = true }
end

-- New-player guide (GuideCoach.client.lua): ids already shown. GuideReset shows them all again.
function Actions.GuideSeen(player, data, id)
	if type(id) ~= "string" or not require(Shared:WaitForChild("GuideConfig")).Ids[id] then return { ok = false, msg = "Bad id" } end
	data.Guide = type(data.Guide) == "table" and data.Guide or {}
	data.Guide[id] = true
	return { ok = true }
end
function Actions.GuideReset(player, data)
	data.Guide = { replay = true, at = os.time() }
	return { ok = true }
end

-- Trait Shop -------------------------------------------------------------------
-- Trait Shard ilə fighterə təsadüfi trait (1 slot, köhnəsi əvəzlənir). Pity: PityEvery reroll-da PityTier+ zəmanət.
-- confirm = false olanda və cari trait ConfirmTier+ olanda əvvəl təsdiq soruşulur.
local traitRng = Random.new()

function Actions.TraitReroll(player, data, uid, confirm)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	local def = Config.FighterById[item.id]
	local cost = TraitConfig.Cost(def and def.rarity)
	local t = data.Traits
	if t.Shards < cost then
		return { ok = false, msg = "Need " .. cost .. " Trait Shard" .. (cost > 1 and "s" or "") .. " (have " .. t.Shards .. ") - beat Tower floors!" }
	end
	local cur = TraitConfig.Get(item.trait)
	if cur and not confirm and TraitConfig.TierOrder(item.trait) >= TraitConfig.TierById[TraitConfig.ConfirmTier].order then
		return { ok = false, confirm = true, msg = "Replace " .. cur.name .. " (" .. cur.tier .. ")? It will be lost." }
	end
	t.Shards -= cost
	t.Rolls += 1
	-- pity hər fighterə özəldir: item.tp[tier]; ən güclü dolmuş qayda işləyir
	local tp = TraitConfig.PityOf(item)
	item.tp = tp
	for _, p in ipairs(TraitConfig.Pity) do tp[p.tier] = (tonumber(tp[p.tier]) or 0) + 1 end
	local minOrder, forced = 1, false
	for _, p in ipairs(TraitConfig.Pity) do
		if tp[p.tier] >= p.every then
			minOrder, forced = TraitConfig.TierById[p.tier].order, true
			break
		end
	end
	local id = TraitConfig.Roll(traitRng, minOrder, BlessingConfig.Mult("traitLuck") * wrathMult(player)) -- Gods' Blessing 1.5x + Broly's Wrath 2x Trait Luck
	local tr = TraitConfig.ById[id]
	local got = TraitConfig.TierById[tr.tier].order
	for _, p in ipairs(TraitConfig.Pity) do
		if got >= TraitConfig.TierById[p.tier].order then tp[p.tier] = 0 end
	end
	item.trait = id
	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	if got >= TraitConfig.TierById[TraitConfig.AnnounceTier].order then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				notify(other, player.DisplayName .. " rolled the " .. tr.tier .. " trait " .. tr.name .. "!", "success")
			end
		end
	end
	return { ok = true, trait = id, pity = forced, cost = cost, old = cur and cur.id or nil, tp = item.tp }
end

-- Zenkai Boost (rebirth): YALNIZ Ki sıfırlanır; pointlər + kiçik ümumi Ki bonusu verir
function Actions.ZenkaiBoost(player, data)
	local n = data.Rebirths or 0
	local cost = ZenkaiConfig.BoostCost(n)
	if data.Coins < cost then
		return { ok = false, msg = "Need " .. Config.FormatKi(cost, player) .. " " .. Config.CurrencyName .. " for Zenkai Boost" }
	end
	local pts = ZenkaiConfig.BoostPoints(n)
	data.Coins = 0
	data.Rebirths = n + 1
	data.Zenkai.Points += pts
	data.Zenkai.Earned += pts
	data.RankPoints = (data.RankPoints or 0) + ZenkaiConfig.RankPerBoost -- hər boost rank-ı artırır
	notify(player, "ZENKAI BOOST " .. data.Rebirths .. "! +" .. pts .. " Zenkai Points, +" .. ZenkaiConfig.RankPerBoost .. " Rank", "success")
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			notify(other, player.DisplayName .. " reached Zenkai Boost " .. data.Rebirths .. "!", "info")
		end
	end
	return { ok = true, boosts = data.Rebirths, points = pts }
end

-- Skill Tree: bir səviyyə al
function Actions.ZenkaiSkill(player, data, key)
	key = tostring(key)
	local s = ZenkaiConfig.SkillByKey[key]
	if not s then return { ok = false, msg = "Unknown skill" } end
	local tree = data.Zenkai.Tree
	local lock = ZenkaiConfig.Locked(key, tree)
	if lock then return { ok = false, msg = lock } end
	local cost = ZenkaiConfig.SkillCost(key, tree[key] or 0)
	if not cost then return { ok = false, msg = "Already maxed" } end
	local need = ZenkaiConfig.RankNeeded(tree)
	if (data.RankPoints or 0) < need then return { ok = false, msg = "Need Rank " .. need .. " points" } end
	local kiCost = ZenkaiConfig.SkillKiCost(key, tree[key] or 0) or 0
	if data.Zenkai.Points < cost then return { ok = false, msg = "Need " .. cost .. " Zenkai Points" } end
	if data.Coins < kiCost then
		return { ok = false, msg = "Need " .. Config.FormatKi(kiCost, player) .. " " .. Config.CurrencyName }
	end
	data.Zenkai.Points -= cost
	data.Coins -= kiCost
	tree[key] = (tree[key] or 0) + 1
	return { ok = true, key = key, level = tree[key] }
end

-- Aura Shop ------------------------------------------------------------------
-- Ki ilə aura roll. Yeni aura taxılandan daha nadirdirsə avtomatik taxılır.
-- Taxılan aura player attribute "Aura" ilə bütün klientlərə gedir (PlayerAura.client.lua göstərir).
local auraRng = Random.new()

local function setAuraAttr(player: Player, data)
	local id = data.Auras and data.Auras.Equipped or nil
	local changed = player:GetAttribute("Aura") ~= id
	player:SetAttribute("Aura", id)
	-- auranın Power bonusu bazadakı fighterlərin gücünə daxildir -> pad modellərini yenilə
	if changed then refreshAllSlots(player) end
end

function Actions.AuraRoll(player, data)
	local cost = AuraConfig.RollCost(data.Auras.PeakIncome)
	if data.Coins < cost then
		return { ok = false, msg = "Not enough " .. Config.CurrencyName .. " (" .. Config.FormatKi(cost, player) .. ")" }
	end
	data.Coins -= cost
	local a = data.Auras
	a.Pity += 1
	a.Rolls += 1
	local pityOrder = AuraConfig.RarityOrder(AuraConfig.PityRarity)
	local forced = a.Pity >= AuraConfig.PityEvery
	local upgBonus = Config.UpgradeBonus("AuraLuck", (data.Upgrades or {}).AuraLuck or 0)
	local id = AuraConfig.Roll(auraRng, forced and pityOrder or 1, AuraConfig.ShopLuck(a.PeakIncome, upgBonus) * BlessingConfig.Mult("auraLuck") * ((passesOf[player] and passesOf[player].AuraLuck) and 2 or 1))
	local aura = AuraConfig.ById[id]
	local got = AuraConfig.RarityOrder(aura.rarity)
	if got >= pityOrder then a.Pity = 0 end
	a.Owned[id] = (tonumber(a.Owned[id]) or 0) + 1

	local equipped = false
	local cur = AuraConfig.Get(a.Equipped)
	if not cur or aura.order > cur.order then
		a.Equipped = id
		equipped = true
		setAuraAttr(player, data)
	end

	if got >= AuraConfig.RarityOrder(AuraConfig.NotifyRarity) then
		notify(player, "You rolled " .. aura.name .. " (" .. aura.rarity .. ")!", "success")
	end
	if got >= AuraConfig.RarityOrder(AuraConfig.AnnounceRarity) then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				notify(other, player.DisplayName .. " rolled the " .. aura.rarity .. " aura " .. aura.name .. "!", "success")
			end
		end
	end
	return { ok = true, aura = id, equipped = equipped, pity = forced, cost = cost }
end

-- id = nil/false -> çıxar
function Actions.AuraEquip(player, data, id)
	local a = data.Auras
	if id == nil or id == false then
		a.Equipped = nil
	else
		id = tostring(id)
		if not AuraConfig.ById[id] or not a.Owned[id] then return { ok = false, msg = "You don't own that aura" } end
		a.Equipped = id
	end
	setAuraAttr(player, data)
	return { ok = true, equipped = a.Equipped }
end

-- Training Yard -------------------------------------------------------------
-- 3 fighter dummy-lərin qarşısında məşq edir (TrainingUI vizualı client-də), oyunçu oyunda olduqca
-- hər TrainingConfig.Interval saniyədə çox az Zenkai XP alır. MaxZenkai-dan yuxarı qaldırmır.
local trainClock: { [Player]: number } = {}

-- ticks = neçə interval (admin test üçün > 1 ola bilər)
local function trainingTick(player: Player, data, ticks: number)
	if type(data.Training) ~= "table" then data.Training = {} end
	local xpMult = ZenkaiConfig.XPMult(data.Zenkai.Tree) * (1 + Config.UpgradeBonus("Training", (data.Upgrades or {}).Training or 0))
	local cap = math.min(TrainingConfig.MaxZenkai, ZenkaiConfig.FighterMax)
	local changed = false
	for key, uid in pairs(data.Training) do
		local item = data.Inventory[uid]
		if not item then
			data.Training[key] = nil -- satılıb / fuse olunub
			changed = true
		elseif (item.zk or 0) < cap then
			local before = item.zk or 0
			local f = Config.FighterById[item.id]
			item.zk = before
			item.zxp = (item.zxp or 0) + TrainingConfig.TickXP(xpMult, Config.VariantXPMult(item.variant), TraitConfig.XPMult(item.trait)) * ticks
			while item.zk < cap and item.zxp >= ZenkaiConfig.XPNeed(item.zk) do
				item.zxp -= ZenkaiConfig.XPNeed(item.zk)
				item.zk += 1
				if item.zk % ZenkaiConfig.FighterPointEvery == 0 then
					data.Zenkai.Points += 1
					data.Zenkai.Earned += 1
				end
			end
			if item.zk >= ZenkaiConfig.FighterMax then
				item.zxp = 0
			elseif item.zk >= cap then
				item.zxp = math.min(item.zxp, ZenkaiConfig.XPNeed(item.zk) - 1) -- cap-da XP yığılmır
			end
			if item.zk > before then
				notify(player, "Training: " .. (f and f.name or "Fighter") .. " reached Zenkai " .. item.zk .. "!", "success")
				local slot = slotOfUid(data, uid)
				if slot then refreshSlot(player, slot) end
			end
			changed = true
		end
	end
	return changed
end

-- Time Chamber: oyunçu içəridə olduqca (attr InTimeChamber) hər YearSeconds = 1 il.
-- Seçilmiş 2 fighter: böyük Zenkai XP + item.htcY += 1 (King Kai Evolution tələbi). years = neçə il (admin test > 1)
local chamberClock: { [Player]: number } = {}
local function chamberTick(player: Player, data, years: number)
	if type(data.Chamber) ~= "table" then data.Chamber = {} end
	local xpMult = ZenkaiConfig.XPMult(data.Zenkai.Tree) * BlessingConfig.Mult("zenkai") * FarmLife.Boost(data, "zenkai")
	local cap = ZenkaiConfig.FighterMax
	local names = {}
	for key, uid in pairs(data.Chamber) do
		local item = data.Inventory[uid]
		if not item then
			data.Chamber[key] = nil
		else
			local f = Config.FighterById[item.id]
			item.htcY = math.min(TimeChamberConfig.MaxYears, (item.htcY or 0) + years)
			table.insert(names, f and f.name or "Fighter")
			local before = item.zk or 0
			if before < cap then
				item.zk = before
				item.zxp = (item.zxp or 0) + TimeChamberConfig.YearXP(xpMult, Config.VariantXPMult(item.variant), TraitConfig.XPMult(item.trait)) * years
				while item.zk < cap and item.zxp >= ZenkaiConfig.XPNeed(item.zk) do
					item.zxp -= ZenkaiConfig.XPNeed(item.zk)
					item.zk += 1
					if item.zk % ZenkaiConfig.FighterPointEvery == 0 then
						data.Zenkai.Points += 1
						data.Zenkai.Earned += 1
					end
				end
				if item.zk >= cap then item.zxp = 0 end
				if item.zk > before then
					notify(player, "⏳ Time Chamber: " .. (f and f.name or "Fighter") .. " reached Zenkai " .. item.zk .. "!", "success")
					local slot = slotOfUid(data, uid)
					if slot then refreshSlot(player, slot) end
				end
			end
		end
	end
	if #names > 0 then
		notify(player, "⏳ " .. (years > 1 and (years .. " years") or "A year") .. " passed in the Time Chamber: " .. table.concat(names, " & ") .. " trained hard!", "success")
	end
	return #names > 0
end

-- index = 1..Slots, uid = fighter (nil/"" = boşalt). Eyni fighter digər slotdadırsa, ora köçür.
function Actions.ChamberSet(player, data, index, uid)
	index = math.floor(tonumber(index) or 0)
	if index < 1 or index > TimeChamberConfig.Slots then return { ok = false, msg = "Bad slot" } end
	if type(data.Chamber) ~= "table" then data.Chamber = {} end
	local key = tostring(index)
	if uid == nil or uid == "" then
		data.Chamber[key] = nil
		return { ok = true }
	end
	uid = tostring(uid)
	if not data.Inventory[uid] then return { ok = false, msg = "Fighter not found" } end
	for k, u in pairs(data.Chamber) do
		if u == uid then data.Chamber[k] = nil end
	end
	data.Chamber[key] = uid
	return { ok = true }
end

-- Lore əlavələri (ExtrasConfig) ---------------------------------------------------------
-- Dragon Radar: bir dəfəlik alış
function Actions.RadarBuy(player, data)
	if data.Radar then return { ok = true } end
	local price = ExtrasConfig.Radar.price
	if data.Coins < price then return { ok = false, msg = "Bulma wants " .. Config.FormatKi(price, player) .. " " .. Config.CurrencyName .. " for the Dragon Radar" } end
	data.Coins -= price
	data.Radar = true
	notify(player, "📡 Dragon Radar acquired! It points to the nearest Dragon Ball.", "success")
	return { ok = true }
end

-- Kaioken: King Kai-ın yanında növbəti səviyyəni öyrən (sıra ilə)
function Actions.KaiokenLearn(player, data)
	local K = ExtrasConfig.Kaioken
	local nextLv = (data.Kaioken or 0) + 1
	local lv = K.Levels[nextLv]
	if not lv then return { ok = false, msg = "You mastered every Kaioken level!" } end
	local kk = workspace:FindFirstChild("KingKai")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not kk or not root or (kk:GetPivot().Position - root.Position).Magnitude > K.learnRange then
		return { ok = false, msg = "Go to King Kai to learn Kaioken!" }
	end
	if data.Coins < lv.learn then return { ok = false, msg = "King Kai wants " .. Config.FormatKi(lv.learn, player) .. " " .. Config.CurrencyName .. " to teach " .. lv.name } end
	data.Coins -= lv.learn
	data.Kaioken = nextLv
	notify(player, "🔥 King Kai taught you " .. lv.name .. "! (x" .. lv.mult .. " Power)", "success")
	return { ok = true, level = nextLv }
end

function Actions.KaiokenUse(player, data, level)
	local K = ExtrasConfig.Kaioken
	level = math.floor(tonumber(level) or 0)
	local lv = K.Levels[level]
	if not lv or level > (data.Kaioken or 0) then return { ok = false, msg = "You haven't learned that Kaioken yet" } end
	local now = os.time()
	if now < (tonumber(player:GetAttribute("KaiokenUntil")) or 0) then return { ok = false, msg = "Kaioken is already active!" } end
	local cd = (tonumber(player:GetAttribute("KaiokenCD")) or 0) - now
	if cd > 0 then return { ok = false, msg = "Your body needs rest - " .. formatTime(cd) } end
	player:SetAttribute("KaiokenLvl", level)
	player:SetAttribute("KaiokenUntil", now + lv.duration)
	player:SetAttribute("KaiokenCD", now + lv.duration + lv.cooldown)
	notify(player, "🔥 " .. string.upper(lv.name) .. "!! x" .. lv.mult .. " Power for " .. lv.duration .. "s", "success")
	return { ok = true }
end

-- Kaioken bitəndə: bədən gərginliyi (strain şansı ilə pad-dakı fighterlər KO)
local function kaiokenTick(player: Player, data)
	local untilT = tonumber(player:GetAttribute("KaiokenUntil"))
	if untilT and os.time() < untilT then
		-- boss döyüşündə yüksək Kaioken bədəni yorur: saniyədə maxHP × strain × 8% (x10 = 2%/s, x20 = 4%/s; standart regen 1%/s), 1 HP-dən aşağı salmır
		local lvNow = ExtrasConfig.Kaioken.Levels[tonumber(player:GetAttribute("KaiokenLvl")) or 0]
		local inBoss = player:GetAttribute("LegendaryState") == "Fight" or player:GetAttribute("BlackGokuState") == "Fight"
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if lvNow and lvNow.strain > 0 and inBoss and hum and hum.Health > 1 and player:GetAttribute("GodMode") ~= true then
			hum.Health = math.max(1, hum.Health - hum.MaxHealth * lvNow.strain * 0.08)
		end
		return
	end
	if not untilT then return end
	local lv = ExtrasConfig.Kaioken.Levels[tonumber(player:GetAttribute("KaiokenLvl")) or 0]
	player:SetAttribute("KaiokenUntil", nil)
	player:SetAttribute("KaiokenLvl", nil)
	if lv and lv.strain > 0 and math.random() < lv.strain then
		data.Tower.Downed = data.Tower.Downed or {}
		local t = os.time() + TowerConfig.KORecoverSeconds
		for _, uid in pairs(data.Placed) do data.Tower.Downed[uid] = t end
		notify(player, "💥 " .. lv.name .. " was too much! Your fighters collapsed (eat a Senzu Bean 🫘)", "error")
	else
		notify(player, "Kaioken faded. Your body held up!", "info")
	end
end

-- Flying Nimbus: buludu çağır / burax (bulud modeli server-də, uçuş client-də ExtrasUI)
local function nimbusUnlocked(data): boolean
	if data.Nimbus then return true end
	if (data.Quest and data.Quest.Index or 1) >= ExtrasConfig.Nimbus.questIndex then
		data.Nimbus = true
		return true
	end
	return false
end

local function makeNimbus(root: BasePart): Model
	local m = Instance.new("Model")
	m.Name = "Nimbus"
	local YEL, YEL2 = Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 240, 160)
	local base = root.CFrame * CFrame.new(0, -3.4, 0.4)
	local blobs = { { 0, 0, 0, 3.6 }, { 1.8, 0.2, 0.4, 2.8 }, { -1.8, 0.1, 0.3, 2.9 }, { 0.3, 0.3, 1.8, 2.6 }, { -0.4, 0.1, -1.6, 2.4 }, { 2.6, -0.1, 2.2, 1.8 } }
	local main
	for i, b in ipairs(blobs) do
		local p = Instance.new("Part")
		p.Name = i == 1 and "Core" or "Puff"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(b[4], b[4] * 0.75, b[4])
		p.CFrame = base * CFrame.new(b[1], b[2], b[3])
		p.Color = i % 2 == 0 and YEL2 or YEL
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Anchored = false
		p.Parent = m
		if main then
			local w = Instance.new("WeldConstraint"); w.Part0 = main; w.Part1 = p; w.Parent = p
		else
			main = p
		end
	end
	local trail = Instance.new("ParticleEmitter")
	trail.Color = ColorSequence.new(YEL2)
	trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.Lifetime = NumberRange.new(0.5, 0.9)
	trail.Rate = 25
	trail.Speed = NumberRange.new(0.5, 1)
	trail.Parent = main
	local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = main; w.Parent = main
	m.PrimaryPart = main
	return m
end

function Actions.NimbusToggle(player, data)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return { ok = false, msg = "No character" } end
	local cur = char:FindFirstChild("Nimbus")
	if cur then
		cur:Destroy()
		return { ok = true, on = false }
	end
	if not nimbusUnlocked(data) then
		return { ok = false, msg = "Only the pure of heart can ride the Flying Nimbus! Finish " .. (ExtrasConfig.Nimbus.questIndex - 1) .. " of Goku's contracts." }
	end
	if player:GetAttribute("InTimeChamber") then return { ok = false, msg = "The Nimbus can't fly in the Time Chamber" } end
	if player:GetAttribute("LegendaryState") or player:GetAttribute("BlackGokuState") then
		return { ok = false, msg = "The Nimbus can't be used during a boss fight" }
	end
	makeNimbus(root).Parent = char
	return { ok = true, on = true }
end

-- Boss döyüşü başlayanda (Legendary Intro/Fight, Black Goku Fight) açıq Nimbus avtomatik silinir
task.spawn(function()
	while true do
		task.wait(1)
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local nb = char and char:FindFirstChild("Nimbus")
			if nb and (p:GetAttribute("LegendaryState") or p:GetAttribute("BlackGokuState")) then
				nb:Destroy()
			end
		end
	end
end)

-- Piccolo (Kami's Lookout, KamiLookout.server.lua) yaxınlığındadırmı
local function nearPiccolo(player: Player): boolean
	local L = workspace:FindFirstChild("KamiLookout")
	local spot = L and L:FindFirstChild("PiccoloSpot")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return spot ~= nil and root ~= nil and (root.Position - spot.Position).Magnitude <= FusionConfig.PiccoloRange
end

function Actions.FusionLearn(player, data)
	if data.FusionLearned then return { ok = true, learned = true } end
	if not nearPiccolo(player) then return { ok = false, msg = "Find Piccolo at Kami's Lookout to learn the Fusion Dance" } end
	if data.Coins < FusionConfig.LearnCost then
		return { ok = false, msg = "Piccolo wants " .. Config.FormatKi(FusionConfig.LearnCost, player) .. " " .. Config.CurrencyName .. " worth of training first" }
	end
	data.Coins -= FusionConfig.LearnCost
	data.FusionLearned = true
	pcall(function()
		remote("RemoteEvent", "StoryDialog"):FireClient(player, "Piccolo", {
			"Hmph. So you want to learn the Fusion Dance.",
			"Only the right pair can fuse. Two fighters become ONE new warrior.",
			"Bring me a pair from the list. If you regret it, I can split them again. Now go - FU-SION-HA!",
		})
	end)
	return { ok = true, learned = true }
end

-- fighter yox olur: pad / Training Yard / Time Chamber / Tower KO siyahısından da çıxarılır
local function removeFighter(player: Player, data, uid: string)
	local slot = slotOfUid(data, uid)
	data.Inventory[uid] = nil
	for _, t in ipairs({ data.Training or {}, data.Chamber or {} }) do
		for k, u in pairs(t) do
			if u == uid then t[k] = nil end
		end
	end
	if data.Tower and data.Tower.Downed then data.Tower.Downed[uid] = nil end
	if slot then
		data.Placed[slot] = nil
		refreshSlot(player, slot)
	end
end

-- İki fighter (recipe.a + recipe.b) bir yeni unit olur: aUid qalır (pad-dadırsa yerində), bUid silinir.
function Actions.FusionDance(player, data, recipeId, aUid, bUid)
	if not data.FusionLearned then return { ok = false, msg = "Learn the Fusion Dance from Piccolo first" } end
	if not nearPiccolo(player) then return { ok = false, msg = "Fusion is performed at Kami's Lookout, next to Piccolo" } end
	local r = FusionConfig.ById[tostring(recipeId)]
	if not r then return { ok = false, msg = "That fusion doesn't exist" } end
	aUid, bUid = tostring(aUid), r.b and tostring(bUid) or nil
	if TradeMarket.IsFighterBusy(player, aUid) or (bUid and TradeMarket.IsFighterBusy(player, bUid)) then
		return { ok = false, msg = "Unlist fusion fighters from your Market Booth / Barter first!" }
	end
	local a, b = data.Inventory[aUid], bUid and data.Inventory[bUid] or nil
	if not a or a.id ~= r.a then return { ok = false, msg = "You need " .. FusionConfig.NameOf(r.a) } end
	if r.b and (not b or b.id ~= r.b) then return { ok = false, msg = "You need " .. FusionConfig.NameOf(r.b) } end
	local _, all, msg = FusionConfig.Check(r, { coins = data.Coins, balls = data.DragonBalls, shards = data.Traits.Shards, evoItems = data.EvoItems, who = player }, a, b)
	if not all then return { ok = false, msg = msg or "Not ready yet" } end

	-- xərc
	data.Coins -= r.ki
	data.DragonBalls = (data.DragonBalls or 0) - (r.balls or 0)
	data.Traits.Shards -= r.shards or 0
	for id, n in pairs(r.items or {}) do
		local left = (data.EvoItems[id] or 0) - n
		data.EvoItems[id] = left > 0 and left or nil
	end
	if r.years then
		local payer = (b and (b.htcY or 0) > (a.htcY or 0)) and b or a
		local left = (payer.htcY or 0) - r.years
		payer.htcY = left > 0 and left or nil
	end

	local item = FusionConfig.Result(r, a, b)
	if bUid then removeFighter(player, data, bUid) end
	data.Inventory[aUid] = item
	local isNew = markDiscovered(data, r.to, item.variant)
	local slot = slotOfUid(data, aUid)
	if slot then refreshSlot(player, slot) end
	syncTools(player)
	local toDef = Config.FighterById[r.to]
	remote("RemoteEvent", "EvolutionDone"):FireClient(player, { uid = aUid, from = r.a, to = r.to, partner = r.b or r.show, fusion = r.kind,
		variant = item.variant, level = item.level, rank = item.rank, zk = item.zk, weapon = item.weapon, trait = item.trait, isNew = isNew == true })
	task.delay(10.5, function() -- EvolutionCutscene bitəndən sonra
		if player.Parent then notify(player, "🕺 FU-SION-HA! " .. toDef.name .. " is born!" .. (isNew and "  (NEW in Index)" or ""), "success") end
	end)
	if Config.RarityById[toDef.rarity].order >= Config.RarityById.Divine.order then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then notify(other, "🕺 " .. player.DisplayName .. " fused " .. toDef.name .. " (" .. toDef.rarity .. ")!", "info") end
		end
	end
	return { ok = true, uid = aUid, to = r.to }
end

-- Split: fusion uniti valideynlərinə ayrılır (xərc geri qayıtmır). Birinci eyni uid ilə qalır, ikinci yeni uid alır.
function Actions.FusionSplit(player, data, uid)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item or not item.parts then return { ok = false, msg = "This fighter can't be split" } end
	if not nearPiccolo(player) then return { ok = false, msg = "Only Piccolo can split a fusion" } end
	if item.parts.b and countKeys(data.Inventory) >= Config.GetMaxInventory(passesOf[player]) then
		return { ok = false, msg = "Inventory full - free one slot first" }
	end
	local name = FusionConfig.NameOf(item.id)
	local a, b = FusionConfig.Split(item)
	if not a then return { ok = false, msg = "This fighter can't be split" } end
	data.Inventory[uid] = a
	if b then
		data.Inventory[tostring(data.NextUid)] = b
		data.NextUid += 1
	end
	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	syncTools(player)
	notify(player, "🕺 " .. name .. " split into " .. FusionConfig.NameOf(a.id) .. (b and (" + " .. FusionConfig.NameOf(b.id)) or "") .. ".", "info")
	return { ok = true }
end

-- Saiyan Zenkai (ExtrasConfig.SaiyanZenkai): Broly / Goku Black döyüşündə ölən oyunçunun squad-ındakı Saiyanlar güclənir
local saiyanLast: { [Player]: number } = {}
function saiyanZenkai(player: Player)
	local data = sessions[player]
	if not data then return end
	if player:GetAttribute("LegendaryState") ~= "Fight" and player:GetAttribute("BlackGokuState") ~= "Fight" then return end
	local SZ = ExtrasConfig.SaiyanZenkai
	if os.clock() - (saiyanLast[player] or -1e9) < SZ.cooldown then return end
	local list = {}
	for _, uid in pairs(data.Placed) do
		local item = data.Inventory[uid]
		if item then table.insert(list, { uid = uid, item = item, p = TowerConfig.ItemPower(item) }) end
	end
	table.sort(list, function(a, b) return a.p > b.p end)
	local names = {}
	for i = 1, math.min(SZ.squad, #list) do
		local uid, item = list[i].uid, list[i].item
		if SZ.ids[item.id] and (item.zk or 0) < ZenkaiConfig.FighterMax then
			item.zk = item.zk or 0
			item.zxp = (item.zxp or 0) + math.floor(ZenkaiConfig.XPNeed(item.zk) * SZ.xpFrac)
			while item.zk < ZenkaiConfig.FighterMax and item.zxp >= ZenkaiConfig.XPNeed(item.zk) do
				item.zxp -= ZenkaiConfig.XPNeed(item.zk)
				item.zk += 1
				if item.zk % ZenkaiConfig.FighterPointEvery == 0 then
					data.Zenkai.Points += 1
					data.Zenkai.Earned += 1
				end
			end
			if item.zk >= ZenkaiConfig.FighterMax then item.zxp = 0 end
			local f = Config.FighterById[item.id]
			table.insert(names, f and f.name or "?")
			local slot = slotOfUid(data, uid)
			if slot then refreshSlot(player, slot) end
		end
	end
	if #names > 0 then
		saiyanLast[player] = os.clock()
		notify(player, "💥 SAIYAN ZENKAI! " .. table.concat(names, ", ") .. " came back from defeat stronger (+Zenkai XP)!", "success")
	end
end
Players.PlayerRemoving:Connect(function(p) saiyanLast[p] = nil end)

-- Gravity Room (Capsule Corp): növbəti gravitasiya səviyyəsini al
function Actions.GravityUpgrade(player, data)
	local G = ExtrasConfig.Gravity.Levels
	local nextLv = (data.GravityLevel or 1) + 1
	local lv = G[nextLv]
	if not lv then return { ok = false, msg = "Your Gravity Room is at maximum (500x)!" } end
	if data.Coins < lv.price then return { ok = false, msg = "Bulma wants " .. Config.FormatKi(lv.price, player) .. " " .. Config.CurrencyName .. " for " .. lv.name } end
	data.Coins -= lv.price
	data.GravityLevel = nextLv
	notify(player, "🏋️ Gravity Room upgraded to " .. lv.name .. "! Training gives x" .. lv.mult .. " Ki" .. (lv.extra > 0 and (" for +" .. math.floor(lv.extra / 60) .. " min longer") or ""), "success")
	return { ok = true, level = nextLv }
end

-- Gravity Dome boost-u (EventsServer TrainBoostMult/TrainBoostUntil verir) Gravity Room səviyyəsinə görə əvəz olunur.
-- GravBoostFor = artıq düzəldilmiş boost-un bitmə vaxtı (təkrar uzadılmasın)
local function gravityTick(player: Player, data)
	local untilT = tonumber(player:GetAttribute("TrainBoostUntil")) or 0
	if untilT <= os.time() or player:GetAttribute("GravBoostFor") == untilT then return end
	local lv = ExtrasConfig.Gravity.Levels[data.GravityLevel or 1]
	if not lv then return end
	local newUntil = untilT + lv.extra
	player:SetAttribute("GravBoostFor", newUntil)
	player:SetAttribute("TrainBoostUntil", newUntil)
	player:SetAttribute("TrainBoostMult", lv.mult)
	if (data.GravityLevel or 1) > 1 then
		notify(player, "🏋️ " .. lv.name .. " training: x" .. lv.mult .. " Ki for " .. math.floor((newUntil - os.time()) / 60) .. " minutes!", "success")
		-- ağır gravitasiya Training Yard-dakı fighterləri də gücləndirir (Zenkai XP)
		local ticks = ((data.GravityLevel or 1) - 1) * (ExtrasConfig.Gravity.ZenkaiTicksPerLevel or 0)
		if ticks > 0 and next(data.Training or {}) ~= nil and trainingTick(player, data, ticks) then
			notify(player, "🏋️ Your Training Yard fighters trained under " .. lv.name .. " too: +" .. ticks .. " min of Zenkai XP!", "success")
		end
	end
end

-- Plot atributu "TrainingData" (JSON): hamı plotdakı məşq edən fighterləri + Zenkai barını görsün (TrainingUI)
local function publishTraining(player: Player, data)
	local plot = plotOf[player]
	if not plot then return end
	local list = {}
	for i = 1, TrainingConfig.Slots do
		local uid = type(data.Training) == "table" and data.Training[tostring(i)]
		local item = uid and data.Inventory[uid]
		if item then
			list[i] = { id = item.id, level = item.level, variant = item.variant, rank = item.rank, zk = item.zk or 0,
				zxp = math.floor(item.zxp or 0), weapon = item.weapon, trait = item.trait }
		else
			list[i] = false
		end
	end
	local json = HttpService:JSONEncode(list)
	if plot:GetAttribute("TrainingData") ~= json then plot:SetAttribute("TrainingData", json) end
end

-- index = 1..Slots, uid = fighter (nil/"" = slotu boşalt). Eyni fighter başqa slotdadırsa, ora köçür.
function Actions.TrainSet(player, data, index, uid)
	index = math.floor(tonumber(index) or 0)
	if index < 1 or index > TrainingConfig.Slots then return { ok = false, msg = "Bad slot" } end
	if type(data.Training) ~= "table" then data.Training = {} end
	local key = tostring(index)
	if uid == nil or uid == "" then
		data.Training[key] = nil
		return { ok = true }
	end
	uid = tostring(uid)
	if not data.Inventory[uid] then return { ok = false, msg = "Fighter not found" } end
	for k, u in pairs(data.Training) do
		if u == uid then data.Training[k] = nil end
	end
	data.Training[key] = uid
	return { ok = true }
end

-- Senzu Bean ----------------------------------------------------------------
-- Bütün KO fighterləri sağaldır. Bean yoxdursa Korin-dən Ki ilə alınır (TowerConfig.SenzuCost).
function Actions.SenzuUse(player, data)
	local downed = data.Tower.Downed or {}
	local now = os.time()
	local n = 0
	for uid, t in pairs(downed) do
		if t > now and data.Inventory[uid] then n += 1 end
	end
	if n == 0 then return { ok = false, msg = "No knocked-out fighters - save your Senzu Beans!" } end
	local bought = false
	if (data.Senzu or 0) > 0 then
		data.Senzu -= 1
	else
		local cost = TowerConfig.SenzuCost(incomePerSecond(player, data))
		if data.Coins < cost then
			return { ok = false, msg = "No Senzu Beans - Korin sells one for " .. Config.FormatKi(cost, player) .. " " .. Config.CurrencyName }
		end
		data.Coins -= cost
		bought = true
	end
	data.Tower.Downed = {}
	towerLossUntil[player] = nil -- tam sağalan komanda dərhal yenidən döyüşə bilər
	local msg = "🫘 Senzu Bean! " .. n .. " fighter" .. (n > 1 and "s" or "") .. " fully healed" .. (bought and " (bought from Korin)" or "")
	notify(player, msg, "success")
	return { ok = true, msg = msg, healed = n, senzu = data.Senzu }
end

-- Shenron ---------------------------------------------------------------------
local ShenronEvent: RemoteEvent = remote("RemoteEvent", "ShenronSummon") -- client effekti (ShenronUI)

function Actions.ShenronWish(player, data, wishId)
	local w = ShenronConfig.ById[tostring(wishId)]
	if not w then return { ok = false, msg = "Unknown wish" } end
	local now = os.time()
	local readyAt = (data.ShenronAt or 0) + ShenronConfig.Cooldown
	if now < readyAt then
		return { ok = false, msg = "Shenron is resting - wait " .. formatTime(readyAt - now) }
	end
	if (data.DragonBalls or 0) < ShenronConfig.BallCost then
		return { ok = false, msg = "You need " .. ShenronConfig.BallCost .. " Dragon Balls to summon Shenron" }
	end
	local granted
	if w.id == "Riches" then
		local ki = math.max(w.minKi, math.floor(incomePerSecond(player, data) * w.incomeSeconds))
		data.Coins += ki
		data.TotalEarned += ki
		granted = "+" .. Config.FormatKi(ki, player) .. " " .. Config.CurrencyName
	elseif w.id == "Capsule" then
		local best
		for _, c in ipairs(Config.Capsules) do
			if data.TotalEarned >= c.unlockEarned and (not best or c.price > best.price) then best = c end
		end
		if not best then return { ok = false, msg = "No capsule unlocked yet" } end
		local uid = tostring(data.NextUid)
		data.NextUid += 1
		data.Capsules[uid] = best.id
		granted = best.name .. " (inventory, E)"
	elseif w.id == "Potential" then
		data.Traits.Shards += w.shards
		granted = "+" .. w.shards .. " Trait Shards"
	elseif w.id == "Revive" then
		data.Tower.Downed = {}
		towerLossUntil[player] = nil
		data.Senzu = math.min(TowerConfig.Senzu.max, (data.Senzu or 0) + w.senzu)
		granted = "all fighters healed, +" .. w.senzu .. " Senzu Beans"
	end
	data.DragonBalls -= ShenronConfig.BallCost
	data.ShenronAt = now
	ShenronEvent:FireClient(player, w.id)
	notify(player, "🐉 Your wish has been granted: " .. granted, "success")
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			notify(other, "🐉 " .. player.DisplayName .. " summoned Shenron and wished for " .. w.name .. "!", "info")
		end
	end
	return { ok = true, wish = w.id, msg = granted }
end

-- King Kai Evolution -------------------------------------------------------------
-- Fighter (uid) eyni nüsxə qalır, id üst formaya keçir: level / variant / rank / Zenkai / trait / silah saxlanılır.
-- Füzyonda partnyor fighterin bir nüsxəsi xərclənir (əvvəl pad-da olmayan, ən zəif). Onun silahı sahibində qalır.
local EvolveEvent: RemoteEvent = remote("RemoteEvent", "EvolutionDone") -- client effekti (EvolutionUI)
remote("RemoteEvent", "EvolutionWorld") -- yaxındakı digər oyunçular: işıq sütunu (EvolutionWorldFX.client.lua)

local function evoPartnerUid(player: Player, data, partnerId: string, exceptUid: string): string?
	local best, bestKey
	for u, it in pairs(data.Inventory) do
		if u ~= exceptUid and it.id == partnerId and not TradeMarket.IsFighterBusy(player, u) and not expeditionUids(data)[u] then
			local busy = slotOfUid(data, u) ~= nil
			for _, tu in pairs(data.Training or {}) do
				if tu == u then busy = true end
			end
			local key = (busy and 1e15 or 0) + TowerConfig.ItemPower(it)
			if not bestKey or key < bestKey then best, bestKey = u, key end
		end
	end
	return best
end

function Actions.Evolve(player, data, uid, evoId)
	uid = tostring(uid)
	local item = data.Inventory[uid]
	if not item then return { ok = false, msg = "Fighter not found" } end
	local evo = EvolutionConfig.ById[tostring(evoId)]
	if not evo or evo.from ~= item.id then return { ok = false, msg = "This fighter can't take that form" } end
	local toDef = Config.FighterById[evo.to]
	local fromDef = Config.FighterById[evo.from]
	if not toDef or not fromDef then return { ok = false, msg = "Unknown form" } end
	local cost = EvolutionConfig.CostOf(evo, toDef.rarity)
	if (item.level or 1) < cost.level then
		return { ok = false, msg = "King Kai: \"Train harder!\" Reach Lv " .. cost.level .. " first" }
	end
	if (item.zk or 0) < cost.zk then
		return { ok = false, msg = "Needs Zenkai " .. cost.zk .. " (Tower / Training Yard)" }
	end
	if (item.htcY or 0) < cost.years then
		return { ok = false, msg = ("Needs %d years of Time Chamber training (%d/%d)"):format(cost.years, item.htcY or 0, cost.years) }
	end
	local inv = data.EvoItems or {}
	for id, n in pairs(cost.items) do
		if (inv[id] or 0) < n then
			local it = EvolutionConfig.ItemById[id]
			return { ok = false, msg = ("Missing %s (%d/%d) - %s"):format(it.name, inv[id] or 0, n, it.source) }
		end
	end
	if (data.DragonBalls or 0) < cost.balls then return { ok = false, msg = "Needs " .. cost.balls .. " Dragon Balls" } end
	if data.Traits.Shards < cost.shards then return { ok = false, msg = "Needs " .. cost.shards .. " Trait Shards" } end
	if data.Coins < cost.ki then
		return { ok = false, msg = "Needs " .. Config.FormatKi(cost.ki, player) .. " " .. Config.CurrencyName }
	end
	local partnerUid
	if cost.partner then
		partnerUid = evoPartnerUid(player, data, cost.partner, uid)
		if not partnerUid then
			local p = Config.FighterById[cost.partner]
			return { ok = false, msg = "Fusion partner needed: " .. (p and p.name or cost.partner) }
		end
	end

	-- xərc
	data.Coins -= cost.ki
	data.DragonBalls -= cost.balls
	data.Traits.Shards -= cost.shards
	if cost.years > 0 then
		item.htcY = (item.htcY or 0) - cost.years
		if item.htcY <= 0 then item.htcY = nil end
	end
	for id, n in pairs(cost.items) do
		inv[id] -= n
		if inv[id] <= 0 then inv[id] = nil end
	end
	if partnerUid then
		local s = slotOfUid(data, partnerUid)
		data.Inventory[partnerUid] = nil
		if s then
			data.Placed[s] = nil
			refreshSlot(player, s)
		end
		for k, tu in pairs(data.Training or {}) do
			if tu == partnerUid then data.Training[k] = nil end
		end
		if data.Tower.Downed then data.Tower.Downed[partnerUid] = nil end
	end

	-- forma dəyişir: Power yeni formadan × PowerBonus, gəlir köhnə formadan × KiGrowth (Config.ItemBaseIncome)
	item.kiId = item.kiId or evo.from
	item.kiMult = (tonumber(item.kiMult) or 1) * EvolutionConfig.KiGrowth
	local stars = EvolutionConfig.Stars(item) -- evoP dəyişməzdən əvvəl
	item.evoP = (tonumber(item.evoP) or 1) * EvolutionConfig.PowerBonus
	item.id = evo.to
	item.evo = stars + 1
	local isNew = markDiscovered(data, evo.to, item.variant)
	local slot = slotOfUid(data, uid)
	if slot then refreshSlot(player, slot) end
	publishTraining(player, data)
	syncTools(player)
	EvolveEvent:FireClient(player, { uid = uid, from = evo.from, to = evo.to, evo = evo.id, variant = item.variant,
		level = item.level, rank = item.rank, zk = item.zk, weapon = item.weapon, trait = item.trait,
		partner = cost.partner, isNew = isNew == true })
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		for _, other in ipairs(Players:GetPlayers()) do
			local r = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r and (r.Position - root.Position).Magnitude < 250 then
				remote("RemoteEvent", "EvolutionWorld"):FireClient(other, { evo = evo.id, pos = root.Position, who = player.DisplayName })
			end
		end
	end
	task.delay((evo.cutsceneTime or 10.6) - 0.1, function() -- kinematika bitəndən sonra
		if player.Parent then
			notify(player, "⚡ " .. fromDef.name .. " evolved into " .. toDef.name .. "!" .. (isNew and "  (NEW in Index)" or ""), "success")
		end
	end)
	if Config.RarityById[toDef.rarity].order >= Config.RarityById.Divine.order then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				notify(other, "⚡ " .. player.DisplayName .. " evolved " .. fromDef.name .. " into " .. toDef.name .. " (" .. toDef.rarity .. ")!", "info")
			end
		end
	end
	return { ok = true, uid = uid, to = evo.to, consumed = partnerUid }
end

RequestFn.OnServerInvoke = function(player, action, ...)
	local data = sessions[player]
	if not data then return { ok = false, msg = "Still loading..." } end
	if type(action) ~= "string" or not Actions[action] then return { ok = false, msg = "Unknown action" } end
	local now = os.clock()
	local perAction = lastRequest[player]
	if not perAction then
		perAction = {}
		lastRequest[player] = perAction
	end
	if perAction[action] and now - perAction[action] < 0.15 then
		return { ok = false, msg = "Slow down!" }
	end
	perAction[action] = now
	local ok, result = pcall(Actions[action], player, data, ...)
	if not ok then
		warn("[KFF] Action error", action, result)
		return { ok = false, msg = "Something went wrong" }
	end
	pushData(player)
	return result
end

-- Game passes ---------------------------------------------------------------
-- Saga titulu (TowerConfig.Sagas): ən yüksək keçilmiş saganın adı başın üstündə (VIP-dən yuxarıda)
function sagaTitle(player: Player, data)
	local char = player.Character
	local head = char and (char:FindFirstChild("Head") or char:WaitForChild("Head", 5))
	if not head then return end
	local best
	for floorStr in pairs(data.Sagas or {}) do
		local f = tonumber(floorStr)
		if f and TowerConfig.Sagas[f] and (not best or f > best) then best = f end
	end
	local old = head:FindFirstChild("SagaTitle")
	if old then old:Destroy() end
	if not best then return end
	local s = TowerConfig.Sagas[best]
	player:SetAttribute("SagaTitle", s.title)
	local bb = Instance.new("BillboardGui")
	bb.Name = "SagaTitle"
	bb.Size = UDim2.fromOffset(200, 26)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.MaxDistance = 90
	bb.Parent = head
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "🏆 " .. s.title
	t.TextColor3 = s.color
	t.TextStrokeTransparency = 0
	t.Parent = bb
end

local function addVipTitle(player: Player)
	local char = player.Character
	if not char or not (passesOf[player] and passesOf[player].VIP) then return end
	local head = char:FindFirstChild("Head") or char:WaitForChild("Head", 5)
	if not head or head:FindFirstChild("VipTitle") then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "VipTitle"
	bb.Size = UDim2.fromOffset(120, 34)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 80
	bb.Parent = head
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "[VIP]"
	t.TextColor3 = Color3.fromRGB(255, 200, 50)
	t.TextStrokeTransparency = 0
	t.Parent = bb
end

-- Offline Plus: girişdəki offline müddət yadda saxlanır; pass yüklənəndə (async) fərq əlavə olunur
local offlineJoin: { [Player]: { away: number, income: number, done: boolean? } } = {}
local function applyOfflinePlus(player: Player)
	local j, data = offlineJoin[player], sessions[player]
	if not j or j.done or not data then return end
	j.done = true
	local base = math.floor(math.min(j.away, Config.OfflineMaxSeconds) * j.income * Config.OfflineRate)
	local plusSecs = math.min(j.away, Config.OfflinePlusMaxSeconds)
	local extra = math.floor(plusSecs * j.income * Config.OfflinePlusRate) - base
	if extra <= 0 then return end
	local p = type(data.OfflinePending) == "table" and data.OfflinePending or { ki = 0, secs = 0 }
	data.OfflinePending = { ki = (tonumber(p.ki) or 0) + extra, secs = math.max(tonumber(p.secs) or 0, plusSecs) }
	player:SetAttribute("OfflineKi", data.OfflinePending.ki)
	player:SetAttribute("OfflineSecs", data.OfflinePending.secs)
end

local function grantPass(player: Player, key: string, announce: boolean)
	local owned = passesOf[player]
	if not owned or owned[key] then return end
	owned[key] = true
	if key == "VIP" then addVipTitle(player) end
	if key == "OfflinePlus" then applyOfflinePlus(player) end
	if announce then
		notify(player, "Thanks for buying " .. Config.GamePassByKey[key].name .. "!", "success")
	end
	pushData(player)
end

local function loadPasses(player: Player)
	for _, gp in ipairs(Config.GamePasses) do
		if gp.id and gp.id > 0 then
			task.spawn(function()
				local ok, has = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gp.id)
				end)
				if ok and has then grantPass(player, gp.key, false) end
			end)
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then return end
	for _, gp in ipairs(Config.GamePasses) do
		if gp.id == passId then
			grantPass(player, gp.key, true)
		end
	end
end)

-- Studio-only testing: set a player attribute like TestPass_DoubleKi = true
-- (in the Server view during a playtest) to try a pass without buying it.
local function hookStudioTesting(player: Player)
	if not RunService:IsStudio() then return end
	player.AttributeChanged:Connect(function(attr)
		local key = string.match(attr, "^TestPass_(.+)$")
		if key and Config.GamePassByKey[key] and player:GetAttribute(attr) == true then
			grantPass(player, key, true)
		end
	end)
end

-- Developer Products ---------------------------------------------------------
-- Alış yalnız data DataStore-a yazılandan sonra PurchaseGranted olur. data.Receipts son 60 alışı saxlayır:
-- Roblox eyni receipt-i yenidən göndərsə məhsul ikinci dəfə verilmir.
local function productIncome(player: Player, data): number
	local kiBoost = (tonumber(data.KiBoostUntil) or 0) > os.time() and 2 or 1
	return incomePerSecond(player, data) / (eventIncomeMult(player) * wrathMult(player) * kiBoost)
end

local function grantProduct(player: Player, data, p): string
	local now = os.time()
	if p.kind == "ki" then
		local ki = math.max(p.min or 0, math.floor(productIncome(player, data) * 60 * p.minutes))
		data.Coins += ki -- TotalEarned artırmır: kapsul kilidlərini pulla keçmək olmasın
		return "+" .. Config.FormatKi(ki, player) .. " " .. Config.CurrencyName
	elseif p.kind == "kiBoost" then
		data.KiBoostUntil = math.max(now, tonumber(data.KiBoostUntil) or 0) + p.seconds
		player:SetAttribute("KiBoostUntil", data.KiBoostUntil)
		return "2x Ki active for " .. formatTime(data.KiBoostUntil - now)
	elseif p.kind == "luckBoost" then
		data.LuckBoostUntil = math.max(now, tonumber(data.LuckBoostUntil) or 0) + p.seconds
		player:SetAttribute("LuckBoostUntil", data.LuckBoostUntil)
		return "2x Luck active for " .. formatTime(data.LuckBoostUntil - now)
	elseif p.kind == "balls" then
		data.DragonBalls = (data.DragonBalls or 0) + p.amount
		return "+" .. p.amount .. " Dragon Balls"
	elseif p.kind == "shards" then
		data.Traits.Shards += p.amount
		return "+" .. p.amount .. " Trait Shards"
	end
	error("unknown product kind " .. tostring(p.kind))
end

local function processReceipt(info)
	local NOT = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local data = player and sessions[player]
	local p = Config.DevProductById[info.ProductId]
	if not data or not p then return NOT end -- oyunçu qayıdanda Roblox yenidən göndərir
	if noSave[player] and not RunService:IsStudio() then return NOT end -- data yüklənməyib: veririk, sonra itir
	data.Receipts = type(data.Receipts) == "table" and data.Receipts or {}
	for _, id in ipairs(data.Receipts) do
		if id == info.PurchaseId then return Enum.ProductPurchaseDecision.PurchaseGranted end
	end
	local ok, msg = pcall(grantProduct, player, data, p)
	if not ok then warn("[KFF] product grant failed", msg) return NOT end
	table.insert(data.Receipts, info.PurchaseId)
	while #data.Receipts > 60 do table.remove(data.Receipts, 1) end
	local saved = saveData(player, false)
	pushData(player)
	if not saved and not RunService:IsStudio() then
		-- yadda saxlanmadı: Roblox yenidən cəhd edəcək; receipt siyahıda qalır ki, ikinci dəfə verilməsin
		return NOT
	end
	notify(player, "🛍️ " .. p.name .. ": " .. msg .. "!", "success")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
MarketplaceService.ProcessReceipt = processReceipt
-- Studio test: ServerStorage.KFF_ReceiptTest:Invoke(player, productKey, purchaseId) (id = 0 olan məhsullar da)
if RunService:IsStudio() then
	local t = Instance.new("BindableFunction")
	t.Name = "KFF_ReceiptTest"
	t.OnInvoke = function(player: Player, key: string, purchaseId: string)
		for i, dp in ipairs(Config.DevProducts) do
			if dp.key == key then
				local fake = dp.id > 0 and dp.id or -i
				Config.DevProductById[fake] = dp
				return processReceipt({ PlayerId = player.UserId, ProductId = fake, PurchaseId = purchaseId })
			end
		end
	end
	t.Parent = game:GetService("ServerStorage")
end

-- Player lifecycle ----------------------------------------------------------
local STARTER_CAPSULE = "Meadow" -- hər girişdə verilən pulsuz kapsul (GameConfig.Capsules id)
local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local ki = Instance.new("IntValue"); ki.Name = "Ki"; ki.Parent = ls
	local kps = Instance.new("IntValue"); kps.Name = "Ki/s"; kps.Parent = ls
	ls.Parent = player

	local data = loadData(player)
	if not player.Parent then
		releaseLock(player)
		noSave[player] = nil
		return
	end
	sessions[player] = data
	do -- Ki səviyyəsi (Config.KiTiers): artanda xəbər ver, bazadakı yazıları yeni rəqəmlə yaz
		local _, shown = Config.KiTier(data.TotalEarned)
		player:SetAttribute("KiTierMult", shown)
		player:GetAttributeChangedSignal("KiTierMult"):Connect(function()
			local d = sessions[player]
			local now = Config.KiMult(player)
			if not d or now == shown then return end
			if now > shown then
				local level = Config.KiTier(d.TotalEarned)
				notify(player, "⚡ KI LEVEL " .. level .. "! All Ki numbers are now x" .. Config.FormatNumber(now / shown) .. ": your Ki, income and prices", "success")
			end
			shown = now
			pcall(updatePadLocks, player)
			pcall(updateFighterKiLabels, player, d)
		end)
	end
	player:SetAttribute("Aura", data.Auras.Equipped)
	passesOf[player] = {}
	hookStudioTesting(player)
	loadPasses(player)

	-- Offline earning: oflayn olduğun müddət (max Config.OfflineMaxSeconds) × son gəlir × Config.OfflineRate.
	-- Avtomatik verilmir: data.OfflinePending-də saxlanır, OfflineEarningsUI.client.lua pəncərəsində "Take" (Actions.OfflineClaim).
	local rawAway = math.max(0, os.time() - (tonumber(data.LastLeave) or os.time()))
	offlineJoin[player] = { away = rawAway, income = tonumber(data.LastIncome) or 0 }
	local away = math.min(rawAway, Config.OfflineMaxSeconds)
	local gain = math.floor(math.max(0, away) * (tonumber(data.LastIncome) or 0) * Config.OfflineRate)
	data.LastLeave = nil
	if gain > 0 then
		local prev = type(data.OfflinePending) == "table" and data.OfflinePending or { ki = 0, secs = 0 }
		-- alınmamış köhnə məbləğ qalır, amma ümumi müddət 6 saatı keçmir
		data.OfflinePending = {
			ki = (tonumber(prev.ki) or 0) + gain,
			secs = math.min(Config.OfflineMaxSeconds, (tonumber(prev.secs) or 0) + math.max(0, away)),
		}
	end
	if type(data.OfflinePending) == "table" and (tonumber(data.OfflinePending.ki) or 0) > 0 then
		player:SetAttribute("OfflineKi", data.OfflinePending.ki)
		player:SetAttribute("OfflineSecs", data.OfflinePending.secs)
	end
	-- Offline Plus pass artıq yüklənibsə (adətən async gəlir -> grantPass çağırır)
	if passesOf[player] and passesOf[player].OfflinePlus then applyOfflinePlus(player) end
	player:SetAttribute("KiBoostUntil", tonumber(data.KiBoostUntil) or 0)
	player:SetAttribute("LuckBoostUntil", tonumber(data.LuckBoostUntil) or 0)

	local plot = assignPlot(player)
	if plot then
		plotOf[player] = plot
		refreshAllSlots(player)
	else
		notify(player, "Server is full of farms!", "error")
	end

	player.CharacterAdded:Connect(function(char)
		-- Saiyan Zenkai: boss döyüşündə ölüm -> Saiyan fighterlərə Zenkai XP
		local hum = char:WaitForChild("Humanoid", 10)
		if hum then
			hum.Died:Connect(function()
				pcall(saiyanZenkai, player)
			end)
		end
		task.wait(0.2)
		teleportToPlot(player)
		addVipTitle(player)
		if sessions[player] then pcall(sagaTitle, player, sessions[player]) end
		pcall(syncTools, player) -- respawn-da Backpack təmizlənir
	end)
	if player.Character then task.spawn(teleportToPlot, player) end

	-- Yeni oyunçu: Meadow kapsulundan random fighter dərhal ilk boş slota qoyulur (bir dəfə).
	-- StarterTutorial.client.lua player attribute "StarterFighter" (= slot) ilə onu göstərir.
	local starter = Config.CapsuleById[STARTER_CAPSULE] and STARTER_CAPSULE or (Config.Capsules[1] and Config.Capsules[1].id)
	local gotFighter
	if not data.StarterGiven and plot then -- plot yoxdursa (server dolu) növbəti girişdə verilir
		data.StarterGiven = true
		local isNewPlayer = countKeys(data.Inventory) == 0 and countKeys(data.Capsules) == 0 and countKeys(data.Eggs) == 0
		local f = (plot and starter and isNewPlayer) and rollFighter(Config.CapsuleById[starter]) or nil
		if f then
			local uid = tostring(data.NextUid)
			data.NextUid += 1
			data.Inventory[uid] = { id = f.id, level = 1, variant = "Normal", rank = "E" }
			markDiscovered(data, f.id, "Normal")
			local slot
			for i = 1, unlockedOf(data) do
				local s = tostring(i)
				if not data.Placed[s] and not data.Eggs[s] then slot = s break end
			end
			if slot then
				data.Placed[slot] = uid
				refreshSlot(player, slot)
				player:SetAttribute("StarterFighter", slot)
			end
			gotFighter = f.name or f.id
		end
	end

	pushData(player)
	if gotFighter then
		notify(player, "Welcome to " .. Config.GameName .. "! Your first fighter: " .. gotFighter .. "!", "success")
	else
		notify(player, "Welcome back to " .. Config.GameName .. "!", "success")
	end
end

local function onPlayerRemoving(player: Player)
	pcall(TradeMarket.OnPlayerRemoving, player)
	-- offline earning üçün: çıxanda gəlir və vaxt yadda saxlanır
	local sd = sessions[player]
	if sd then
		-- müvəqqəti boostlar (Blessing, Gravity, Broly's Wrath) offline gəlirə keçmir
		local kiBoost = (tonumber(sd.KiBoostUntil) or 0) > os.time() and 2 or 1 -- 2x Ki dev product da keçmir
		sd.LastIncome = math.floor(incomePerSecond(player, sd) / (eventIncomeMult(player) * wrathMult(player) * kiBoost))
		sd.LastLeave = os.time()
	end
	saveData(player, true)
	local plot = plotOf[player]
	if plot then clearPlot(plot) end
	sessions[player] = nil
	plotOf[player] = nil
	lastRequest[player] = nil
	towerLast[player] = nil
	weaponLast[player] = nil
	trainClock[player] = nil
	chamberClock[player] = nil
	passesOf[player] = nil
	noSave[player] = nil
	offlineJoin[player] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end

game:BindToClose(function()
	if RunService:IsStudio() and not store then return end
	local pending = 0
	for _, p in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			saveData(p, true)
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 25 do task.wait(0.2) end
end)

-- Pad-lardakı Ki avtomatik götürülür (hər saniyə, gəlir döngüsündə)
local function autoCollectKi(player: Player, data)
	if not data.PadKi then return end
	local total = 0
	for slot, v in pairs(data.PadKi) do
		local amt = math.floor(v)
		if amt > 0 then
			data.PadKi[slot] -= amt
			total += amt
		end
	end
	if total > 0 then
		data.Coins += total
		data.TotalEarned += total
	end
end

-- Ki-ni hər fighter-in pad-ına bölüşdürür (gəlir payına görə)
local function distributeKi(player: Player, data, inc: number)
	data.PadKi = data.PadKi or {}
	local sum = 0
	local list = {}
	for slot, uid in pairs(data.Placed) do
		local item = data.Inventory[uid]
		if item then
			local v = itemIncome(item)
			sum += v
			table.insert(list, { slot = slot, v = v })
		end
	end
	if sum <= 0 then return end
	for _, e in ipairs(list) do
		data.PadKi[e.slot] = (data.PadKi[e.slot] or 0) + inc * e.v / sum
	end
end

-- Income + egg loop ---------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(1)
		for player, data in pairs(sessions) do
			local inc = incomePerSecond(player, data)
			if inc > 0 then
				distributeKi(player, data, inc)
				autoCollectKi(player, data)
				pcall(updateFighterKiLabels, player, data)
				-- ödəniş siqnalı: farm döyüşləri bu saya görə vurur (RemoteEvent lazım deyil, qonşular da görür)
				local plot = plotOf[player]
				if plot then plot:SetAttribute("KiTick", ((plot:GetAttribute("KiTick") or 0) + 1) % 1e6) end
				-- Aura roll qiyməti üçün ən yüksək gəlir (auranın öz Ki bonusu çıxılır)
				local base = inc / AuraConfig.Stat(data.Auras.Equipped, "ki")
				if base > data.Auras.PeakIncome then data.Auras.PeakIncome = base end
			end
			tickEggs(player, data)
			-- Training Yard: hər Interval saniyədə bir dəfə
			trainClock[player] = (trainClock[player] or 0) + 1
			if trainClock[player] >= TrainingConfig.Interval then
				trainClock[player] = 0
				pcall(trainingTick, player, data, 1)
			end
			-- Time Chamber: içəridə olduqca hər YearSeconds = 1 il (attr ChamberYear = növbəti ilə qədər irəliləyiş 0..1)
			if player:GetAttribute("InTimeChamber") then
				chamberClock[player] = (chamberClock[player] or 0) + 1
				if chamberClock[player] >= TimeChamberConfig.YearSeconds then
					chamberClock[player] = 0
					pcall(chamberTick, player, data, 1)
				end
				player:SetAttribute("ChamberYear", chamberClock[player] / TimeChamberConfig.YearSeconds)
			end
			pcall(kaiokenTick, player, data)
			pcall(gravityTick, player, data)
			pcall(FarmLife.Tick, player, data)
			pcall(updateGadgetSockets, player, data)
			-- Master & Disciple sinerjisi: hər 45 saniyədə pad-dakı tələbələrə Dojo Zenkai XP verir
			if (data.Life and (tonumber(data.Life.Play) or 0) % SynergyConfig.DojoEverySeconds == 0) then
				local syn = SynergyConfig.Evaluate(data.Placed, data.Inventory)
				local xpMult = ZenkaiConfig.XPMult(data.Zenkai and data.Zenkai.Tree)
				for slot, st in pairs(syn.slots) do
					if st.disciple then
						local uid = data.Placed[slot]
						local item = uid and data.Inventory[uid]
						if item and (item.zk or 0) < ZenkaiConfig.FighterMax then
							local before = item.zk or 0
							item.zk = before
							item.zxp = (item.zxp or 0) + math.max(5, math.floor(TrainingConfig.TickXP(xpMult, Config.VariantXPMult(item.variant), TraitConfig.XPMult(item.trait)) * 0.6))
							while item.zk < ZenkaiConfig.FighterMax and item.zxp >= ZenkaiConfig.XPNeed(item.zk) do
								item.zxp -= ZenkaiConfig.XPNeed(item.zk)
								item.zk += 1
								if item.zk % ZenkaiConfig.FighterPointEvery == 0 then
									data.Zenkai.Points += 1
									data.Zenkai.Earned += 1
								end
							end
							if item.zk > before then
								local f = Config.FighterById[item.id]
								notify(player, "🟢 Master & Disciple Link: " .. (f and f.name or "Fighter") .. " reached Zenkai " .. item.zk .. "!", "success")
								refreshSlot(player, slot)
							end
						end
					end
				end
			end
			pushData(player)
			pcall(publishTraining, player, data)
		end
	end
end)

-- Training Yard prompt (xəritədəki TrainingDojo.Yard) -> TrainingUI.client.lua pəncərəni açır
task.spawn(function()
	local dojo
	for _ = 1, 30 do
		dojo = workspace:FindFirstChild("TrainingDojo", true)
		if dojo then break end
		task.wait(2)
	end
	local yard = dojo and dojo:FindFirstChild("Yard")
	if not (yard and yard:IsA("BasePart")) then
		warn("[KFF] TrainingDojo.Yard tapılmadı, Training Yard prompt-u yoxdur")
		return
	end
	local old = yard:FindFirstChild("OpenTraining")
	if old then old:Destroy() end
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "OpenTraining"
	pp.ActionText = "Train Fighters"
	pp.ObjectText = "Master Roshi  •  Training"
	pp.HoldDuration = 0
	pp.MaxActivationDistance = 24 -- Yard 44 stud endədir: kənar dummy-lərdən də görünsün
	-- dojo piştaxtasındakı "OpenFighters" (E) prompt-u bunu gizlədirdi: ayrıca düymə + həmişə görünür
	pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonY
	pp.RequiresLineOfSight = false
	local counter=dojo:FindFirstChild("Counter")
 if counter and counter:IsA("BasePart") then
  local holder=yard:FindFirstChild("DojoService") or Instance.new("Attachment")
  holder.Name="DojoService"
  holder.Position=yard.CFrame:PointToObjectSpace(counter.Position)
  holder.Parent=yard
  pp.MaxActivationDistance=33
  pp.UIOffset=Vector2.new(0,41)
  pp.Parent=holder
 else
  pp.Parent=yard
 end
end)

-- Hər plot-un öz Training Yard-ı (PlotTraining: "TRAINING" lövhəsi + Mat/Dummy): ortada görünməz anchor + prompt
task.spawn(function()
	local plots = workspace:WaitForChild("Plots", 60)
	if not plots then return end
	for _, plot in ipairs(plots:GetChildren()) do
		local old = plot:FindFirstChild("_TrainingAnchor")
		if old then old:Destroy() end
		local yard = PlotTraining.Find(plot)
		if not yard then
			warn("[KFF] " .. plot.Name .. ": Training Yard tapılmadı (TRAINING lövhəsi / Mat / Dummy)")
		else
			local a = Instance.new("Part")
			a.Name = "_TrainingAnchor"
			a.Size = Vector3.new(1, 1, 1)
			a.Transparency = 1
			a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false
			a.CFrame = CFrame.new(yard.center + Vector3.new(0, 3, 0))
			a.Parent = plot
			local pp = Instance.new("ProximityPrompt")
			pp.Name = "OpenTraining"
			pp.ActionText = "Train Fighters"
			pp.ObjectText = "Training Yard (Zenkai)"
			pp.HoldDuration = 0
			pp.MaxActivationDistance = 22
			pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			pp.KeyboardKeyCode = Enum.KeyCode.F
			pp.GamepadKeyCode = Enum.KeyCode.ButtonY
			pp.RequiresLineOfSight = false
			pp.Parent = a
		end
	end
end)

-- Autosave every 90 seconds
task.spawn(function()
	while true do
		task.wait(90)
		for player in pairs(sessions) do
			task.spawn(saveData, player)
		end
	end
end)

-- Leaderboard board ---------------------------------------------------------
-- Shows all-time top earners once the place is published (OrderedDataStore);
-- in unpublished Studio tests it shows players in the current server.
local orderedStore
do
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore("KiFighterFarm_TotalEarned_v" .. Config.DataVersion)
	end)
	if ok and store then orderedStore = result end
end

local nameCache: { [number]: string } = {}
local function nameFor(userId: number): string
	if nameCache[userId] then return nameCache[userId] end
	local p = Players:GetPlayerByUserId(userId)
	if p then nameCache[userId] = p.DisplayName return p.DisplayName end
	local ok, name = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
	name = ok and name or ("Player " .. userId)
	nameCache[userId] = name
	return name
end

local function renderBoard(entries)
	local model = workspace:FindFirstChild("Leaderboard")
	if not model then return end
	local list = model.Board.Gui.List
	for i = 1, 10 do
		local row = list:FindFirstChild("Row" .. i)
		local e = entries[i]
		if row then
			row.PName.Text = e and e.name or "---"
			row.Value.Text = e and (Config.FormatKiTotal(e.value) .. " " .. Config.CurrencyName) or ""
		end
	end
end

local function updateBoard()
	local entries = {}
	if orderedStore then
		-- push current players' totals, then read the global top 10
		for player, data in pairs(sessions) do
			pcall(function()
				orderedStore:SetAsync("u_" .. player.UserId, math.floor(data.TotalEarned))
			end)
		end
		local ok, pages = pcall(function()
			return orderedStore:GetSortedAsync(false, 10)
		end)
		if ok and pages then
			for _, item in ipairs(pages:GetCurrentPage()) do
				local userId = tonumber(string.match(item.key, "%d+"))
				if userId then
					table.insert(entries, { name = nameFor(userId), value = item.value })
				end
			end
			renderBoard(entries)
			return
		end
	end
	for player, data in pairs(sessions) do
		table.insert(entries, { name = player.DisplayName, value = math.floor(data.TotalEarned) })
	end
	table.sort(entries, function(a, b) return a.value > b.value end)
	renderBoard(entries)
end

-- lövhə indi FarmLife-dadır (4 stat növbə ilə: Ki / Power / Tower / Zenkai Boost); updateBoard köhnə istinad üçün qalır

-- Server API for other server scripts (EventsServer, ConveyorServer) --------
-- Lives in ServerStorage, so clients can never call it.
local function teamPower(data): number
	local total = 0
	local syn = SynergyConfig.Evaluate(data.Placed, data.Inventory)
	for slot, uid in pairs(data.Placed) do
		local item = data.Inventory[uid]
		local f = item and Config.FighterById[item.id]
		if f then
			local mult = 1
			local ok, v = pcall(Config.VariantMult, item.variant)
			if ok and type(v) == "number" then mult = v end
			local synPower = (syn.slots[slot] and syn.slots[slot].powerMult) or 1
			total += f.power * (1 + 0.15 * ((item.level or 1) - 1)) * mult * ZenkaiConfig.FighterPowerMult(item.zk) * WeaponConfig.PowerMult(item.weapon)
				* TraitConfig.PowerMult(item.trait) * (tonumber(item.evoP) or 1) * Config.ScaleMult(item.scale) * MajinConfig.PowerMult(item.majin) * synPower
		end
	end
	return math.floor(total * (1 + Config.UpgradeBonus("Damage", (data.Upgrades or {}).Damage or 0)))
end

-- Scouter easter egg: pad-dakı komandanın gücü ilk dəfə 9000-i keçəndə (bir dəfə, data.Over9000)
task.spawn(function()
	while true do
		task.wait(5)
		for player, data in pairs(sessions) do
			-- Scouter.client.lua bu atributu oxuyur (oyunçuya baxıb T = güc səviyyəsi)
			player:SetAttribute("PowerLevel", teamPower(data))
			player:SetAttribute("HasScouter", ((data.Upgrades or {}).Scouter or 0) > 0) -- Upgrades > Scouter (T)
			if not data.Over9000 and teamPower(data) > 9000 then
				data.Over9000 = true
				notify(player, "📡 Scouter: Your power level... IT'S OVER 9000!!!", "success")
				for _, other in ipairs(Players:GetPlayers()) do
					if other ~= player then
						notify(other, "📡 " .. player.DisplayName .. "'s power level is OVER 9000!", "info")
					end
				end
			end
		end
	end
end)

-- Daily / Playtime / Sirli Kapsul mükafatları üçün (FarmLife.Grant): fighter inventar limitini keçə bilər — mükafat itmir
local function rewardFighter(player: Player, data, id: string, variant: string?): string
	local f = Config.FighterById[id]
	if not f then return "?" end
	variant = Config.VariantById[tostring(variant)] and tostring(variant) or "Normal"
	local uid = tostring(data.NextUid)
	data.NextUid += 1
	data.Inventory[uid] = { id = f.id, level = 1, variant = variant, rank = "E" }
	markDiscovered(data, f.id, variant)
	return Config.DisplayName(f.id, variant)
end
local function rewardCapsule(player: Player, data, n: number): string
	local best
	for _, c in ipairs(Config.Capsules) do
		if (data.TotalEarned or 0) >= (c.unlockEarned or 0) and (not best or (c.unlockEarned or 0) >= (best.unlockEarned or 0)) then
			best = c
		end
	end
	best = best or Config.Capsules[1]
	for _ = 1, math.max(1, math.floor(n or 1)) do
		local uid = tostring(data.NextUid)
		data.NextUid += 1
		data.Capsules[uid] = best.id
	end
	return best.name
end

FarmLife.Init({
	sessions = sessions,
	pushData = pushData,
	notify = notify,
	incomePerSecond = incomePerSecond,
	giveFighter = rewardFighter,
	giveCapsule = rewardCapsule,
	refreshSlot = refreshSlot,
	teamPower = teamPower,
	dataVersion = Config.DataVersion,
	padHolder = function(player: Player, slot: string)
		local plot = plotOf[player]
		local pad = plot and getPad(plot, slot)
		return pad and pad:FindFirstChild("Fighter")
	end,
	isTradeBusy = TradeMarket.IsFighterBusy,
})
for name, fn in pairs(FarmLife.Actions) do Actions[name] = fn end

TradeMarket.Init({
	sessions = sessions,
	pushData = pushData,
	saveData = saveData,
	notify = notify,
	itemIncome = itemIncome,
	slotOfUid = slotOfUid,
	refreshSlot = refreshSlot,
	expeditionUids = expeditionUids,
	markDiscovered = markDiscovered,
	inventoryFull = function(player: Player, data, extra: number?): boolean
		return countKeys(data.Inventory) + (extra or 1) > Config.GetMaxInventory(passesOf[player])
	end,
})
for name, fn in pairs(TradeMarket.Actions) do Actions[name] = fn end

local api = Instance.new("BindableFunction")
api.Name = "KFF_ServerApi"
api.OnInvoke = function(method: string, player: Player, ...)
	local data = sessions[player]
	if method == "IsReady" then return data ~= nil end
	-- false = bu sessiya saxlanmayacaq (data yüklənmədi / kilid itdi): verilən mükafat itər
	if method == "WillSave" then return data ~= nil and not noSave[player] end
	if method == "HasPass" then return passesOf[player] ~= nil and passesOf[player][tostring((...))] == true end
	if not data then return nil end
	if method == "AddKi" then
		local amount = math.max(0, math.floor(tonumber((...)) or 0))
		data.Coins += amount
		data.TotalEarned += amount
		pushData(player)
		return amount
	elseif method == "AddZeni" then
		local amount = math.max(0, math.floor(tonumber((...)) or 0))
		data.Zeni = (tonumber(data.Zeni) or 0) + amount
		pushData(player)
		return data.Zeni
	elseif method == "QuestEvent" then
		local event = tostring((...))
		questEvent(data, event)
		-- Meteor Raid: golem öldürülüb (EventsServer hər iştirakçı üçün çağırır) -> çox az ehtimalla silah
		if event == "Raid" then
			rollWeaponDrop(player, data, "raid", nil)
			data.Traits.Shards += TraitConfig.Shards.raid
		end
		pushData(player)
		return true
	elseif method == "AddNamekBalls" then
		FarmLife.AddNamek(player, data, tonumber((...)) or 0, select(2, ...))
		pushData(player)
		return true
	elseif method == "AdminLife" then
		local res = FarmLife.Admin(player, data, tostring((...)))
		pushData(player)
		return res
	elseif method == "AddDragonBalls" then
		local amount = math.max(0, math.floor(tonumber((...)) or 0))
		data.DragonBalls = (data.DragonBalls or 0) + amount
		pushData(player)
		return data.DragonBalls
	elseif method == "TakeDragonBalls" then
		-- BlackGokuService: ritual üçün top xərclənir. Çatmırsa false + mövcud say
		local amount = math.max(0, math.floor(tonumber((...)) or 0))
		local have = data.DragonBalls or 0
		if have < amount then return false, have end
		data.DragonBalls = have - amount
		pushData(player)
		return true, data.DragonBalls
	elseif method == "GetPower" then
		return math.floor(teamPower(data) * wrathMult(player) * kaiokenMult(player))
		elseif method == "GrantWrath" then
			-- Boss qələbəsi: oyunçuya Broly's Wrath verir (saniyə ilə müddət)
			local duration = math.max(0, math.floor(tonumber((...)) or 0))
			local untilT = os.time() + duration
			player:SetAttribute("WrathUntil", untilT)
			return untilT
	elseif method == "LegendaryWeaponDrop" then
			-- Legendary Super Saiyan qələbəsi: "legendary" şansları (Mythical silahlar daxil)
			local s = tonumber((...))
			local id = rollWeaponDrop(player, data, "legendary", nil, nil, s and math.clamp(s, 0, 1))
			data.Traits.Shards += TraitConfig.Shards.legendary
			notify(player, "+" .. TraitConfig.Shards.legendary .. " Trait Shards!", "success")
			pushData(player)
			return id
		elseif method == "LegendaryWeaponRoll" then
			-- Broly sandığı: silahı yalnız roll edir (vermir), sandıq açılanda LegendaryWeaponGrant verir
			local t = os.clock()
			if t - (weaponLast[player] or 0) < WeaponConfig.DropGap then return nil end
			weaponLast[player] = t
			-- share = oyunçunun boss zərər payı (0..1): az vuran nadir silah çətin çıxarır, Mythical üçün minimum pay lazımdır
			local share = tonumber((...))
			if share then share = math.clamp(share, 0, 1) end
			local id = WeaponConfig.RollDrop(weaponRng, "legendary", nil, share)
			if not id and wrathMult(player) > 1 then id = WeaponConfig.RollDrop(weaponRng, "legendary", nil, share) end
			return id
		elseif method == "LegendaryWeaponGrant" then
			local id = tostring((...))
			if not WeaponConfig.ById[id] then return false end
			grantWeapon(player, data, id, "drop")
			pushData(player)
			return true
		elseif method == "WeaponDrop" then
		-- EventsServer bossları (Meteor Raid və s.): boss cədvəli ilə roll. Qaytarır: silah id-si və ya nil
		local s = tonumber((...)) -- ixtiyari: event boss zərər payı (0..1)
		local id = rollWeaponDrop(player, data, "boss", nil, nil, s and math.clamp(s, 0, 1))
		data.Traits.Shards += TraitConfig.Shards.eventBoss
		notify(player, "+" .. TraitConfig.Shards.eventBoss .. " Trait Shards!", "success")
		pushData(player)
		return id
	elseif method == "AddTraitShards" or method == "AdminGiveTraitShards" then
		local amount = math.clamp(math.floor(tonumber((...)) or 0), 0, 100000)
		data.Traits.Shards += amount
		pushData(player)
		return { ok = true, msg = "+" .. amount .. " Trait Shards (" .. data.Traits.Shards .. ")" }
	elseif method == "AdminIndex" then
		-- mode "all" = discover every fighter (Normal), "reset" = clear Index reward claims
		local mode = tostring((...))
		if mode == "reset" then
			data.IndexClaimed = {}
			pushData(player)
			return { ok = true, msg = "Index rewards reset" }
		end
		for _, f in ipairs(Config.Fighters) do markDiscovered(data, f.id, "Normal") end
		pushData(player)
		return { ok = true, msg = "All fighters discovered" }
	elseif method == "AdminTraitPity" then
		-- bütün fighterlərin trait pity-sini doldurur
		for _, item in pairs(data.Inventory) do
			local tp = TraitConfig.PityOf(item)
			tp[TraitConfig.PityTier] = TraitConfig.PityEvery
			item.tp = tp
		end
		pushData(player)
		return { ok = true, msg = "Next trait reroll on every fighter is " .. TraitConfig.PityTier .. "+" }
	elseif method == "AdminSetTrait" then
		-- pad-dakı ən güclü fighterə (və ya pad boşdursa inventardakı ən güclüsünə) seçilmiş trait-i verir
		local id = tostring((...))
		local tr = TraitConfig.ById[id]
		if not tr then return { ok = false, msg = "Unknown trait" } end
		local bestUid, bestP
		for _, pool in ipairs({ data.Placed, data.Inventory }) do
			for k, v in pairs(pool) do
				local uid = pool == data.Placed and v or k
				local item = data.Inventory[uid]
				local p = item and TowerConfig.ItemPower(item) or -1
				if item and (not bestP or p > bestP) then bestUid, bestP = uid, p end
			end
			if bestUid then break end
		end
		if not bestUid then return { ok = false, msg = "No fighters" } end
		local item = data.Inventory[bestUid]
		item.trait = id
		local slot = slotOfUid(data, bestUid)
		if slot then refreshSlot(player, slot) end
		pushData(player)
		local def = Config.FighterById[item.id]
		return { ok = true, msg = tr.name .. " -> " .. (def and def.name or "fighter") }
	elseif method == "AdminOffline" then
		-- Offline earnings testi: n saat oflayn olmuş kimi pəncərəni açır (indiki gəlirlə)
		local hours = math.clamp(tonumber((...)) or 1, 0.01, 24)
		local secs = math.min(math.floor(hours * 3600), Config.OfflineMaxSeconds)
		local ki = math.floor(secs * incomePerSecond(player, data) * Config.OfflineRate)
		data.OfflinePending = { ki = math.max(1, ki), secs = secs }
		player:SetAttribute("OfflineSecs", secs)
		player:SetAttribute("OfflineKi", data.OfflinePending.ki)
		return { ok = true, msg = ("Offline %.1fh -> %s Ki pending"):format(secs / 3600, Config.FormatKi(data.OfflinePending.ki, player)) }
	elseif method == "AdminTrainingTick" then
		-- Training Yard testi: n interval-lıq XP-ni dərhal verir
		local n = math.clamp(math.floor(tonumber((...)) or 1), 1, 1000)
		local any = false
		for _ in pairs(data.Training or {}) do any = true break end
		if not any then return { ok = false, msg = "No fighters in Training Yard" } end
		trainingTick(player, data, n)
		pushData(player)
		return { ok = true, msg = "Training +" .. n .. " min (" .. n * TrainingConfig.XPPerTick .. " base XP)" }
	elseif method == "AdminExtras" then
		-- lore əlavələri testi: mode = "unlock" (Radar + Nimbus + bütün Kaioken), "gravity" (növbəti səviyyə pulsuz), "kaiokenReset" (cooldown sıfır)
		local mode = tostring((...))
		if mode == "unlock" then
			data.Radar, data.Nimbus, data.Kaioken = true, true, #ExtrasConfig.Kaioken.Levels
		elseif mode == "gravity" then
			data.GravityLevel = math.min(#ExtrasConfig.Gravity.Levels, (data.GravityLevel or 1) + 1)
		elseif mode == "kaiokenReset" then
			player:SetAttribute("KaiokenCD", nil)
			player:SetAttribute("KaiokenUntil", nil)
			player:SetAttribute("TrainCooldownUntil", nil)
		elseif mode == "sagaNext" or mode == "sagaReset" then
			-- Budokai saga testi: növbəti keçilməmiş saganı ver (hekayə + titul) / hamısını sıfırla
			data.Sagas = type(data.Sagas) == "table" and data.Sagas or {}
			if mode == "sagaReset" then
				data.Sagas = {}
			else
				local floors = {}
				for f in pairs(TowerConfig.Sagas) do table.insert(floors, f) end
				table.sort(floors)
				local nextF
				for _, f in ipairs(floors) do if not data.Sagas[tostring(f)] then nextF = f break end end
				if not nextF then return { ok = false, msg = "All sagas already complete" } end
				local saga = TowerConfig.Sagas[nextF]
				data.Sagas[tostring(nextF)] = true
				pcall(function() remote("RemoteEvent", "StoryDialog"):FireClient(player, saga.speaker, saga.lines) end)
			end
			pcall(sagaTitle, player, data)
		elseif mode:sub(1, 7) == "fusion:" then
			-- test: bu fusion üçün hər iki fighter + bütün xərc verilir (Piccolo-da fusion etmək qalır)
			local r = FusionConfig.ById[mode:sub(8)]
			if not r then return { ok = false, msg = "Unknown fusion" } end
			for _, id in ipairs({ r.a, r.b }) do
				local uid = tostring(data.NextUid)
				data.NextUid += 1
				data.Inventory[uid] = { id = id, level = r.level, variant = "Normal", rank = "E", zk = r.zk or 0, zxp = 0, htcY = r.years }
				markDiscovered(data, id, "Normal")
			end
			data.FusionLearned = true
			data.Coins += r.ki
			data.DragonBalls = (data.DragonBalls or 0) + (r.balls or 0)
			data.Traits.Shards += r.shards or 0
			for id, n in pairs(r.items or {}) do data.EvoItems[id] = (data.EvoItems[id] or 0) + n end
			syncTools(player)
		elseif mode == "fusionForget" then
			data.FusionLearned = nil -- öyrənmə pəncərəsini yenidən yoxlamaq üçün
		else
			return { ok = false, msg = "Unknown mode" }
		end
		pushData(player)
		return { ok = true, msg = "Extras: " .. mode .. " (Gravity Lv " .. (data.GravityLevel or 1) .. ")" }
	elseif method == "AdminChamberYears" then
		-- Time Chamber testi: seçilmiş 2 fighterə n il (XP + htcY) dərhal
		local n = math.clamp(math.floor(tonumber((...)) or 1), 1, 100)
		if not chamberTick(player, data, n) then return { ok = false, msg = "Pick fighters in the Time Chamber first" } end
		pushData(player)
		return { ok = true, msg = "Time Chamber +" .. n .. " years" }
	elseif method == "EvoEventRoll" then
		-- Broly / Goku Black sandığı: evolution item-ini yalnız roll edir (sandıq açılanda EvoGrant verir). { id, n } və ya nil
		local source, s = ...
		s = tonumber(s)
		local id, n = EvolutionConfig.RollEvent(weaponRng, tostring(source), s and math.clamp(s, 0, 1) or nil)
		if not id and wrathMult(player) > 1 then id, n = EvolutionConfig.RollEvent(weaponRng, tostring(source), s and math.clamp(s, 0, 1) or nil) end
		return id and { id = id, n = n } or nil
	elseif method == "EvoGrant" then
		local id, n = ...
		id = tostring(id)
		n = math.clamp(math.floor(tonumber(n) or 1), 1, 5)
		if not EvolutionConfig.ItemById[id] then return false end
		grantEvoItem(player, data, id, n)
		pushData(player)
		return true
	elseif method == "AdminEvoItems" then
		-- test: hər evolution item-indən n ədəd
		local n = math.clamp(math.floor(tonumber((...)) or 5), 1, 100)
		data.EvoItems = data.EvoItems or {}
		for _, it in ipairs(EvolutionConfig.Items) do
			data.EvoItems[it.id] = (data.EvoItems[it.id] or 0) + n
		end
		pushData(player)
		return { ok = true, msg = "+" .. n .. " of every Evolution item" }
	elseif method == "AdminEvoReady" then
		-- test: ən güclü evolve edilə bilən fighteri tələblərə çatdırır (level + Zenkai)
		local bestUid, bestP
		for u, it in pairs(data.Inventory) do
			if EvolutionConfig.ByFrom[it.id] then
				local p = TowerConfig.ItemPower(it)
				if not bestP or p > bestP then bestUid, bestP = u, p end
			end
		end
		if not bestUid then return { ok = false, msg = "No fighter that can evolve" } end
		local it = data.Inventory[bestUid]
		it.level = math.max(it.level or 1, 50)
		it.level = math.max(it.level or 1, 55)
		it.zk = math.max(it.zk or 0, 4)
		it.htcY = math.max(it.htcY or 0, 10)
		local slot = slotOfUid(data, bestUid)
		if slot then refreshSlot(player, slot) end
		pushData(player)
		return { ok = true, msg = Config.FighterById[it.id].name .. " -> Lv 55, Zenkai 4, 10 Time Chamber years" }
	elseif method == "AdminGiveWeapon" then
		local id = tostring((...))
		if not WeaponConfig.ById[id] then return { ok = false, msg = "Unknown weapon" } end
		grantWeapon(player, data, id, "drop")
		pushData(player)
		return { ok = true, msg = WeaponConfig.ById[id].name }
	elseif method == "GetBossPower" then
		-- Legendary boss döyüşü: yalnız ən güclü N fighter (SquadOwn = 5) döyüşə girir; gücləri (rank, Zenkai, variant, silah) × aura Power
		local powers = {}
		for _, uid in pairs(data.Placed) do
			local item = data.Inventory[uid]
			if item then table.insert(powers, TowerConfig.ItemPower(item)) end -- ItemPower silahı artıq daxil edir
		end
		table.sort(powers, function(a, b) return a > b end)
		local total = 0
		for i = 1, math.min(require(Shared:WaitForChild("LegendaryBossConfig")).SquadOwn, #powers) do
			total += powers[i]
		end
		return math.floor(total * AuraConfig.Stat(data.Auras and data.Auras.Equipped, "power") * (1 + Config.UpgradeBonus("Damage", (data.Upgrades or {}).Damage or 0)) * wrathMult(player) * kaiokenMult(player))
	elseif method == "LegendaryZenkai" then
			-- Broly: vurduğu zərər payına görə ən güclü N fighterə Zenkai XP (ZenkaiConfig.BossXPFull × pay)
			local share, n = ...
			share = math.clamp(tonumber(share) or 0, 0, 1)
			n = math.clamp(math.floor(tonumber(n) or 5), 1, 16)
			local base = math.floor(ZenkaiConfig.BossXPFull * share)
			if base <= 0 then return 0 end
			local list = {}
			for _, uid in pairs(data.Placed) do
				local item = data.Inventory[uid]
				if item then table.insert(list, { uid = uid, item = item, p = TowerConfig.ItemPower(item) }) end
			end
			table.sort(list, function(a, b) return a.p > b.p end)
			local given = 0
			for i = 1, math.min(n, #list) do
				local uid, item = list[i].uid, list[i].item
				local f = Config.FighterById[item.id]
				local before = item.zk or 0
				if before < ZenkaiConfig.FighterMax then
					local xp = math.floor(base * ZenkaiConfig.XPMult(data.Zenkai.Tree) * Config.VariantXPMult(item.variant) * TraitConfig.XPMult(item.trait))
					item.zxp = (item.zxp or 0) + xp
					item.zk = before
					given += 1
					while item.zk < ZenkaiConfig.FighterMax and item.zxp >= ZenkaiConfig.XPNeed(item.zk) do
						item.zxp -= ZenkaiConfig.XPNeed(item.zk)
						item.zk += 1
						if item.zk % ZenkaiConfig.FighterPointEvery == 0 then
							data.Zenkai.Points += 1
							data.Zenkai.Earned += 1
						end
					end
					if item.zk >= ZenkaiConfig.FighterMax then item.zxp = 0 end
					if item.zk > before then
						notify(player, "ZENKAI! " .. (f and f.name or "Fighter") .. " reached Zenkai " .. item.zk .. " (Broly)", "success")
						local slot = slotOfUid(data, uid)
						if slot then refreshSlot(player, slot) end
					end
				end
			end
			pushData(player)
			return given
		elseif method == "GetSquad" then
		-- ən güclü N fighter (boss döyüşündə oyunçunun yanında əsgər kimi görünür)
		local n = math.clamp(math.floor(tonumber((...)) or 6), 1, 16)
		local list = {}
		for _, uid in pairs(data.Placed) do
			local item = data.Inventory[uid]
			if item then
				table.insert(list, { id = item.id, level = item.level or 1, variant = item.variant or "Normal", rank = item.rank or "E",
					zk = item.zk or 0, weapon = item.weapon, p = TowerConfig.ItemPower(item) })
			end
		end
		table.sort(list, function(a, b) return a.p > b.p end)
		for i = #list, n + 1, -1 do list[i] = nil end
		return list
	elseif method == "GetIncome" then
		return incomePerSecond(player, data)
	elseif method == "GrantRewards" then
		-- DailyRewardsServer: FarmLifeConfig mükafat siyahısı -> sətirlər ("💰 1.2K Ki", ...)
		local rewards = ...
		if type(rewards) ~= "table" then return {} end
		local ok, lines = pcall(FarmLife.Grant, player, data, rewards)
		if not ok then warn("[KFF] GrantRewards", lines) lines = {} end
		pushData(player)
		return lines
	elseif method == "Notify" then
		local text, kind = ...
		notify(player, text, kind)
		return true
	elseif method == "Refresh" then
		pushData(player)
		return true
	elseif method == "GetData" then
		return { Coins = data.Coins, TotalEarned = data.TotalEarned, ConveyorLevel = data.ConveyorLevel or 1, Upgrades = data.Upgrades or {} }
	elseif method == "BuyUpgrade" then
		local result = Actions.BuyUpgrade(player, data, ...)
		pushData(player)
		return result
	elseif method == "SpendKi" then
		local amount = math.max(0, math.floor(tonumber((...)) or 0))
		if data.Coins < amount then return false end
		data.Coins -= amount
		pushData(player)
		return true
	elseif method == "SetConveyorLevel" then
		data.ConveyorLevel = math.max(1, math.floor(tonumber((...)) or 1))
		return true
	elseif method == "BuySlot" then
		local result = Actions.BuySlot(player, data)
		pushData(player)
		return result
	elseif method == "OpenCapsule" then
		-- konveyerdən alış: kapsul inventara düşür (açılmır)
		local capsuleId, fromConveyor = ...
		local ok, result = pcall(openCapsule, player, data, capsuleId, fromConveyor == true)
		if not ok then warn("[KFF] conveyor buy failed", result); return { ok = false, msg = "Something went wrong" } end
		pushData(player)
		return result
	-- Admin metodları: yalnız AdminService çağırır (o da əvvəlcə isAdmin yoxlayır)
	elseif method == "AdminHatchAll" then
		local n = 0
		local now = os.time()
		for _, egg in pairs(data.Eggs) do
			egg.readyAt = now
			n += 1
		end
		tickEggs(player, data)
		pushData(player)
		return n
	elseif method == "AdminGiveFighter" then
		local fighterId, variant, rank = ...
		local f = Config.FighterById[tostring(fighterId)]
		if not f then return { ok = false, msg = "Unknown fighter" } end
		variant = Config.VariantById[tostring(variant)] and tostring(variant) or "Normal"
		rank = RankConfig.ById[tostring(rank)] and tostring(rank) or "E"
		if countKeys(data.Inventory) >= Config.GetMaxInventory(passesOf[player]) then
			return { ok = false, msg = "Inventory full" }
		end
		local uid = tostring(data.NextUid)
		data.NextUid += 1
		data.Inventory[uid] = { id = f.id, level = 1, variant = variant, rank = rank }
		markDiscovered(data, f.id, variant)
		pushData(player)
		return { ok = true, msg = Config.DisplayName(f.id, variant) .. " [" .. rank .. "]" }
	elseif method == "AdminGiveCapsule" then
		local capId = tostring((...))
		local cube = Config.CapsuleById[capId]
		if not cube then return { ok = false, msg = "Unknown capsule" } end
		local uid = tostring(data.NextUid)
		data.NextUid += 1
		data.Capsules[uid] = capId
		pushData(player)
		return { ok = true, msg = cube.name }
	elseif method == "AdminGiveAura" then
		local id = tostring((...))
		local aura = AuraConfig.ById[id]
		if not aura then return { ok = false, msg = "Unknown aura" } end
		local a = data.Auras
		a.Owned[id] = (tonumber(a.Owned[id]) or 0) + 1
		local cur = AuraConfig.Get(a.Equipped)
		if not cur or aura.order > cur.order then a.Equipped = id end
		setAuraAttr(player, data)
		pushData(player)
		return { ok = true, msg = aura.name .. " (" .. aura.rarity .. ")" }
	elseif method == "AdminUnlockFloor2" then
		-- test: 1-ci mərtəbənin 8 slotu + 2-ci mərtəbə açılır (pulsuz)
		data.UnlockedSlots = math.max(unlockedOf(data), Config.FloorSlots)
		data.Floor2 = true
		refreshAllSlots(player)
		pushData(player)
		return { ok = true, msg = "2nd floor unlocked" }
	elseif method == "AdminSetTowerFloor" then
		local n = math.clamp(math.floor(tonumber((...)) or 0), 0, TowerConfig.MaxFloor)
		data.Tower.Highest = n
		data.Tower.Best = math.max(data.Tower.Best or 0, n)
		pushData(player)
		return n
	end
	return nil
end
api.Parent = game:GetService("ServerStorage")

-- Pad unlock prompts --------------------------------------------------------
local function hookPadPrompts(plot: Model)
	for _, pad in ipairs(plot.Pads:GetChildren()) do
		if pad:IsA("BasePart") then
			local cover = padLockParts(pad)
			cover.UnlockPrompt.Triggered:Connect(function(player: Player)
				if plotOf[player] ~= plot then
					notify(player, "This isn't your base!", "error")
					return
				end
				local data = sessions[player]
				if not data then return end
				local slotNum = tonumber(string.match(pad.Name, "%d+"))
				if slotNum ~= unlockedOf(data) + 1 then return end
				local result = Actions.BuySlot(player, data)
				if result.ok then
					notify(player, "Slot " .. result.slot .. " unlocked!", "success")
				else
					notify(player, result.msg, "error")
				end
				pushData(player)
			end)
		end
	end
end
-- Slot üstü: "Pick Up" (F) - fighter ələ keçir; istənilən pad-a HeldPlace.client.lua ilə qoyulur.
-- Prompt yalnız plot sahibində görünür (HeldPlace client başqalarında söndürür, "KFF_PickUp" tag-ı).
local function hookSlotActions(plot: Model)
	for _, pad in ipairs(plot.Pads:GetChildren()) do
		local slotNum = tonumber(string.match(pad.Name, "%d+"))
		if pad:IsA("BasePart") and slotNum then
			local slot = tostring(slotNum)

			local rp = Instance.new("ProximityPrompt")
			rp.Name = "RemovePrompt"
			rp.ActionText = "Pick Up"
			rp.ObjectText = "Slot " .. slot
			rp.KeyboardKeyCode = Enum.KeyCode.F
			rp.GamepadKeyCode = Enum.KeyCode.ButtonY
			rp.HoldDuration = 0.25
			rp.MaxActivationDistance = 10
			rp.RequiresLineOfSight = false
			rp.Enabled = false
			rp.Parent = pad
			CollectionService:AddTag(rp, "KFF_PickUp")
			rp.Triggered:Connect(function(player: Player)
				if plotOf[player] ~= plot then return end
				local data = sessions[player]
				if not data then return end
				local result = Actions.PickUp(player, data, slot)
				if not result.ok then notify(player, result.msg, "error") end
				pushData(player)
			end)
		end
	end
end
for _, plot in ipairs(workspace.Plots:GetChildren()) do hookSlotActions(plot) end
for _, plot in ipairs(workspace.Plots:GetChildren()) do hookPadPrompts(plot) end

-- 2-ci mərtəbə lifti: Lift1 = aç / yuxarı, Lift2 = aşağı (başqa oyunçular yalnız açılmış mərtəbəyə qalxa bilər)
local function hookLift(plot: Model)
	local floor = plot:FindFirstChild("Floor2")
	local lift1 = floor and floor:FindFirstChild("Lift1") :: BasePart?
	local upper = floor and floor:FindFirstChild("Upper")
	local lift2 = upper and upper:FindFirstChild("Lift2") :: BasePart?
	if not lift1 or not lift2 then return end
	local function move(player: Player, to: BasePart)
		local char = player.Character
		if char then char:PivotTo(CFrame.new(to.Position + Vector3.new(0, 4, 0))) end
	end
	local function ownerData(): any
		for p, pl in pairs(plotOf) do
			if pl == plot then return sessions[p] end
		end
		return nil
	end
	lift1.LiftPrompt.Triggered:Connect(function(player: Player)
		local owner = ownerData()
		if owner and owner.Floor2 then
			move(player, lift2)
			return
		end
		if plotOf[player] ~= plot then
			notify(player, "This floor is locked!", "error")
		else
			notify(player, "Unlock all " .. Config.FloorSlots .. " slots to open the 2nd floor!", "error")
		end
	end)
	lift2.LiftPrompt.Triggered:Connect(function(player: Player)
		move(player, lift1)
	end)
	setFloor2(plot, false)
	updateLift(plot, nil)
end
for _, plot in ipairs(workspace.Plots:GetChildren()) do hookLift(plot) end

