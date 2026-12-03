-- ModuleScript: ServerScriptService/Modules/LegendaryBossService (Main.server.lua Init edir)
-- "The Legendary Super Saiyan" event-i: server YALNIZ tetikleyir — kamera, UI, cutscene client-dədir (LegendaryCutscene.client.lua).
--   Remotes.LegendaryEnter (client -> server): Events panelindəki GO düyməsi
--   Remotes.LegendaryIntro (server -> client): origin, entry CFrame -> cutscene başlayır
--   Remotes.LegendaryIntroDone (client -> server): cutscene bitdi / SKIP -> boss fight vəziyyəti
-- Oyunçu atributları: LegendaryState = "Intro" | "Fight" | nil, CutsceneWalk = cutscene yeriş sürəti (SpeedService oxuyur).
-- Döyüşün özü (HP, Rage, skill-lər, əsgər zərəri, mükafat): LegendaryFight modulu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notify = require(script.Parent:WaitForChild("Notify"))
local Fight = require(script.Parent:WaitForChild("LegendaryFight"))
local BossConfig = require(ReplicatedStorage.Shared.LegendaryBossConfig)

local LegendaryBossService = {}

local ENTER_COOLDOWN = 4
local INTRO_TIMEOUT = 75 -- client cavab verməsə server özü fight-a keçir
local LEAVE_DISTANCE = 260 -- arenadan bu qədər uzaqlaşan oyunçunun vəziyyəti sıfırlanır
local CUTSCENE_WALK = 6

local lastEnter: { [Player]: number } = {}
local introToken: { [Player]: {} } = {}
local seenIntro: { [Player]: Model } = {} -- bu boss spawn-ında cutscene-i görüb (ölüb qayıdanda göstərilmir)
local introEvent: RemoteEvent

local function arena(): Instance?
	return workspace:FindFirstChild("LegendaryArena")
end

local function marker(name: string): CFrame?
	local a = arena()
	local p = a and a:FindFirstChild(name)
	return p and p:IsA("BasePart") and p.CFrame or nil
end

local function getRemote(name: string): RemoteEvent
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
	end
	return r :: RemoteEvent
end

-- Döyüşü başladır (artıq gedirsə mövcudu qaytarır). Boss modelini client-lər çəkir (LegendaryFight.client.lua).
function LegendaryBossService.SpawnFightBoss(): Model?
	local a = arena()
	local origin = marker("Origin")
	if not a or not origin then return nil end
	return Fight.Start(a, origin)
end

function LegendaryBossService.DespawnBoss()
	Fight.Stop()
end

LegendaryBossService.Fight = Fight

-- Cutscene-i başladır: oyunçunu arenanın girişinə aparır və client-ə siqnal göndərir
function LegendaryBossService.StartIntro(player: Player): (boolean, string)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not hrp or hum.Health <= 0 then
		return false, "No character"
	end
	local origin, entry = marker("Origin"), marker("Entry")
	if not origin or not entry then
		return false, "Legendary arena is not built yet"
	end
	if player:GetAttribute("LegendaryState") == "Intro" then
		return false, "Intro is already playing"
	end
	if not Fight.IsActive() then
		return false, "The boss is not awake yet - wait for the next spawn"
	end
	local now = os.clock()
	if now - (lastEnter[player] or 0) < ENTER_COOLDOWN then
		return false, "Wait a moment..."
	end
	lastEnter[player] = now

	pcall(function()
		player:RequestStreamAroundAsync(entry.Position, 5)
	end)
	hrp.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(entry + Vector3.new(0, 3, 0))

	-- eyni boss spawn-ına təkrar giriş (məs. ölüb qayıdıb): cutscene-siz birbaşa fight
	local bossModel = Fight.Model()
	if bossModel and seenIntro[player] == bossModel then
		player:SetAttribute("LegendaryState", "Intro")
		LegendaryBossService.BeginFight(player)
		return true, "Back to the fight"
	end
	seenIntro[player] = bossModel

	player:SetAttribute("CutsceneWalk", CUTSCENE_WALK)
	player:SetAttribute("LegendaryState", "Intro")
	introEvent:FireClient(player, origin, entry)

	local token = {}
	introToken[player] = token
	task.delay(INTRO_TIMEOUT, function()
		if introToken[player] == token and player:GetAttribute("LegendaryState") == "Intro" then
			LegendaryBossService.BeginFight(player)
		end
	end)
	return true, "Legendary intro started"
end

-- Cutscene bitdi (və ya SKIP): boss fight vəziyyəti
function LegendaryBossService.BeginFight(player: Player)
	if player:GetAttribute("LegendaryState") ~= "Intro" then return end
	introToken[player] = nil
	player:SetAttribute("CutsceneWalk", nil)
	player:SetAttribute("LegendaryState", "Fight")
	LegendaryBossService.SpawnFightBoss()
	Fight.Join(player)
	Notify.Send(player, "The Legendary Super Saiyan has awakened! Your fighters attack - dodge his skills!", "success")
end

local function clearPlayer(player: Player)
	introToken[player] = nil
	player:SetAttribute("CutsceneWalk", nil)
	player:SetAttribute("LegendaryState", nil)
end

function LegendaryBossService.Init()
	introEvent = getRemote("LegendaryIntro")
	Fight.Init(getRemote("LegendaryFX"))
	local doneEvent = getRemote("LegendaryIntroDone")
	local enterEvent = getRemote("LegendaryEnter")

	enterEvent.OnServerEvent:Connect(function(player: Player)
		local ok, msg = LegendaryBossService.StartIntro(player)
		if not ok then
			Notify.Send(player, msg, "error")
		end
	end)
	doneEvent.OnServerEvent:Connect(function(player: Player)
		LegendaryBossService.BeginFight(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastEnter[player] = nil
		introToken[player] = nil
		seenIntro[player] = nil
	end)

	-- Boss hər 40 dəqiqədən bir arenada peyda olur (döyüş TimeLimit qədər açıqdır)
	task.spawn(function()
		while true do
			local nextAt = workspace:GetServerTimeNow() + BossConfig.Spawn.interval
				workspace:SetAttribute("NextBossAt", nextAt) -- client countdown üçün (server vaxtı)
				task.wait(math.max(0, nextAt - workspace:GetServerTimeNow()))
			if not Fight.IsActive() and LegendaryBossService.SpawnFightBoss() then
				for _, p in ipairs(Players:GetPlayers()) do
					Notify.Send(p, "The Legendary Super Saiyan has appeared at the arena!", "success")
				end
			end
		end
	end)

	-- döyüşdə olan oyunçu arenadan çıxa bilməz (ölüm və ya boss-un ölməsi çıxarır)
	task.spawn(function()
		while true do
			task.wait(2)
			local origin = marker("Origin")
			for _, player in ipairs(Players:GetPlayers()) do
				local state = player:GetAttribute("LegendaryState")
				if state then
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					local away = not origin or not root or (root.Position - origin.Position).Magnitude > LEAVE_DISTANCE
					if not root or not hum or hum.Health <= 0 then
						clearPlayer(player)
					elseif away then
						if state == "Fight" and origin and char then
							char:PivotTo(origin + Vector3.new(0, 3, 0)) -- lobby kilidi: geri qaytarılır
						else
							clearPlayer(player)
						end
					end
				end
			end
		end
	end)
end

return LegendaryBossService
