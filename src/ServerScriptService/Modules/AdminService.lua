-- Admin alətləri (+1M Ki düyməsi və Admin Panel). Yalnız Studio-da, oyunun sahibi və
-- aşağıdakı ADMINS / DEVS / TESTERS siyahılarındakı UserId-lər üçün işləyir.
-- Bütün yoxlama serverdədir; client yalnız istək göndərir.
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GameConfig"))
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Modules = script.Parent
local Notify = require(Modules.Notify)

local AdminService = {}

-- UserId-ni bura yaz: [123456789] = true,  (Roblox profil linkindəki rəqəm)
local ADMINS = {
}
local DEVS = {
}
local TESTERS = {
}
-- Qrup oyunudursa: həmin qrupda bu rank və yuxarısı da admin sayılır (0 = söndürülüb)
local GROUP_ID = 0
local GROUP_MIN_RANK = 254

local GIVE_AMOUNT = 1_000_000
local COOLDOWN = 0.5
local ACTION_COOLDOWN = 0.15
local MAX_KI = 1e12
local MAX_BALLS = 1000

local lastGive = {} -- [Player] = os.clock()
local lastAction = {} -- [Player] = os.clock()
local cache = {} -- [Player] = boolean (GetRankInGroup bahalıdır)

-- Ad ilə admin (UserId-si lazım deyil). Ad dəyişsə, UserId ilə ADMINS-ə yazmaq daha etibarlıdır.
-- Kiçik hərflə; yalnız Roblox istifadəçi adı (Name) yoxlanır. DisplayName yoxlanmır (unikal deyil, hər kəs qoya bilər)
local ADMIN_NAMES = {
	sudbutulkasi = true,
	minelord_777 = true,
}

local function isAdmin(player: Player): boolean
	if RunService:IsStudio() then return true end
	local id = player.UserId
	-- yalnız Name (unikal); DisplayName hər kəs tərəfindən dəyişdirilə bilər
	if ADMIN_NAMES[string.lower(player.Name)] then return true end
	if ADMINS[id] or DEVS[id] or TESTERS[id] then return true end
	if game.CreatorType == Enum.CreatorType.User and id == game.CreatorId then return true end
	if GROUP_ID ~= 0 then
		if cache[player] == nil then
			local ok, rank = pcall(player.GetRankInGroup, player, GROUP_ID)
			cache[player] = ok and rank >= GROUP_MIN_RANK
		end
		return cache[player] == true
	end
	return false
end

local function callApi(method: string, player: Player, ...)
	local api = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not api then return false, "KFF_ServerApi tapılmadı" end
	return pcall(api.Invoke, api, method, player, ...)
end

-- Panel əməliyyatları. Hər biri { ok, msg } qaytarır.
local Actions = {}

function Actions.AddKi(player: Player, amount)
	amount = math.clamp(math.floor(tonumber(amount) or 0), 1, MAX_KI)
	local ok, given = callApi("AddKi", player, amount)
	if not ok or not given then return { ok = false, msg = "AddKi failed" } end
	return { ok = true, msg = "+" .. GameConfig.FormatKi(given, player) .. " Ki" }
end

function Actions.HatchAll(player: Player)
	local ok, n = callApi("AdminHatchAll", player)
	if not ok or type(n) ~= "number" then return { ok = false, msg = "Hatch failed" } end
	return { ok = n > 0, msg = n > 0 and (n .. " capsule hatched") or "No capsules on pads" }
end

function Actions.GiveFighter(player: Player, fighterId, variant, rank)
	local ok, res = callApi("AdminGiveFighter", player, fighterId, variant, rank)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Give failed" } end
	return res
end

function Actions.GiveCapsule(player: Player, capId)
	local ok, res = callApi("AdminGiveCapsule", player, capId)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Give failed" } end
	return res
end

function Actions.DragonBalls(player: Player, amount)
	amount = math.clamp(math.floor(tonumber(amount) or 0), 1, MAX_BALLS)
	local ok, total = callApi("AddDragonBalls", player, amount)
	if not ok or not total then return { ok = false, msg = "Failed" } end
	return { ok = true, msg = "+" .. amount .. " Dragon Balls (" .. total .. ")" }
end

-- Infinity Tower: keçilmiş ən yüksək mərtəbəni təyin edir (bossları test etmək üçün)
function Actions.TowerFloor(player: Player, n)
	local ok, set = callApi("AdminSetTowerFloor", player, n)
	if not ok or type(set) ~= "number" then return { ok = false, msg = "Failed" } end
	return { ok = true, msg = "Tower cleared up to floor " .. set }
end

-- Aura Shop: seçilmiş auranı birbaşa verir (yüksək səviyyə test üçün)
function Actions.GiveAura(player: Player, auraId)
	local ok, res = callApi("AdminGiveAura", player, tostring(auraId))
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Give failed" } end
	return res
end

-- Weapons: seçilmiş silahı birbaşa verir (Secret daxil); fighterə Weapon UI-dan taxılır
function Actions.GiveWeapon(player: Player, weaponId)
	local ok, res = callApi("AdminGiveWeapon", player, tostring(weaponId))
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Give failed" } end
	if res.ok then res.msg = "+ " .. tostring(res.msg) end
	return res
end

-- Base: 2-ci mərtəbəni pulsuz açır (8 slot + Floor2)
function Actions.UnlockFloor2(player: Player)
	local ok, res = callApi("AdminUnlockFloor2", player)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- Offline earnings: n saat oflayn olmuş kimi pəncərəni açır
function Actions.Offline(player: Player, hours)
	local ok, res = callApi("AdminOffline", player, hours)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- Training Yard: məşqdəki fighterlərə n dəqiqəlik XP-ni dərhal verir
function Actions.TrainingTick(player: Player, minutes)
	local ok, res = callApi("AdminTrainingTick", player, minutes)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- Traits: shard verir / pity-ni doldurur / ən güclü fighterə seçilmiş trait-i taxır
function Actions.TraitShards(player: Player, amount)
	local ok, res = callApi("AdminGiveTraitShards", player, amount)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- Index rewards test: "all" = discover every fighter, "reset" = clear claimed rewards
function Actions.IndexTest(player: Player, mode)
	local ok, res = callApi("AdminIndex", player, tostring(mode))
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

function Actions.TraitPity(player: Player)
	local ok, res = callApi("AdminTraitPity", player)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

function Actions.SetTrait(player: Player, traitId)
	local ok, res = callApi("AdminSetTrait", player, tostring(traitId))
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- King Kai Evolution: hər item-dən n ədəd / ən güclü evolve oluna bilən fighteri Lv50 + Zenkai 3 et
function Actions.EvoItems(player: Player, n)
	local ok, res = callApi("AdminEvoItems", player, n)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

function Actions.EvoReady(player: Player)
	local ok, res = callApi("AdminEvoReady", player)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- Time Chamber: seçilmiş 2 fighterə n il / qapını 5 dəqiqəlik açır (EventsServer öz dövründə yenidən idarə edir)
function Actions.ChamberYears(player: Player, n)
	local ok, res = callApi("AdminChamberYears", player, n)
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- Lore əlavələri (Radar / Kaioken / Nimbus / Gravity Room): mode = "unlock" | "gravity" | "kaiokenReset"
function Actions.Extras(player: Player, mode)
	local ok, res = callApi("AdminExtras", player, tostring(mode))
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

-- Farm life (FarmLife.Admin): mode = potions | namek | playtime | mutate | clearMut | missions | missionsReset | reset
function Actions.Life(player: Player, mode)
	local ok, res = callApi("AdminLife", player, tostring(mode))
	if not ok or type(res) ~= "table" then return { ok = false, msg = "Failed" } end
	return res
end

function Actions.ChamberOpen(player: Player)
	local st = ReplicatedStorage:FindFirstChild("EventState")
	if not st then return { ok = false, msg = "EventState not found" } end
	st:SetAttribute("RiftPhase", "open")
	st:SetAttribute("RiftAt", os.time() + 300)
	return { ok = true, msg = "Time Chamber door open (5 min, test)" }
end

-- Blessing: boostu dərhal başladır (id) və ya "none" ilə söndürür (BlessingConfig bu atributları oxuyur)
function Actions.Blessing(player: Player, id)
	local BlessingConfig = require(ReplicatedStorage.Shared.BlessingConfig)
	id = tostring(id)
	if id ~= "none" and not BlessingConfig.ById[id] then return { ok = false, msg = "Unknown blessing" } end
	ReplicatedStorage:SetAttribute("BlessingForceId", id)
	ReplicatedStorage:SetAttribute("BlessingForceEnds", os.time() + BlessingConfig.Duration)
	if id == "none" then return { ok = true, msg = "Blessing stopped" } end
	return { ok = true, msg = "Blessing: " .. BlessingConfig.ById[id].name }
end

-- Legendary Super Saiyan: intro cutscene-i dərhal başladır / fight boss-u silir
function Actions.LegendaryIntro(player: Player)
	local svc = require(Modules:WaitForChild("LegendaryBossService"))
	local ok, msg = svc.StartIntro(player)
	return { ok = ok, msg = msg }
end
-- Boss-u intro cutscene-siz arenaya dərhal çıxarır (eyni spawn kimi: hamıya bildiriş)
function Actions.LegendarySpawn(player: Player)
	local svc = require(Modules:WaitForChild("LegendaryBossService"))
	if svc.Fight.IsActive() then
		return { ok = false, msg = "Boss is already in the arena" }
	end
	local model = svc.SpawnFightBoss()
	if not model then
		return { ok = false, msg = "Arena not built yet" }
	end
	for _, p in ipairs(Players:GetPlayers()) do
		Notify.Send(p, "The Legendary Super Saiyan has appeared at the arena!", "success")
	end
	return { ok = true, msg = "Legendary boss spawned" }
end

function Actions.LegendaryDespawn(player: Player)
	local svc = require(Modules:WaitForChild("LegendaryBossService"))
	svc.DespawnBoss()
	return { ok = true, msg = "Legendary boss removed" }
end
-- Broly Rage cutscene (BrolyRageCutsceneServer): başlat / sıfırla
local function brolyRageTrigger(): BindableEvent?
	local b = game:GetService("ServerStorage"):FindFirstChild("BrolyRageTrigger")
	return b and b:IsA("BindableEvent") and b or nil
end
function Actions.BrolyRageStart(player: Player)
	local b = brolyRageTrigger()
	if not b then return { ok = false, msg = "BrolyRageCutsceneServer not running" } end
	local bosses = workspace:FindFirstChild("Bosses")
	local broly = bosses and bosses:FindFirstChild("Broly")
	if broly and broly:GetAttribute("Phase") == 2 then
		b:Fire("Reset")
		task.wait(0.2)
	end
	b:Fire("Start", { player }) -- test: yalnız admin-in özünə
	return { ok = true, msg = "Broly rage cutscene started" }
end
function Actions.BrolyRageReset(player: Player)
	local b = brolyRageTrigger()
	if not b then return { ok = false, msg = "BrolyRageCutsceneServer not running" } end
	b:Fire("Reset")
	return { ok = true, msg = "Broly reset to Phase 1" }
end
-- döyüş testi: HP faizi / Rage / öldür / skill
function Actions.LegendaryHP(player: Player, fraction)
	local fight = require(Modules:WaitForChild("LegendaryFight"))
	local ok = fight.SetHP(tonumber(fraction) or 0.5)
	return { ok = ok, msg = ok and ("Boss HP -> " .. math.floor((tonumber(fraction) or 0.5) * 100) .. "%") or "No active fight" }
end
function Actions.LegendaryRage(player: Player)
	local fight = require(Modules:WaitForChild("LegendaryFight"))
	local ok = fight.ForceRage()
	return { ok = ok, msg = ok and "RAGE!" or "No active fight" }
end
function Actions.LegendaryKill(player: Player)
	local fight = require(Modules:WaitForChild("LegendaryFight"))
	local ok, msg = fight.Kill()
	return { ok = ok, msg = msg or (ok and "Boss defeated" or "No active fight") }
end
-- sandıq testi: hər rarity-dən 1 sandıq (hər biri +1000 Ki) oyunçunun yanına düşür
function Actions.LegendaryChestTest(player: Player)
	local Chests = require(Modules:WaitForChild("LegendaryChests"))
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return { ok = false, msg = "No character" } end
	local api = game:GetService("ServerStorage"):FindFirstChild("KFF_ServerApi")
	local list = {}
	for _, r in ipairs({ "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }) do
		table.insert(list, { rarity = r, label = "+" .. GameConfig.FormatKi(1000, player) .. " Ki (test)", grant = function()
			if api then api:Invoke("AddKi", player, 1000) end
		end })
	end
	Chests.Spawn(player, root.Position + Vector3.new(0, 25, 0), list)
	return { ok = true, msg = "6 test chests dropped" }
end
function Actions.LegendaryCast(player: Player, skill)
	local fight = require(Modules:WaitForChild("LegendaryFight"))
	local ok = fight.Cast(tostring(skill))
	return { ok = ok, msg = ok and ("Cast " .. tostring(skill)) or "No active fight" }
end
-- boss havaya qalxır / enir (hava döyüşü testi)
function Actions.LegendaryAir(player: Player)
	local ok, msg = require(Modules:WaitForChild("LegendaryFight")).ToggleAir()
	return { ok = ok, msg = msg }
end

-- "SOS from the future" (Black Goku) arenası: giriş, pulsuz ritual testi, qurbangahı sıfırlamaq
function Actions.BlackGokuEnter(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	local ok, msg = svc.Enter(player)
	return { ok = ok, msg = msg }
end
function Actions.BlackGokuPlace(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	local ok, msg = svc.Place(player, true)
	return { ok = ok, msg = ok and "Ritual started (no balls used)" or msg }
end
function Actions.BlackGokuFight(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	local ok, msg = svc.EnterFight(player)
	return { ok = ok, msg = msg }
end
function Actions.BlackGokuCutscene(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	local ok, msg = svc.PlayCutscene(player)
	return { ok = ok, msg = msg }
end
-- Goku Black boss testi
function Actions.BlackGokuBoss(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	local ok, msg = svc.AdminBoss(player)
	return { ok = ok, msg = ok and "Goku Black spawned - fight!" or msg }
end
function Actions.BlackGokuHP(player: Player, fraction)
	local fight = require(Modules:WaitForChild("BlackGokuFight"))
	local ok = fight.SetHP(tonumber(fraction) or 0.5)
	return { ok = ok, msg = ok and ("Goku Black HP -> " .. math.floor((tonumber(fraction) or 0.5) * 100) .. "%") or "No active fight" }
end
function Actions.BlackGokuWrath(player: Player)
	local fight = require(Modules:WaitForChild("BlackGokuFight"))
	local ok = fight.ForceRage()
	return { ok = ok, msg = ok and "DIVINE WRATH!" or "No active fight" }
end
-- Phase 1-də: Rose cutscene-i + Phase 2; Phase 2-də: qələbə
function Actions.BlackGokuKill(player: Player)
	local fight = require(Modules:WaitForChild("BlackGokuFight"))
	local ok, msg = fight.Kill()
	return { ok = ok, msg = msg }
end
-- boss-u yox edir, qurbangah sıfırlanır (krater-dəkilər arenaya qayıdır)
function Actions.BlackGokuDespawn(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	if not svc.Fight.IsActive() then return { ok = false, msg = "No active fight" } end
	svc.Reset()
	return { ok = true, msg = "Goku Black despawned" }
end
function Actions.BlackGokuRose(player: Player)
	local fight = require(Modules:WaitForChild("BlackGokuFight"))
	local ok = fight.ForceRose()
	return { ok = ok, msg = ok and "Super Saiyan Rose transformation!" or "No active fight (or already Rose)" }
end
function Actions.BlackGokuGrab(player: Player)
	local fight = require(Modules:WaitForChild("BlackGokuFight"))
	local ok = fight.ForceClash(player)
	return { ok = ok, msg = ok and "Goku Black grabbed you - click to break free!" or "No active fight (or already grabbing)" }
end
function Actions.BlackGokuCast(player: Player, name)
	local fight = require(Modules:WaitForChild("BlackGokuFight"))
	local ok = fight.Cast(tostring(name))
	return { ok = ok, msg = ok and ("Cast " .. tostring(name)) or "No active fight / unknown skill" }
end
function Actions.BlackGokuAir(player: Player)
	local ok, msg = require(Modules:WaitForChild("BlackGokuFight")).ToggleAir()
	return { ok = ok, msg = msg }
end
-- Beerus testi (Beerus.server.lua): "arrive" | "feed" (dərhal razı) | "hakai" | "clear" (öz bonus/cəzanı sil)
function Actions.BeerusTest(player: Player, mode)
	local bf = game:GetService("ServerStorage"):FindFirstChild("BeerusAdmin")
	if not bf then return { ok = false, msg = "Beerus script is not running" } end
	local ok, msg = bf:Invoke(player, tostring(mode))
	return { ok = ok, msg = msg }
end
-- Sky event testi (SkyEvents.server.lua): "<eventId>" | "random" | "end"
function Actions.SkyTest(player: Player, mode)
	local bf = game:GetService("ServerStorage"):FindFirstChild("SkyAdmin")
	if not bf then return { ok = false, msg = "SkyEvents script is not running" } end
	local ok, msg = bf:Invoke(player, tostring(mode))
	return { ok = ok, msg = msg }
end
-- Frieza Force Invasion testi (Invasion.server.lua): "start" | "frieza" (dərhal Golden Frieza) | "end"
function Actions.InvasionTest(player: Player, mode)
	local bf = game:GetService("ServerStorage"):FindFirstChild("InvasionAdmin")
	if not bf then return { ok = false, msg = "Invasion script is not running" } end
	local ok, msg = bf:Invoke(player, tostring(mode))
	return { ok = ok, msg = msg }
end
-- Tournament of Power testi (ToPServer.server.lua): "start" = 3 saniyəyə başlat (sən qeydiyyatdasan), "end" = bitir
function Actions.ToPTest(player: Player, mode)
	local bf = game:GetService("ServerStorage"):FindFirstChild("ToPAdmin")
	if not bf then return { ok = false, msg = "ToPServer is not running" } end
	local ok, msg = bf:Invoke(player, tostring(mode))
	return { ok = ok, msg = msg }
end
-- Spirit Bomb testi (SpiritBomb.server.lua): mode = "start" (cooldown-suz başlat, boss döyüşündə ol) | "fill" (dərhal doldur və at)
function Actions.SpiritBombTest(player: Player, mode)
	local bf = game:GetService("ServerStorage"):FindFirstChild("SpiritBombAdmin")
	if not bf then return { ok = false, msg = "SpiritBomb script is not running" } end
	local ok, msg = bf:Invoke(player, tostring(mode))
	return { ok = ok, msg = msg }
end
function Actions.BlackGokuSkipCooldown(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	local ok, msg = svc.SkipCooldown()
	return { ok = ok, msg = msg }
end
function Actions.BlackGokuReset(player: Player)
	local svc = require(Modules:WaitForChild("BlackGokuService"))
	svc.Reset()
	return { ok = true, msg = "Altar reset" }
end

-- Meteor Golem (raid) skill-ləri: sınaq golemi + skill-i dərhal atmaq
function Actions.GolemTest(player: Player)
	local golem = require(Modules:WaitForChild("GolemSkills"))
	local ok = golem.SpawnTestGolem()
	return { ok = ok, msg = ok and "Test golem spawned at RaidCrater (120s)" or "A golem is already active" }
end
function Actions.GolemCast(player: Player, skill)
	local golem = require(Modules:WaitForChild("GolemSkills"))
	if not golem.HasGolem() then return { ok = false, msg = "No golem (spawn test golem first)" } end
	local ok = golem.Cast(tostring(skill))
	return { ok = ok, msg = ok and ("Golem cast " .. tostring(skill)) or "No player within golem range" }
end

-- God Mode: görünməz ForceField (TakeDamage-i bloklayır) + can həmişə tam (birbaşa Health dəyişməsi, düşmə və s.)
local godConns: { [Player]: { RBXScriptConnection } } = {}
local function applyGod(player: Player, char: Model?)
	if not char then return end
	local old = char:FindFirstChild("AdminGodField")
	if player:GetAttribute("GodMode") ~= true then
		if old then old:Destroy() end
		return
	end
	if not old then
		local ff = Instance.new("ForceField")
		ff.Name = "AdminGodField"
		ff.Visible = false
		ff.Parent = char
	end
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
	if hum and hum:IsA("Humanoid") then
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		hum.BreakJointsOnDeath = false
		hum.Health = hum.MaxHealth
		local c = hum.HealthChanged:Connect(function()
			if player:GetAttribute("GodMode") == true and hum.Health < hum.MaxHealth then
				hum.Health = hum.MaxHealth
			end
		end)
		godConns[player] = godConns[player] or {}
		table.insert(godConns[player], c)
	end
end
local function clearGod(player: Player)
	for _, c in ipairs(godConns[player] or {}) do c:Disconnect() end
	godConns[player] = nil
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
		hum.BreakJointsOnDeath = true
	end
end
function Actions.GodMode(player: Player, on)
	on = on == true
	clearGod(player)
	player:SetAttribute("GodMode", on or nil)
	applyGod(player, player.Character)
	return { ok = true, msg = on and "God Mode ON - nothing can hurt you" or "God Mode OFF" }
end
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		clearGod(player)
		task.defer(applyGod, player, char)
	end)
end)
for _, player in ipairs(Players:GetPlayers()) do
	player.CharacterAdded:Connect(function(char)
		clearGod(player)
		task.defer(applyGod, player, char)
	end)
end
Players.PlayerRemoving:Connect(function(player)
	for _, c in ipairs(godConns[player] or {}) do c:Disconnect() end
	godConns[player] = nil
end)

-- Oyunçunu yanına çək (hədəfin personajı adminin arxasına, 4 stud məsafədə)
function Actions.BringPlayer(player: Player, targetId)
	local target = Players:GetPlayerByUserId(tonumber(targetId) or 0)
	if not target or target == player then return { ok = false, msg = "Player not found" } end
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local theirChar = target.Character
	local theirRoot = theirChar and theirChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (myRoot and theirChar and theirRoot) then return { ok = false, msg = "Character not ready" } end
	theirChar:PivotTo(myRoot.CFrame * CFrame.new(0, 0, 4))
	theirRoot.AssemblyLinearVelocity = Vector3.zero
	return { ok = true, msg = "Brought " .. target.DisplayName }
end

-- SpeedService bu atributu oxuyur (nil = normal sürət)
function Actions.Speed(player: Player, mult)
	mult = tonumber(mult)
	if not mult or mult <= 1 then
		player:SetAttribute("AdminSpeed", nil)
		return { ok = true, msg = "Speed normal" }
	end
	mult = math.clamp(mult, 1, 10)
	player:SetAttribute("AdminSpeed", mult)
	return { ok = true, msg = "Speed x" .. mult }
end

Players.PlayerRemoving:Connect(function(player)
	lastGive[player] = nil
	lastAction[player] = nil
	cache[player] = nil
end)

local function getRemote(remotes: Folder, name: string, class: string)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = remotes
	end
	return r
end

function AdminService.Init()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end

	getRemote(remotes, "IsAdmin", "RemoteFunction").OnServerInvoke = function(player)
		return isAdmin(player)
	end

	getRemote(remotes, "GiveTestCash", "RemoteEvent").OnServerEvent:Connect(function(player)
		if not isAdmin(player) then
			return
		end
		local now = os.clock()
		if now - (lastGive[player] or 0) < COOLDOWN then
			return
		end
		lastGive[player] = now
		-- Oyunun əsl valyutası GameServer-dəki data.Coins-dir (leaderstats "Ki"); kapsullar ondan ödənir
		local api = ServerStorage:FindFirstChild("KFF_ServerApi")
		if not api then
			warn("[Admin] ServerStorage.KFF_ServerApi tapılmadı")
			return
		end
		local ok, given = pcall(api.Invoke, api, "AddKi", player, GIVE_AMOUNT)
		if ok and given then
			Notify.Send(player, "+" .. GameConfig.FormatKi(GIVE_AMOUNT, player) .. " Ki (test)", "success")
		else
			warn("[Admin] AddKi alınmadı: " .. tostring(given))
		end
	end)

	getRemote(remotes, "AdminAction", "RemoteFunction").OnServerInvoke = function(player, action, ...)
		if not isAdmin(player) then
			return { ok = false, msg = "Not allowed" }
		end
		local now = os.clock()
		if now - (lastAction[player] or 0) < ACTION_COOLDOWN then
			return { ok = false, msg = "Too fast" }
		end
		lastAction[player] = now
		local fn = type(action) == "string" and Actions[action]
		if not fn then
			return { ok = false, msg = "Unknown action" }
		end
		local ok, res = pcall(fn, player, ...)
		if not ok then
			warn("[Admin] " .. tostring(action) .. " failed: " .. tostring(res))
			return { ok = false, msg = "Error" }
		end
		Notify.Send(player, "[Admin] " .. tostring(res.msg), res.ok and "success" or "error")
		return res
	end
end

return AdminService
