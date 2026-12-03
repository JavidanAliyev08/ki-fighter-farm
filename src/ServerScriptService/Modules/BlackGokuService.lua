-- ModuleScript: ServerScriptService/Modules/BlackGokuService (BlackGoku.server.lua Init edir)
-- "SOS from the future" arenası: giriş (Events GO), evə qayıdış, 7 Dragon Ball ritualı.
--   Remotes.BlackGokuEnter  (client -> server): Events panelindəki GO -> arenanın girişinə teleport
--   Remotes.BlackGokuPlace  (client -> server): qurbangahda "Place Dragon Balls" + təsdiq -> 7 top xərclənir
--   Remotes.BlackGokuSummon (server -> bütün client-lər): ritual tamamlandı { placer, origin, t0 } -> "Zamasu's Wish" cutscene-i (ZamasuWishCutscene.client.lua)
--   Remotes.BlackGokuFight  (server -> bütün client-lər): C.CutsceneTime sonra oyunçular kosmosdakı kraterə aparıldı { origin, boss }
-- Arena atributları: AltarState = "Idle" | "Placing" | "Summoned" | "Fight", PlacedBy (ad), SummonedAt (server vaxtı).
-- Bir oyunçunun qoyması hamı üçün kifayətdir; vəziyyət qlobaldır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Notify = require(script.Parent:WaitForChild("Notify"))
local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BlackGokuConfig"))
local Fight = require(script.Parent:WaitForChild("BlackGokuFight"))

local BlackGokuService = {}

local ORANGE = Color3.fromRGB(255, 150, 30)
local STAR_RED = Color3.fromRGB(220, 30, 30)

local lastEnter: { [Player]: number } = {}
local summonEvent: RemoteEvent
local summonToken = {}
local frozen: { [Player]: boolean } = {} -- cutscene zamanı yeriş 0 (SpeedService CutsceneWalk oxuyur)

local function unfreezeAll()
	for p in pairs(frozen) do
		if p.Parent then p:SetAttribute("CutsceneWalk", nil) end
	end
	table.clear(frozen)
end

local function arena(): Model?
	return workspace:FindFirstChild(C.ArenaName) :: Model?
end

-- arenanın birbaşa uşağı olan marker PART-ı (eyni adlı Folder ola bilər: "Altar" həm bəzək qovluğu, həm marker-dir)
local function marker(name: string): BasePart?
	local a = arena()
	if not a then return nil end
	for _, c in ipairs(a:GetChildren()) do
		if c.Name == name and c:IsA("BasePart") then
			return c
		end
	end
	return nil
end

local function fightZone(): Instance?
	local a = arena()
	return a and a:FindFirstChild("FightZone")
end

local function fightMarker(name: string): BasePart?
	local fz = fightZone()
	local p = fz and fz:FindFirstChild(name)
	return (p and p:IsA("BasePart")) and p or nil
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp or hum.Health <= 0 then return nil end
	return hrp
end

local function teleport(player: Player, cf: CFrame)
	local hrp = rootOf(player)
	if not hrp or not player.Character then return end
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	hrp.AssemblyLinearVelocity = Vector3.zero
	player.Character:PivotTo(cf + Vector3.new(0, 3, 0))
end

-- i-ci oyunçu üçün kraterdə giriş nöqtəsi (8 nöqtə dövrə vurur)
local function fightSpawn(i: number): CFrame?
	local fz = fightZone()
	local spawns = fz and fz:FindFirstChild("FightSpawns")
	if not spawns then return nil end
	local list = spawns:GetChildren()
	if #list == 0 then return nil end
	local p = spawns:FindFirstChild("Spawn" .. ((i - 1) % #list + 1)) :: BasePart?
	return (p or list[1] :: BasePart).CFrame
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

local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local res = table.pack(pcall((fn :: BindableFunction).Invoke, fn, method, player, ...))
	if not res[1] then return nil end
	return table.unpack(res, 2, res.n)
end

local function state(): string
	local a = arena()
	return a and a:GetAttribute("AltarState") or "Idle"
end

-- 1 saatlıq cooldown (çağırış anından): arena atributu CooldownUntil (server vaxtı); qurbangahın üstündə client yazısı
local function cooldownLeft(): number
	local a = arena()
	return math.max(0, (a and a:GetAttribute("CooldownUntil") or 0) - workspace:GetServerTimeNow())
end

local function setState(s: string)
	local a = arena()
	if not a then return end
	a:SetAttribute("AltarState", s)
	local altar = marker("Altar")
	local prompt = altar and altar:FindFirstChild("PlaceDragonBalls") :: ProximityPrompt?
	if prompt then
		-- döyüş gedəndə qurbangah krater-ə qayıtma qapısıdır (ölən oyunçular yenidən qoşulur, top xərclənmir)
		prompt.Enabled = (s == "Idle" and cooldownLeft() <= 0) or s == "Fight"
		prompt.ActionText = s == "Fight" and "Join the Fight" or "Place Dragon Balls"
	end
end

---------------------------------------------------------------- toplar
local function makeBall(cf: CFrame, stars: number): BasePart
	local ball = Instance.new("Part")
	ball.Name = "DragonBall" .. stars
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(2.2, 2.2, 2.2)
	ball.CFrame = cf
	ball.Color = ORANGE
	ball.Material = Enum.Material.Glass
	ball.Transparency = 1
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	local l = Instance.new("PointLight")
	l.Color = ORANGE
	l.Range = 12
	l.Brightness = 2
	l.Parent = ball
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(110, 34)
	bb.StudsOffset = Vector3.new(0, 1.9, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 90
	bb.Parent = ball
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = string.rep("★", stars)
	t.TextColor3 = STAR_RED
	t.TextStrokeTransparency = 0.2
	t.TextStrokeColor3 = Color3.new(1, 1, 1)
	t.Parent = bb
	local sp = Instance.new("ParticleEmitter")
	sp.Color = ColorSequence.new(ORANGE)
	sp.LightEmission = 1
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sp.Lifetime = NumberRange.new(0.6, 1.2)
	sp.Rate = 8
	sp.Speed = NumberRange.new(1, 3)
	sp.SpreadAngle = Vector2.new(180, 180)
	sp.Parent = ball
	return ball
end

local function clearBalls()
	local a = arena()
	local f = a and a:FindFirstChild("PlacedBalls")
	if f then f:Destroy() end
	local beam = marker("RitualBeam")
	if beam then beam.Transparency = 1 end
end

-- qurbangahı ilkin vəziyyətə qaytarır (admin və ya avtomatik). Kraterdə qalan oyunçular arenanın girişinə qayıdır.
function BlackGokuService.Reset()
	summonToken = {}
	unfreezeAll()
	Fight.Stop()
	local fo, entry = fightMarker("FightOrigin"), marker("Entry")
	if fo and entry then
		for _, p in ipairs(Players:GetPlayers()) do
			local hrp = rootOf(p)
			if hrp and (hrp.Position - fo.Position).Magnitude < C.FightRadius then
				teleport(p, entry.CFrame)
			end
		end
	end
	clearBalls()
	local a = arena()
	if a then
		a:SetAttribute("PlacedBy", nil)
		a:SetAttribute("SummonedAt", nil)
	end
	setState("Idle")
end

-- 7 topu postamentlərə bir-bir qoyur, sonra çağırış siqnalı
local function runRitual(placer: Player)
	local a = arena()
	if not a then return end
	setState("Placing")
	a:SetAttribute("PlacedBy", placer.DisplayName)
	clearBalls()
	local holder = Instance.new("Folder")
	holder.Name = "PlacedBalls"
	holder.Parent = a
	local slots = a:FindFirstChild("BallSlots")
	local token = {}
	summonToken = token
	for i = 1, C.BallsRequired do
		local slot = slots and slots:FindFirstChild("Slot" .. i) :: BasePart?
		if slot then
			local target = slot.CFrame
			local ball = makeBall(target + Vector3.new(0, 5, 0), i)
			ball.Parent = holder
			TweenService:Create(ball, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ CFrame = target, Transparency = 0.1 }):Play()
		end
		task.wait(C.BallInterval)
		if summonToken ~= token then return end -- admin reset
	end
	task.wait(0.6)
	if summonToken ~= token then return end
	local beam = marker("RitualBeam")
	if beam then
		TweenService:Create(beam, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0.35 }):Play()
	end
	setState("Summoned")
	a:SetAttribute("SummonedAt", workspace:GetServerTimeNow())
	a:SetAttribute("CooldownUntil", workspace:GetServerTimeNow() + C.Cooldown)
	local origin = marker("Origin")
	-- "Zamasu's Wish" cutscene-i (ZamasuWishCutscene.client.lua): arenadakı oyunçular cutscene boyu yerində qalır
	if origin then
		for _, p in ipairs(Players:GetPlayers()) do
			local hrp = rootOf(p)
			if hrp and (hrp.Position - origin.Position).Magnitude < C.ArenaRadius then
				frozen[p] = true
				p:SetAttribute("CutsceneWalk", 0)
			end
		end
	end
	summonEvent:FireAllClients({ placer = placer.DisplayName, origin = origin and origin.CFrame, t0 = workspace:GetServerTimeNow() })
	for _, p in ipairs(Players:GetPlayers()) do
		Notify.Send(p, placer.DisplayName .. " placed the 7 Dragon Balls... The Calamity is coming!", "success")
	end
	-- ehtiyat: döyüş başlamayıbsa müəyyən vaxtdan sonra qurbangah açılır (döyüş gedəndə toxunmur)
	if C.SummonReset > 0 then
		task.delay(C.SummonReset, function()
			if summonToken == token and not Fight.IsActive() then BlackGokuService.Reset() end
		end)
	end
	-- CUTSCENE (C.CutsceneTime), sonra hamı döyüş kraterinə. Hamı SKIP etsə dərhal başlayır.
	local t0 = os.clock()
	while os.clock() - t0 < C.CutsceneTime do
		task.wait(0.2)
		if summonToken ~= token then return end
		if next(frozen) == nil and os.clock() - t0 > 2 then break end -- cutscene-ə baxan qalmayıb
	end
	if summonToken ~= token then return end
	BlackGokuService.StartFight()
end

-- Goku Black döyüşünü (BlackGokuFight) krater-də başladır (artıq gedirsə heç nə etmir)
local function startBoss(): boolean
	if Fight.IsActive() then return true end
	local a, fo = arena(), fightMarker("FightOrigin")
	if not a or not fo then return false end
	local boss = fightMarker("FightBossSpawn")
	local model = Fight.Start(a, fo.Position, boss and boss.CFrame or fo.CFrame)
	-- bütün serverə epik anons (BlackGokuAnnounce.client.lua): kim çağırdı + boss nə qədər qalacaq
	local anchor = model and model:FindFirstChild("Anchor")
	getRemote("BlackGokuAnnounce"):FireAllClients({
		by = a:GetAttribute("PlacedBy") or "A mortal",
		endsAt = anchor and anchor:GetAttribute("EndsAt") or (workspace:GetServerTimeNow() + 900),
	})
	for _, p in ipairs(Players:GetPlayers()) do
		Notify.Send(p, "GOKU BLACK has descended! Press GO in Events to fight him.", "error")
	end
	return true
end

-- Admin: cooldown-u sıfırla
function BlackGokuService.SkipCooldown(): (boolean, string)
	local a = arena()
	if not a then return false, "The arena is not built yet" end
	a:SetAttribute("CooldownUntil", 0)
	setState(state())
	return true, "Ritual cooldown skipped"
end

-- ritualdan sonra: arenadakı bütün oyunçular kosmosdakı dağılmış kraterə aparılır, AltarState = "Fight", Goku Black çıxır
--   Remotes.BlackGokuFight (server -> bütün client-lər): { origin, boss }
function BlackGokuService.StartFight()
	local origin = marker("Origin")
	local fo = fightMarker("FightOrigin")
	unfreezeAll()
	if not origin or not fo then return end
	setState("Fight")
	startBoss()
	local i = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = rootOf(p)
		if hrp and (hrp.Position - origin.Position).Magnitude < C.ArenaRadius then
			i += 1
			local cf = fightSpawn(i)
			if cf then teleport(p, cf) end
			Fight.Join(p)
			Notify.Send(p, "You have been pulled into the shattered world... GOKU BLACK awaits!", "success")
		elseif hrp and (hrp.Position - fo.Position).Magnitude < C.FightRadius then
			-- cutscene-i SKIP edib artıq krater-də gözləyənlər
			Fight.Join(p)
		end
	end
	local boss = fightMarker("FightBossSpawn")
	getRemote("BlackGokuFight"):FireAllClients({ origin = fo.CFrame, boss = boss and boss.CFrame })
end

-- döyüş gedəndə qurbangahdan yenidən qoşulma (ölən oyunçular)
local function joinFight(player: Player): (boolean, string)
	if not Fight.IsActive() then return false, "Goku Black is not here" end
	local cf = fightSpawn(math.random(1, 8))
	if not cf then return false, "The fight crater is not built yet" end
	teleport(player, cf)
	Fight.Join(player)
	return true, "You returned to the shattered world!"
end

-- Admin: Goku Black-i dərhal çıxarır (ritual/cutscene-siz) və admini krater-ə aparır
function BlackGokuService.AdminBoss(player: Player): (boolean, string)
	setState("Fight")
	if not startBoss() then return false, "The fight crater is not built yet" end
	return joinFight(player)
end
BlackGokuService.Fight = Fight

-- Admin: "Zamasu's Wish" cutscene-ini yalnız bu oyunçuya göstərir (qurbangah / teleport dəyişmir)
function BlackGokuService.PlayCutscene(player: Player): (boolean, string)
	local origin = marker("Origin")
	if not origin then return false, "The arena is not built yet" end
	summonEvent:FireClient(player, { placer = player.DisplayName, origin = origin.CFrame, t0 = workspace:GetServerTimeNow(), test = true })
	return true, "Playing Zamasu's Wish cutscene"
end

-- Admin: birbaşa döyüş kraterinə
function BlackGokuService.EnterFight(player: Player): (boolean, string)
	local cf = fightSpawn(1)
	if not cf then return false, "The fight crater is not built yet" end
	teleport(player, cf)
	if Fight.IsActive() then Fight.Join(player) end
	return true, "Teleported to the fight crater"
end

-- qurbangah: yoxlamalar + topları xərcləmək. free = admin testi (top xərclənmir)
function BlackGokuService.Place(player: Player, free: boolean?): (boolean, string)
	local a = arena()
	local altar = marker("Altar")
	if not a or not altar then return false, "The arena is not built yet" end
	if state() == "Fight" then return joinFight(player) end
	if state() ~= "Idle" then return false, "The ritual has already begun!" end
	local cd = cooldownLeft()
	if cd > 0 and not free then
		return false, ("The Dragon Balls are recharging... next ritual in %d:%02d"):format(math.floor(cd / 60), math.floor(cd % 60))
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not free and (not hrp or (hrp.Position - altar.Position).Magnitude > C.AltarRange) then
		return false, "Get closer to the altar"
	end
	if not free then
		local ok, have = api("TakeDragonBalls", player, C.BallsRequired)
		if ok == nil then return false, "Data is not loaded yet" end
		if not ok then
			return false, ("You need %d Dragon Balls (you have %d)"):format(C.BallsRequired, tonumber(have) or 0)
		end
	end
	setState("Placing") -- dərhal kilidlə (eyni anda iki oyunçu)
	task.spawn(runRitual, player)
	return true, "Placing the Dragon Balls..."
end

-- Events GO: arenanın girişinə teleport
function BlackGokuService.Enter(player: Player): (boolean, string)
	local entry = marker("Entry")
	if not entry then return false, "The arena is not built yet" end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or not hrp or hum.Health <= 0 then return false, "No character" end
	local now = os.clock()
	if now - (lastEnter[player] or 0) < C.EnterCooldown then return false, "Wait a moment..." end
	lastEnter[player] = now
	-- Goku Black çağırılıbsa GO birbaşa döyüş kraterinə aparır
	if Fight.IsActive() then
		return joinFight(player)
	end
	pcall(function()
		player:RequestStreamAroundAsync(entry.Position, 5)
	end)
	hrp.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(entry.CFrame + Vector3.new(0, 3, 0))
	return true, "A distress signal from the future..."
end

local function hookReturnPad()
	-- arenanın və döyüş kraterinin "Return Home" prompt-ları
	for _, pad in ipairs({ marker("ReturnPad"), fightMarker("ReturnPad") }) do
		local prompt = pad and pad:FindFirstChild("ReturnHome") :: ProximityPrompt?
		if prompt and not prompt:GetAttribute("Hooked") then
			prompt:SetAttribute("Hooked", true)
			prompt.Triggered:Connect(function(player: Player)
				local Travel = require(script.Parent:WaitForChild("Travel"))
				Travel.Go(player, "Home")
			end)
		end
	end
end

function BlackGokuService.Init()
	summonEvent = getRemote("BlackGokuSummon")
	getRemote("BlackGokuFight")
	-- döyüş bitəndə (qələbə / qaçış) qurbangah sıfırlanır, krater-dəkilər arenaya qayıdır
	Fight.Init(getRemote("BlackGokuFX"), function()
		BlackGokuService.Reset()
	end, getRemote("BlackGokuClash"))
	local enterEvent = getRemote("BlackGokuEnter")
	local placeEvent = getRemote("BlackGokuPlace")

	enterEvent.OnServerEvent:Connect(function(player: Player)
		local ok, msg = BlackGokuService.Enter(player)
		Notify.Send(player, msg, ok and "success" or "error")
	end)
	placeEvent.OnServerEvent:Connect(function(player: Player)
		local ok, msg = BlackGokuService.Place(player, false)
		Notify.Send(player, msg, ok and "success" or "error")
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastEnter[player] = nil
		frozen[player] = nil
	end)

	-- arena (edit rejimində qurulur) server başlayanda mövcuddur; vəziyyəti təmiz başlat
	task.spawn(function()
		for _ = 1, 30 do
			if arena() then break end
			task.wait(1)
		end
		if not arena() then
			warn("[BlackGokuService] workspace." .. C.ArenaName .. " tapılmadı (_build/BlackGokuArena.build.lua)")
			return
		end
		BlackGokuService.Reset()
		hookReturnPad()
		-- cooldown bitəndə qurbangah prompt-u yenidən açılır
		while true do
			task.wait(1)
			if arena() and state() == "Idle" then setState("Idle") end
		end
	end)
	getRemote("BlackGokuAnnounce")
	-- cutscene SKIP: oyunçu dərhal döyüş kraterinə; hamı skip edibsə boss dərhal çıxır (runRitual)
	getRemote("BlackGokuRoseSkip").OnServerEvent:Connect(function(player: Player)
		Fight.SkipTransform(player)
	end)
	getRemote("BlackGokuSkip").OnServerEvent:Connect(function(player: Player)
		if state() ~= "Summoned" or not frozen[player] then return end
		-- skip (fərdi): yalnız skip edən döyüşə keçir, boss dərhal yaranır; qalanlar cutscene-i izləyir, sonra runRitual döyüşü başladır
		frozen[player] = nil
		player:SetAttribute("CutsceneWalk", nil)
		startBoss()
		setState("Fight")
		local cf = fightSpawn(math.random(1, 8))
		if cf then teleport(player, cf) end
		Fight.Join(player)
	end)
end

return BlackGokuService
