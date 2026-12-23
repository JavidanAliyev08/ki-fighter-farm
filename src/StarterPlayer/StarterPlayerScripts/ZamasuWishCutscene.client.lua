-- LocalScript: StarterPlayer/StarterPlayerScripts/ZamasuWishCutscene (yalnız client)
-- "Zamasu's Wish": 7 Dragon Ball qoyulandan sonra (Remotes.BlackGokuSummon) arenadakı oyunçulara ~50 saniyəlik cutscene.
--   Ekran qaralır -> biz (oyunçuların lokal klonları) kadra addımlayıb girik, qarşıda Zamasu ilə Super Shenron üz-üzə ->
--   Shenron danışır, Zamasu arzusunu deyir ->
--   Shenron arzunu yerinə yetirir (qızılı şüa, hissəciklər, ağ partlayış) -> Zamasu Goku Black olur ->
--   əllərinə baxır "Fascinating..." -> şər gülüş (Shenron yox olur) -> oyunçuları görür "uninvited guests".
-- Server C.CutsceneTime sonra hamını döyüş kraterinə aparır (Remotes.BlackGokuFight) -> cutscene təmizlənir.
-- İşıqlandırmaya toxunmur: arenanın kosmos atmosferi (BlackGokuCosmos.client.lua) cutscene və krater boyu eyni qalır.
-- Modellər: Shared/CalamityModels (hamısı lokal). SKIP düyməsi yalnız görüntünü bitirir.
-- İstəyə bağlı səslər: ReplicatedStorage.Sounds içində "ZamasuWish_<Ad>" Sound-ları varsa çalınır
--   (Ambience, Shenron, Wish, Granted, Swap, Fascinating, Laugh, Guests).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("BlackGokuConfig"))
local Models = require(Shared:WaitForChild("CalamityModels"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local SummonEvent = Remotes:WaitForChild("BlackGokuSummon") :: RemoteEvent
local FightEvent = Remotes:WaitForChild("BlackGokuFight") :: RemoteEvent

local V = Vector3.new
local RGB = Color3.fromRGB
local DURATION = C.CutsceneTime
local SCALE = 1.6
local RENDER_NAME = "KFF_ZamasuWish"
local ROSE = RGB(255, 80, 190)
local VIOLET = RGB(150, 70, 230)
local GOLD = RGB(255, 210, 90)
local SHENRON_C = RGB(255, 200, 70)
local ZAMASU_C = RGB(150, 230, 140)
local OFFSET = 6 -- giriş səhnəsi: əsas timeline (dialoqlar, pozalar, kamera) bu qədər sonra başlayır
local WALK_END = 8.0 -- giriş kadrının sonu (mütləq vaxt)
-- giriş: klonların dayandığı yerlər (Zamasu-nun ayağına nisbətən; +X tərəfdən, meydanda)
local SLOTS = { V(74, 0, 0), V(77, 0, -5), V(77, 0, 5), V(80, 0, -10), V(80, 0, 10), V(83, 0, 0) }
local GROUND = -6.0 -- meydanın səthi (qurbangahın zirvəsindən aşağı)

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end
local function prog(t: number, a: number, b: number): number
	return smooth((t - a) / (b - a))
end
local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

-- danışıq sətirləri (əsas timeline-ın saniyəsi; mütləq vaxt = + OFFSET)
local LINES = {
	{ at = 6.0, to = 10.4, who = "SUPER SHENRON", color = SHENRON_C,
		text = "Who dares awaken me from my eternal slumber? Speak your wish... Any wish, I shall grant." },
	{ at = 10.5, to = 12.7, who = "ZAMASU", color = ZAMASU_C,
		text = "The gods have turned their eyes from this rotten world. Then I shall be its judgment." },
	{ at = 12.8, to = 18.5, who = "ZAMASU", color = ZAMASU_C, big = true,
		text = "SUPER SHENRON! MY WISH IS FOR YOU TO SWAP MY BODY WITH THAT OF THE SAIYAN... SON GOKU!" },
	{ at = 18.9, to = 21.5, who = "SUPER SHENRON", color = SHENRON_C,
		text = "So be it. Your wish... has been granted." },
	{ at = 27.4, to = 32.5, who = "GOKU BLACK", color = ROSE,
		text = "Fascinating... So this is how it feels to be Goku. Such power, surging through every vein." },
	{ at = 32.9, to = 37.4, who = "GOKU BLACK", color = ROSE, big = true,
		text = "Hehehe... Ha... HAHAHAHAHA!" },
	{ at = 39.8, to = 42.9, who = "GOKU BLACK", color = ROSE,
		text = "Hm?... It seems we have some uninvited guests. Allow me to test this body on you." },
}

---------------------------------------------------------------- pozalar (FighterRig v2)
local function pose(t: { [string]: Vector3 })
	local p = Rig.RestPose()
	for k, v in pairs(t) do
		p[k] = v
	end
	return p
end
local function lerpPose(a, b, k: number)
	local out = {}
	for _, f in ipairs(Rig.Fields) do
		out[f] = a[f]:Lerp(b[f], k)
	end
	return out
end
local function sample(keys, t: number)
	if t <= keys[1][1] then
		return table.clone(keys[1][2])
	end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if t <= b[1] then
			return lerpPose(a[2], b[2], smooth((t - a[1]) / math.max(1e-3, b[1] - a[1])))
		end
	end
	return table.clone(keys[#keys][2])
end

local Z_LOOKUP = pose({ chest = V(0.1, 0, 0), head = V(0.42, 0, 0), uaR = V(0, 0, 0.1), laR = V(0.25, 0, 0), uaL = V(0, 0, -0.1), laL = V(0.25, 0, 0) })
local Z_RAISE = pose({ chest = V(0.12, 0, 0), head = V(0.4, 0, 0), uaR = V(2.5, 0, 0.2), laR = V(0.15, 0, 0), uaL = V(0.1, 0, -0.12), laL = V(0.6, 0, 0) })
local Z_SWAP = pose({ chest = V(0.25, 0, 0), head = V(0.3, 0, 0), uaR = V(0.3, 0, 1.2), laR = V(0.2, 0, 0), uaL = V(0.3, 0, -1.2), laL = V(0.2, 0, 0) })
local Z_KEYS = { { 0, Z_LOOKUP }, { 14.8, Z_LOOKUP }, { 15.8, Z_RAISE }, { 21.6, Z_RAISE }, { 22.6, Z_SWAP }, { 25, Z_SWAP } }

local B_HUNCH = pose({ pel = V(0, -0.3, 0), chest = V(-0.35, 0, 0), head = V(-0.35, 0, 0), uaR = V(0.2, 0, 0.15), laR = V(0.5, 0, 0), uaL = V(0.2, 0, -0.15), laL = V(0.5, 0, 0) })
local B_HANDS = pose({ chest = V(-0.12, 0, 0), head = V(-0.5, 0, 0), uaR = V(0.5, -0.2, 0.25), laR = V(1.25, 0, 0), uaL = V(0.5, 0.2, -0.25), laL = V(1.25, 0, 0) })
local B_LAUGH = pose({ pel = V(0, -0.1, 0), chest = V(0.35, 0, 0), head = V(0.55, 0, 0), uaR = V(0.35, 0, 1.0), laR = V(0.5, 0, 0), uaL = V(0.35, 0, -1.0), laL = V(0.5, 0, 0) })
local B_SMIRK = pose({ chest = V(0.02, 0, 0), head = V(-0.05, 0, 0), uaR = V(0.05, 0, 0.12), laR = V(0.35, 0, 0), uaL = V(0.05, 0, -0.12), laL = V(0.35, 0, 0) })
local B_KEYS = { { 24.45, B_HUNCH }, { 25.6, B_HUNCH }, { 27.2, B_HANDS }, { 32.4, B_HANDS }, { 33.0, B_LAUGH }, { 37.4, B_LAUGH }, { 38.2, B_SMIRK }, { 60, B_SMIRK } }

---------------------------------------------------------------- köməkçilər
local score: any = nil -- GameAudio.scene
local CUES: { [string]: () -> () } = {
	Ambience = function() score:loop("wind", { vol = 0.8, fade = 2 }) score:music("wish", { fade = 2 }) end,
	Shenron = function() score:sfx("dragonRoar", { vol = 0.7 }) score:sfx("thunder", { vol = 0.6 }) end,
	Wish = function() score:sfx("gong", { vol = 0.5, pitch = 0.8 }) end,
	Granted = function() score:sfx("dragonRoar") score:sfx("riser") end,
	Swap = function() score:sfx("transform") score:sfx("bass") score:sfx("magic") end,
	Fascinating = function() score:quiet(1.5) score:sfx("heartbeat") end,
	Laugh = function()
		score:sfx("evilLaugh", { pitch = 0.95 })
		score:music("black", { fade = 1.5 })
		score:loop("crackle", { vol = 0.6 })
	end,
	Guests = function() score:sfx("bass", { vol = 0.7 }) end,
}
local function sfx(name: string)
	if score and CUES[name] then CUES[name]() end
	local folder = ReplicatedStorage:FindFirstChild("Sounds")
	local src = folder and folder:FindFirstChild("ZamasuWish_" .. name)
	if src and src:IsA("Sound") then
		local s = src:Clone()
		s.Parent = SoundService
		s:Play()
		Debris:AddItem(s, math.max(5, s.TimeLength + 1))
	end
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.LightEmission = 1
	pe.Rate = 0
	for k, v in pairs(props) do
		(pe :: any)[k] = v
	end
	pe.Parent = parent
	return pe
end

local function fxPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	for k, v in pairs(props or {}) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local active = nil

-- Goku Black serverdə yaranıb (Fight.Start anchor-una EndsAt atributu yazır)
local function bossReady(): boolean
	local a = workspace:FindFirstChild(C.ArenaName)
	local m = a and a:FindFirstChild("BlackGokuBoss", true)
	local anchor = m and m:FindFirstChild("Anchor")
	return anchor ~= nil and anchor:GetAttribute("EndsAt") ~= nil
end

---------------------------------------------------------------- cutscene
local function play(info)
	if active then return end
	if type(info) ~= "table" then return end
	if not info.test and player:GetAttribute("KFF_InCosmos") ~= true then return end

	local origin: CFrame? = typeof(info.origin) == "CFrame" and info.origin or nil
	if not origin then
		local a = workspace:FindFirstChild(C.ArenaName)
		local o = a and a:FindFirstChild("Origin")
		origin = o and o:IsA("BasePart") and o.CFrame or nil
	end
	if not origin then return end
	local elapsed0 = 0
	if type(info.t0) == "number" then
		elapsed0 = math.max(0, workspace:GetServerTimeNow() - info.t0)
	end
	if elapsed0 > DURATION - 3 then return end

	local S = { done = false, fight = false, test = info.test == true }
	active = S
	local start = os.clock() - elapsed0
	local O = CFrame.new((origin :: CFrame).Position)
	local Zp = O.Position
	local zCF = CFrame.lookAt(Zp, Zp + V(0, 0, 1)) -- Zamasu Shenron-a (+Z) baxır
	local zc = Zp + V(0, 4.6 * SCALE, 0) -- sinə
	local bh = Zp + V(0, 5.9 * SCALE, 0) -- baş

	---------------------------------------------------------------- səhnə (t=1.0-da workspace-ə qoyulur, ekran qara olanda)
	local folder = Instance.new("Folder")
	folder.Name = "KFF_ZamasuWish"
	score = GameAudio.scene("ZamasuWish")
	score:bind(folder)
	local zam = Models.Zamasu(zCF, SCALE)
	zam.Parent = folder
	local blk = Models.GokuBlack(zCF, SCALE)
	blk.Parent = folder
	local zPose = Models.Poser(zam)
	local bPose = Models.Poser(blk)
	local blkT = {}
	for _, d in ipairs(blk:GetDescendants()) do
		if d:IsA("BasePart") then
			blkT[d] = d.Transparency
			d.Transparency = 1
		end
	end
	local zamCol = {}
	local zamHasMesh = false
	for _, d in ipairs(zam:GetDescendants()) do
		if d:IsA("BasePart") then
			zamCol[d] = d.Color
			if d:IsA("MeshPart") then zamHasMesh = true end
		end
	end
	local zamGlow: Highlight? = nil
	if zamHasMesh then
		local hl = Instance.new("Highlight")
		hl.FillColor = RGB(255, 250, 225)
		hl.OutlineColor = GOLD
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = zam
		zamGlow = hl
	end
	local function keyLight(m: Model, color: Color3, range: number, brightness: number): PointLight
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = brightness
		l.Shadows = false
		l.Parent = m.PrimaryPart
		return l
	end
	keyLight(zam, RGB(235, 255, 235), 14, 0.55) -- soft: a strong warm light washed his green skin to pale
	local blkLight = keyLight(blk, RGB(255, 170, 225), 20, 0)
	local dragon = Models.SuperShenron(O, zc + V(0, 1.5, 0))
	dragon.model.Parent = folder

	-- effekt lövbəri (sinə hündürlüyündə)
	local anchor = fxPart(folder, "FxAnchor", V(1, 1, 1), CFrame.new(zc), GOLD, { Transparency = 1 })
	local att = Instance.new("Attachment")
	att.Parent = anchor
	local sparks = emitter(att, {
		Color = ColorSequence.new(RGB(255, 255, 255), GOLD), Size = NumberSequence.new(0.7, 0),
		Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(180, 180),
		Transparency = NumberSequence.new(0, 1),
	})
	local rising = emitter(att, {
		Color = ColorSequence.new(RGB(255, 245, 210), GOLD), Size = NumberSequence.new(2.2, 0),
		Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(6, 12), EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(30, 30), Transparency = NumberSequence.new(0.2, 1),
	})
	local roseAura = emitter(att, {
		Color = ColorSequence.new(ROSE, VIOLET), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(3, 7), EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(70, 70), Transparency = NumberSequence.new(0.15, 1), RotSpeed = NumberRange.new(-120, 120),
	})

	-- qurbangahın mərkəzindəki kristal + şüa gizlədilir (Zamasu onların yerində dayanır)
	local hiddenAltar = {}
	local arena = workspace:FindFirstChild(C.ArenaName)
	if arena then
		for _, d in ipairs(arena:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == "RitualCrystal" or d.Name == "CrystalShell" or d.Name == "RitualBeam") then
				table.insert(hiddenAltar, d)
			end
		end
	end

	---------------------------------------------------------------- UI
	local gui = Instance.new("ScreenGui")
	gui.Name = "ZamasuWish"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local function frame(name: string, color: Color3, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = z
		f.Parent = gui
		return f
	end
	local topBar = frame("TopBar", Color3.new(0, 0, 0), 5)
	topBar.Size = UDim2.fromScale(1, 0)
	local botBar = frame("BottomBar", Color3.new(0, 0, 0), 5)
	botBar.AnchorPoint = Vector2.new(0, 1)
	botBar.Position = UDim2.fromScale(0, 1)
	botBar.Size = UDim2.fromScale(1, 0)
	local flash = frame("Flash", Color3.new(1, 1, 1), 19)
	flash.BackgroundTransparency = 1
	local fade = frame("Fade", Color3.new(0, 0, 0), 20)
	fade.BackgroundTransparency = 1

	-- altyazı: kənarlara doğru itən yumşaq qaranlıq zolaq + rəngli ad + incə xətt + serif mətn
	local band = Instance.new("Frame")
	band.Name = "SubtitleBand"
	band.BackgroundColor3 = Color3.new(0, 0, 0)
	band.BorderSizePixel = 0
	band.AnchorPoint = Vector2.new(0.5, 0)
	band.Position = UDim2.fromScale(0.5, 0.745)
	band.Size = UDim2.fromScale(1, 0.15)
	band.BackgroundTransparency = 1
	band.ZIndex = 6
	band.Parent = gui
	local bandGrad = Instance.new("UIGradient")
	bandGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0.5), NumberSequenceKeypoint.new(0.5, 0.38),
		NumberSequenceKeypoint.new(0.78, 0.5), NumberSequenceKeypoint.new(1, 1),
	})
	bandGrad.Parent = band

	local who = Instance.new("TextLabel")
	who.Name = "Speaker"
	who.BackgroundTransparency = 1
	who.AnchorPoint = Vector2.new(0.5, 0)
	who.Position = UDim2.fromScale(0.5, 0.758)
	who.Size = UDim2.fromScale(0.5, 0.03)
	who.Font = Enum.Font.Oswald
	who.TextScaled = true
	who.TextStrokeColor3 = Color3.new(0, 0, 0)
	who.TextStrokeTransparency = 0.7
	who.Text = ""
	who.ZIndex = 8
	who.Parent = gui
	local whoMax = Instance.new("UITextSizeConstraint")
	whoMax.MaxTextSize = 22
	whoMax.Parent = who

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.AnchorPoint = Vector2.new(0.5, 0)
	divider.Position = UDim2.fromScale(0.5, 0.792)
	divider.Size = UDim2.new(0.16, 0, 0, 2)
	divider.BorderSizePixel = 0
	divider.BackgroundTransparency = 1
	divider.ZIndex = 8
	divider.Parent = gui
	local divGrad = Instance.new("UIGradient")
	divGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	divGrad.Parent = divider

	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.fromScale(0.5, 0.805)
	line.Size = UDim2.fromScale(0.72, 0.075)
	line.Font = Enum.Font.Merriweather
	line.TextScaled = true
	line.TextWrapped = true
	line.TextColor3 = RGB(246, 241, 232)
	line.TextStrokeColor3 = RGB(10, 6, 14)
	line.TextStrokeTransparency = 0.72
	line.LineHeight = 1.1
	line.Text = ""
	line.ZIndex = 8
	line.Parent = gui
	local lineMax = Instance.new("UITextSizeConstraint")
	lineMax.MaxTextSize = 28
	lineMax.Parent = line
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -20, 1, -20)
	skip.Size = UDim2.fromOffset(110, 38)
	skip.BackgroundColor3 = RGB(25, 20, 30)
	skip.BackgroundTransparency = 0.3
	skip.Font = Enum.Font.GothamBold
	skip.TextSize = 18
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.Text = "SKIP ▶"
	skip.ZIndex = 9
	skip.Visible = false
	skip.Parent = gui
	Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 8)

	---------------------------------------------------------------- vəziyyət (bərpa üçün)
	local cam = workspace.CurrentCamera
	local fov0 = cam.FieldOfView
	local disabledGuis, coreOff = {}, {}
	local clones = {} -- { model, slot, walk, idle, yoff, delay, walking, arrived }
	local hum0 = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local ws0, jp0, jh0 = 0, 50, 7.2
	if hum0 then
		ws0, jp0, jh0 = hum0.WalkSpeed, hum0.JumpPower, hum0.JumpHeight
		hum0.WalkSpeed = 0
		hum0.JumpPower = 0
		hum0.JumpHeight = 0
	end
	local shown, revealed = false, false
	local fired = {}
	local beam: BasePart? = nil
	local orbit: { BasePart } = {}
	local zamAlive, blkShown = true, false
	local lastDragon = -math.huge
	local curLine = nil
	local G = Zp + V(0, 0, -40)
	local dirG = V(0, 0, -1)
	local conns = {}

	local function setChars(hidden: boolean)
		for _, pl in ipairs(Players:GetPlayers()) do
			local ch = pl.Character
			if ch then
				for _, d in ipairs(ch:GetDescendants()) do
					if d:IsA("BasePart") or d:IsA("Decal") then
						d.LocalTransparencyModifier = hidden and 1 or 0
					end
				end
			end
		end
	end

	local function finish()
		if S.done then return end
		S.done = true
		RunService:UnbindFromRenderStep(RENDER_NAME)
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		setChars(false)
		for _, p in ipairs(hiddenAltar) do
			if p.Parent then p.LocalTransparencyModifier = 0 end
		end
		for _, g in ipairs(disabledGuis) do
			if g.Parent then g.Enabled = true end
		end
		for _, ct in ipairs(coreOff) do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, true)
		end
		folder:Destroy()
		cam.CameraType = Enum.CameraType.Custom
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h then cam.CameraSubject = h end
		cam.FieldOfView = fov0
		if hum0 and hum0.Parent then
			if hum0.WalkSpeed == 0 and ws0 > 0 then hum0.WalkSpeed = ws0 end
			hum0.JumpPower = jp0
			hum0.JumpHeight = jh0
		end
		-- qaralıqdan yavaşca çıx
		topBar.Visible, botBar.Visible, who.Visible, line.Visible, skip.Visible, flash.Visible = false, false, false, false, false, false
		local tw = TweenService:Create(fade, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
		tw.Completed:Connect(function()
			gui:Destroy()
		end)
		tw:Play()
		active = nil
	end
	S.finish = finish
	skip.Activated:Connect(function()
		fade.BackgroundTransparency = 0
		-- server bizi dərhal döyüş kraterinə aparır (hamı skip edibsə boss da dərhal çıxır)
		if not S.test then
			local r = Remotes:FindFirstChild("BlackGokuSkip")
			if r and r:IsA("RemoteEvent") then r:FireServer() end
		end
		-- boss serverdə yaranana və yüklənənə qədər qaralıq qalır (boş krater / gec yüklənən boss görünmür)
		S.skipping = true
		task.spawn(function()
			local deadline = os.clock() + 6
			repeat task.wait(0.1) until S.done or bossReady() or os.clock() > deadline
			task.wait(0.5)
			if not S.done then finish() end
		end)
	end)
	table.insert(conns, player.CharacterAdded:Connect(function()
		fade.BackgroundTransparency = 0
		finish()
	end))

	local function once(key: string, t: number, at: number, fn: () -> ())
		if t >= at and not fired[key] then
			fired[key] = true
			fn()
		end
	end

	local function shakeCF(intensity: number, t: number): CFrame
		if intensity <= 0 then return CFrame.identity end
		local nz = math.noise
		return CFrame.new(nz(t * 13, 1.3) * intensity, nz(t * 13, 2.7) * intensity, 0)
			* CFrame.Angles(nz(t * 11, 3.1) * intensity * 0.02, nz(t * 11, 4.9) * intensity * 0.02, 0)
	end

	-- kamera: (CFrame, FOV, sarsıntı)
	local function camAt(t: number): (CFrame, number, number)
		local H = dragon.headNow.Position
		local hl = (zc - H).Unit
		if t < 6.0 then -- 1. ümumi plan: əjdaha göydə
			local k = prog(t, 2.0, 6.0)
			return CFrame.lookAt(Zp + V(-40, 3, -64):Lerp(V(-30, 6, -48), k), (O * CFrame.new(0, 110, 95)).Position), 70 - 8 * k, 0
		elseif t < 10.0 then -- 2. Shenron-un üzü
			local k = prog(t, 6.0, 10.0)
			return CFrame.lookAt(H + hl * (50 - 10 * k) + V(9, -7, 0), H + V(0, 2, 0)), 50, 0
		elseif t < 12.6 then -- 3. başın arxasından aşağıda Zamasu
			local k = prog(t, 10.0, 12.6)
			return CFrame.lookAt((H - hl * 22 + V(7, 18, 0)):Lerp(H + hl * 30 + V(5, 6, 0), k * 0.6), Zp + V(0, 5, 0)), 55 - 10 * k, 0
		elseif t < 15.6 then -- 4. Zamasu yaxın plan
			local k = prog(t, 12.6, 15.6)
			return CFrame.lookAt(Zp + V(3.5, 5.5, 16):Lerp(V(2.5, 6, 12.5), k), bh), 48, 0
		elseif t < 18.6 then -- 5. Zamasu-nun çiynindən əjdahaya
			local k = prog(t, 15.6, 18.6)
			return CFrame.lookAt(Zp + V(-5, 11, -9):Lerp(V(-4, 10, -7), k), H), 62, 0
		elseif t < 21.6 then -- 6. Shenron-un gözləri
			local k = prog(t, 18.6, 21.6)
			local eyes = dragon.headNow * V(0, 4.2, -10)
			return CFrame.lookAt(eyes + hl * (18 - 4 * k) + V(0, 1.5, 0), eyes), 40 - 6 * k, t > 19.5 and 0.15 or 0
		elseif t < 27.0 then -- 7. bədən dəyişməsi: Zamasu ətrafında dövrə
			local k = prog(t, 21.6, 27.0)
			local ang = math.rad(25 + 85 * k)
			local r = 24 - 4 * k
			local sh = 0
			if t > 23 and t < 24.4 then
				sh = 0.12 + 0.25 * prog(t, 23, 24.4)
			elseif t >= 24.4 then
				sh = 0.6 * (1 - prog(t, 24.4, 26.2))
			end
			return CFrame.lookAt(zc + V(math.sin(ang) * r, 2 + 2 * k, math.cos(ang) * r), zc + V(0, 1, 0)), 58, sh
		elseif t < 29.8 then -- 8. çiynin üstündən əllərə
			local k = prog(t, 27.0, 29.8)
			return CFrame.lookAt(Zp + V(-3.2, 11.5, -3):Lerp(V(-2.6, 11, -2.2), k), Zp + V(0.3, 7.2, 2.2)), 45, 0
		elseif t < 32.6 then -- 9. üz: "Fascinating..."
			local k = prog(t, 29.8, 32.6)
			return CFrame.lookAt(Zp + V(1.6, 7.6, 7.5):Lerp(V(1.2, 8, 6.2), k), Zp + V(0, 9.2, 0)), 36, 0
		elseif t < 35.0 then -- 10. arxadan: gülüş, əjdaha yox olur
			local k = prog(t, 32.6, 35.0)
			return CFrame.lookAt(Zp + V(-8, 3, -15):Lerp(V(-9, 2.5, -18), k), Zp + V(0, 14, 10)), 62, 0.12
		elseif t < 37.6 then -- 11. aşağıdan öndən: gülüş
			local k = prog(t, 35.0, 37.6)
			return CFrame.lookAt(Zp + V(1.5, 2.6, 16):Lerp(V(1.2, 2.4, 12.5), k), Zp + V(0, 9, 0)), 55, 0.18
		elseif t < 40.0 then -- 12. çiynin üstündən qonaqlara
			local right = dirG:Cross(V(0, 1, 0)).Unit
			return CFrame.lookAt(bh - dirG * 5.5 + right * 1.8 + V(0, 0.8, 0), G + V(0, 2, 0)), 50, 0
		else -- 13. üz: "uninvited guests"
			local k = prog(t, 40.0, 43.0)
			return CFrame.lookAt(bh + dirG * (7.5 - 1.5 * k) + V(0, -0.4, 0), bh), 38, 0
		end
	end

	local function setLine(t: number)
		local found = nil
		for _, l in ipairs(LINES) do
			if t >= l.at and t < l.to then
				found = l
				break
			end
		end
		if found ~= curLine then
			curLine = found
			if found then
				who.Text = found.who
				who.TextColor3 = found.color
				divider.BackgroundColor3 = found.color
				line.Text = found.text
				if found.big then
					-- vurğulu sətir (arzu, gülüş): hündür, böyük hərflər, isti qızılı
					line.Font = Enum.Font.Oswald
					line.TextColor3 = RGB(255, 236, 196)
					lineMax.MaxTextSize = 40
					line.Size = UDim2.fromScale(0.8, 0.09)
				else
					line.Font = Enum.Font.Merriweather
					line.TextColor3 = RGB(246, 241, 232)
					lineMax.MaxTextSize = 28
					line.Size = UDim2.fromScale(0.72, 0.075)
				end
			else
				who.Text, line.Text = "", ""
			end
		end
		local a = 1
		if found then
			line.MaxVisibleGraphemes = math.floor((t - found.at) * 40)
			a = math.max(1 - prog(t, found.at, found.at + 0.25), prog(t, found.to - 0.35, found.to))
			line.TextTransparency, who.TextTransparency = a, a
			line.TextStrokeTransparency = 0.72 + 0.28 * a
			who.TextStrokeTransparency = 0.7 + 0.3 * a
		end
		band.BackgroundTransparency = found and a or 1
		divider.BackgroundTransparency = found and (0.15 + 0.85 * a) or 1
	end

	---------------------------------------------------------------- giriş: biz kadra addımlayırıq
	-- Arenadakı oyunçuların lokal klonları (əsl personajlar cutscene boyu gizlidir): +X tərəfdən qurbangaha doğru yeriyib
	-- meydanda dayanırlar; qarşıda Zamasu ilə Super Shenron üz-üzədir. Sonda Goku Black bu dəstəyə çevrilir.
	local function loadAnim(animator: Animator, src: Model, kind: string, child: string): AnimationTrack?
		local animate = src:FindFirstChild("Animate")
		local holder = animate and animate:FindFirstChild(kind)
		local an = holder and (holder:FindFirstChild(child) or holder:FindFirstChildOfClass("Animation"))
		if an and an:IsA("Animation") then
			local ok, tr = pcall(animator.LoadAnimation, animator, an)
			if ok then return tr end
		end
		return nil
	end

	local function makeClones()
		local list = {}
		for _, pl in ipairs(Players:GetPlayers()) do
			local ch = pl.Character
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			if pl == player then
				table.insert(list, 1, pl)
			elseif hrp and (hrp.Position - Zp).Magnitude < C.ArenaRadius then
				table.insert(list, pl)
			end
		end
		for i, pl in ipairs(list) do
			if i > #SLOTS then break end
			local ch = pl.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			local hrp = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
			if ch and hum and hrp then
				local arch = ch.Archivable
				ch.Archivable = true
				local ok, cl = pcall(function() return ch:Clone() end)
				ch.Archivable = arch
				local cHum = ok and cl and cl:FindFirstChildOfClass("Humanoid")
				local cRoot = ok and cl and cl:FindFirstChild("HumanoidRootPart") :: BasePart?
				if cl and cHum and cRoot then
					for _, d in ipairs(cl:GetDescendants()) do
						if d:IsA("BaseScript") or d:IsA("Tool") or d:IsA("BillboardGui") or d:IsA("ForceField") then
							d:Destroy()
						elseif d:IsA("BasePart") then
							d.CanCollide = false
							d.CanTouch = false
							d.CanQuery = false
							d.Anchored = false
							d.LocalTransparencyModifier = 0
						elseif d:IsA("Decal") then
							d.LocalTransparencyModifier = 0
						end
					end
					cRoot.Anchored = true
					cHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					cHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
					pcall(function() cHum.EvaluateStateMachine = false end)
					cl.Name = "Guest_" .. pl.Name
					cl.Parent = folder
					local animator = cHum:FindFirstChildOfClass("Animator")
					if not animator then
						animator = Instance.new("Animator")
						animator.Parent = cHum
					end
					local yoff = hum.RigType == Enum.HumanoidRigType.R6 and 3 or (hum.HipHeight + hrp.Size.Y / 2)
					local c = {
						model = cl, slot = SLOTS[i], yoff = yoff, delay = (i - 1) * 0.3,
						walk = loadAnim(animator :: Animator, ch, "walk", "WalkAnim"),
						idle = loadAnim(animator :: Animator, ch, "idle", "Animation1"),
						walking = false, arrived = false,
					}
					table.insert(clones, c)
				end
			end
		end
	end

	local function clonePos(c, e: number): CFrame
		local stop = Zp + c.slot
		local pos = (stop + V(30, 0, 0)):Lerp(stop, e)
		local p = V(pos.X, Zp.Y + GROUND + c.yoff, pos.Z)
		return CFrame.lookAt(p, p + V(-1, 0, 0)) -- qurbangaha (-X) baxır
	end

	local function updateClones(T: number)
		for _, c in ipairs(clones) do
			if not c.arrived and c.model.Parent then
				local k = clamp01((T - 2.0 - c.delay) / 5.2)
				local e = 1 - (1 - k) ^ 2
				c.model:PivotTo(clonePos(c, e))
				if k > 0 and not c.walking then
					c.walking = true
					if c.walk then
						c.walk:Play(0.2)
						c.walk:AdjustSpeed(0.75)
					end
				end
				if k >= 1 then
					c.arrived = true
					if c.walk then c.walk:Stop(0.4) end
					if c.idle then c.idle:Play(0.4) end
				end
			end
		end
	end

	-- giriş kamerası: arxadan, aşağıdan; biz kadra girib uzaqlaşırıq, qarşıda Zamasu və Shenron
	local function walkCam(T: number): (CFrame, number, number)
		local k = prog(T, 1.6, WALK_END)
		local pos = Zp + V(0, GROUND, 0) + V(98, 3.8, -3.5):Lerp(V(90, 6.5, -3), k)
		local target = Zp + V(0, 16, 22):Lerp(V(0, 22, 26), k)
		return CFrame.lookAt(pos, target), 62 - 4 * k, 0
	end

	local function show()
		shown = true
		folder.Parent = workspace
		for _, p in ipairs(hiddenAltar) do
			p.LocalTransparencyModifier = 1
		end
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
				g.Enabled = false
				table.insert(disabledGuis, g)
			end
		end
		for _, ct in ipairs({ Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }) do
			local ok, en = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, ct)
			if ok and en then
				pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, false)
				table.insert(coreOff, ct)
			end
		end
		makeClones()
		cam.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(topBar, TweenInfo.new(0.6), { Size = UDim2.fromScale(1, 0.11) }):Play()
		TweenService:Create(botBar, TweenInfo.new(0.6), { Size = UDim2.fromScale(1, 0.11) }):Play()
		sfx("Ambience")
	end

	---------------------------------------------------------------- hər kadr
	local function step()
		if S.done then return end
		if S.skipping then fade.BackgroundTransparency = 0; return end
		local T = os.clock() - start -- mütləq vaxt (0 = ritual tamamlandı)

		-- ekran qaralır (0-1), səhnə açılır (1.6-2.6), sonda yenə qaralır (son 1 saniyə)
		if T < 1.0 then
			fade.BackgroundTransparency = 1 - prog(T, 0, 1.0)
			return
		end
		if not shown then show() end
		if T < 2.6 then
			fade.BackgroundTransparency = prog(T, 1.6, 2.6)
		elseif T >= DURATION - 1 then
			fade.BackgroundTransparency = 1 - prog(T, DURATION - 1, DURATION)
		else
			fade.BackgroundTransparency = 1
		end
		skip.Visible = T > 1.8 and T < DURATION - 1

		-- bitiş: server döyüş kraterinə teleport edəndə (və ya ehtiyat vaxtı)
		if T >= DURATION and (S.fight or S.test and T >= DURATION + 0.4) then
			finish()
			return
		end
		if T >= DURATION + 4 then
			finish()
			return
		end

		-- əsl personajlar gizli qalır (səhnədə bizi klonlar təmsil edir)
		setChars(true)
		updateClones(T)

		local t = T - OFFSET -- əsas səhnənin vaxtı

		-- Shenron (30 Hz)
		if t - lastDragon >= 1 / 30 then
			lastDragon = t
			local speaking = (t >= 6.2 and t < 10.0) or (t >= 18.9 and t < 21.5)
			local target = 0.05
			if speaking then
				target = 0.16 + 0.14 * math.abs(math.sin(t * 9))
			elseif t >= 21.6 and t < 24.6 then
				target = 0.38
			end
			dragon.jaw += (target - dragon.jaw) * 0.35
			local lift = prog(t, 18.6, 19.6) * (1 - prog(t, 21.4, 22.2))
			dragon.headExtra = CFrame.Angles(-0.08 * lift + 0.05 * prog(t, 21.6, 22.4) * (1 - prog(t, 24.4, 26)), 0, 0)
			local eyesK = 0
			if t < 24.4 then
				eyesK = prog(t, 19.4, 20.2)
			else
				eyesK = 1 - 0.7 * prog(t, 24.4, 26)
			end
			dragon.SetEyes(eyesK)
			if t >= 33.0 and dragon.alpha < 1 then
				dragon.SetAlpha(prog(t, 33.0, 36.0))
			end
			if dragon.alpha < 1 then
				dragon.Update(t)
			end
		end
		once("sparkle", t, 33.0, function()
			dragon.Sparkle(25)
		end)

		-- Zamasu
		if zamAlive then
			local p = sample(Z_KEYS, t)
			p.chest = p.chest + V(math.sin(t * 1.6) * 0.015, 0, 0)
			local lift = 1.5 * prog(t, 22.0, 24.4)
			zPose.Apply(p, zCF * CFrame.new(0, lift, 0))
			if t >= 23.0 then
				local k = prog(t, 23.0, 24.4)
				if zamGlow then
					zamGlow.FillTransparency = 1 - 0.85 * k
					zamGlow.OutlineTransparency = 1 - 0.95 * k
				else
					local white = RGB(255, 250, 225)
					for part, col in pairs(zamCol) do
						part.Color = col:Lerp(white, k)
					end
					once("zamNeon", t, 23.9, function()
						for part in pairs(zamCol) do
							part.Material = Enum.Material.Neon
						end
					end)
				end
			end
		end

		-- arzu: qızılı şüa + hissəciklər + orbit
		once("wishFx", t, 21.8, function()
			sfx("Swap")
			sparks.Rate = 90
			rising.Rate = 50
			beam = fxPart(folder, "WishBeam", V(1, 3, 3), CFrame.new(zc), RGB(255, 225, 120), { Shape = Enum.PartType.Cylinder, Transparency = 0.15 })
			for i = 1, 16 do
				table.insert(orbit, fxPart(folder, "Orbit", V(0.7, 0.7, 0.7), CFrame.new(zc), i % 2 == 0 and GOLD or RGB(255, 255, 255), { Shape = Enum.PartType.Ball }))
			end
		end)
		if beam then
			local m = dragon.MouthPos()
			local len = (zc - m).Magnitude
			local w = 3 + math.sin(t * 22) * 0.7 + 2 * prog(t, 23, 24.4)
			beam.Size = V(len, w, w)
			beam.CFrame = CFrame.lookAt((m + zc) / 2, zc) * CFrame.Angles(0, math.pi / 2, 0)
		end
		if #orbit > 0 then
			local k = prog(t, 22.0, 24.4)
			for i, o in ipairs(orbit) do
				local a = t * 6 + i * (math.pi * 2 / 16)
				local r = 4.8 - 2 * k
				o.CFrame = CFrame.new(Zp + V(math.cos(a) * r, (i / 16) * 11 + math.sin(t * 3 + i) * 0.8, math.sin(a) * r))
			end
		end

		-- bədən dəyişməsi (24.4): ağ partlayış -> Goku Black
		once("swap", t, 24.4, function()
			flash.BackgroundTransparency = 0
			TweenService:Create(flash, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
			zamAlive = false
			zam:Destroy()
			for part, t0 in pairs(blkT) do
				part.Transparency = t0
			end
			blkShown = true
			blkLight.Brightness = 0.6
			if beam then beam:Destroy() beam = nil end
			for _, o in ipairs(orbit) do o:Destroy() end
			orbit = {}
			sparks.Rate = 0
			rising.Rate = 0
			sparks:Emit(120)
			roseAura.Rate = 45
			-- yerə yayılan çəhrayı dalğa
			local ring = fxPart(folder, "Shockwave", V(0.3, 4, 4), CFrame.new(Zp + V(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), ROSE,
				{ Shape = Enum.PartType.Cylinder, Transparency = 0.1 })
			TweenService:Create(ring, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = V(0.3, 80, 80), Transparency = 1 }):Play()
		end)

		-- Goku Black
		if blkShown then
			-- qonaqlar: kamera onlara çevrilir, Black da
			once("reveal", t, 37.6, function()
				revealed = true
				-- qonaqlar = girişdə yeriyən klon dəstəsi (onların mərkəzi)
				if #clones > 0 then
					local sum = Vector3.zero
					for _, c in ipairs(clones) do
						sum += c.slot
					end
					G = Zp + sum / #clones + V(0, GROUND + 3, 0)
				else
					G = Zp + V(77, GROUND + 3, 0)
				end
				local d = flat(G - Zp)
				if d.Magnitude < 1 then d = V(1, 0, 0) end
				dirG = d.Unit
				roseAura.Rate = 25
				sfx("Guests")
			end)
			local p = sample(B_KEYS, t)
			if t >= 33.0 and t < 37.4 then
				p.chest = p.chest + V(math.sin(t * 30) * 0.035, 0, 0)
				p.head = p.head + V(math.sin(t * 30 + 0.7) * 0.06, 0, 0)
			end
			local base = zCF
			if t >= 38.0 then
				base = zCF:Lerp(CFrame.lookAt(Zp, Zp + dirG), prog(t, 38.0, 39.2))
			end
			base = base * CFrame.new(0, 1.5 * (1 - prog(t, 24.45, 26.0)), 0)
			bPose.Apply(p, base)
		end
		once("laughAura", t, 33.0, function()
			roseAura.Rate = 90
			sfx("Laugh")
		end)
		once("shenronVoice", t, 6.2, function() sfx("Shenron") end)
		once("wishVoice", t, 12.8, function() sfx("Wish") end)
		once("grantVoice", t, 18.9, function() sfx("Granted") end)
		once("fascinating", t, 27.4, function() sfx("Fascinating") end)

		-- kamera
		local cf, fov, sh
		if T < WALK_END then
			cf, fov, sh = walkCam(T)
		else
			cf, fov, sh = camAt(t)
		end
		cam.CFrame = cf * shakeCF(sh, t)
		cam.FieldOfView = fov
		setLine(t)
	end

	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local ok, err = pcall(step)
		if not ok then
			warn("[ZamasuWish] " .. tostring(err))
			fade.BackgroundTransparency = 0
			finish()
		end
	end)
end

SummonEvent.OnClientEvent:Connect(function(info)
	local ok, err = pcall(play, info)
	if not ok then
		warn("[ZamasuWish] start: " .. tostring(err))
		if active and active.finish then active.finish() end
		active = nil
	end
end)

-- server oyunçuları döyüş kraterinə apardı -> cutscene bitir (qaralıqdan çıxır)
FightEvent.OnClientEvent:Connect(function()
	local S = active
	if not S then return end
	if S.skipping then return end -- skip: bitirmə bossReady gözləyən döngədədir
	S.fight = true
	if S.finish then
		task.delay(0.15, function()
			if not S.done then S.finish() end
		end)
	end
end)
