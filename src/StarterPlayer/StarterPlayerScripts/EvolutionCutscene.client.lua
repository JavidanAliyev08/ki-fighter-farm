-- LocalScript: StarterPlayerScripts/EvolutionCutscene
-- King Kai Evolution kinematikası (yalnız lokal, ~10.6s, SKIP düyməsi var).
-- Server: GameServer Actions.Evolve -> Remotes.EvolutionDone { uid, from, to, variant, level, rank, zk, weapon, trait, partner, isNew }
-- Səhnə oyunçunun qarşısında qurulur (yer raycast), fighter oyunçuya baxır.
--   0.0  Intro: letterbox, köhnə forma görünür (füzyonda partnyor da)
--   1.4  Güc yığımı: aura, qalxan daşlar, şimşəklər, yer halqası, titrəmə
--   3.6  Pik: qışqırıq pozası, yer çatı, ekran rəngi
--   4.6  Həddən artıq: bədən ağ parlayır, işıq sütunu, partnyor birləşir
--   5.6  PARTLAYIŞ: ağ flash, yeni forma, şok dalğaları, daşlar səpələnir
--   6.5  Ad kartı (yeni forma, rarity, Power), kamera ətrafında fırlanır
--  10.6  Hər şey bərpa olunur
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local GOLD = RGB(255, 210, 80)
local FONT = Enum.Font.FredokaOne

-- Zaman cədvəli
local T_CHARGE = 1.4
local T_PEAK = 3.6
local T_OVER = 4.6
local T_BURST = 5.6
local T_CARD = 6.5
local T_END = 10.6

local SOUNDS = {
	rumble = "rbxasset://sounds/Launching rocket.wav",
	boom = "rbxasset://sounds/Rocket shot.wav",
	whoosh = "rbxasset://sounds/Rocket whoosh 01.wav",
	ping = "rbxasset://sounds/electronicpingshort.wav",
}

-- Pozalar (FighterRig sahələri) ---------------------------------------------
local GUARD = Rig.GuardPose()
local CHARGE = {
	pel = V(0, -0.55, 0), pelR = V(0, 0, 0),
	chest = V(0.2, 0, 0), head = V(0.3, 0, 0),
	uaR = V(0.15, 0, 0.55), laR = V(0.55, 0, -0.35),
	uaL = V(0.15, 0, -0.55), laL = V(0.55, 0, 0.35),
	fR = V(1.25, 0.65, 0), fL = V(-1.25, 0.65, 0),
	frR = V(0, -0.3, 0), frL = V(0, 0.3, 0),
}
local SCREAM = {
	pel = V(0, -0.75, 0), pelR = V(0, 0, 0),
	chest = V(0.38, 0, 0), head = V(0.5, 0, 0),
	uaR = V(-0.1, 0, 1.0), laR = V(0.25, 0, -0.1),
	uaL = V(-0.1, 0, -1.0), laL = V(0.25, 0, 0.1),
	fR = V(1.45, 0.65, 0.05), fL = V(-1.45, 0.65, 0.05),
	frR = V(0, -0.35, 0), frL = V(0, 0.35, 0),
}
local HERO = {
	pel = V(0, -0.12, 0), pelR = V(0, 0.1, 0),
	chest = V(0.06, -0.08, 0), head = V(-0.06, 0.1, 0),
	uaR = V(0.05, 0, 0.3), laR = V(0.4, 0, -0.15),
	uaL = V(0.05, 0, -0.3), laL = V(0.4, 0, 0.15),
	fR = V(0.85, 0.65, 0.1), fL = V(-0.8, 0.65, -0.15),
	frR = V(0, -0.3, 0), frL = V(0, 0.25, 0),
}

local function lerpPose(a, b, t: number)
	local o = {}
	for _, k in ipairs(Rig.Fields) do
		o[k] = a[k]:Lerp(b[k], t)
	end
	return o
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function seg(t: number, a: number, b: number): number
	return clamp01((t - a) / (b - a))
end
local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end
local function rnd(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- Kömək funksiyaları ------------------------------------------------------------
local fx: Folder? = nil

local function part(props): BasePart
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Neon
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent or fx
	return p
end

local function tween(o, time: number, goal, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

local soundFolder = Instance.new("Folder")
soundFolder.Name = "EvoCutsceneSounds"
soundFolder.Parent = SoundService
local function sound(id: string, vol: number, pitch: number?, looped: boolean?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.PlaybackSpeed = pitch or 1
	s.Looped = looped == true
	s.Parent = soundFolder
	s:Play()
	if not looped then Debris:AddItem(s, 6) end
	return s
end

-- Şimşək: a -> b arasında zig-zag neon seqmentlər
local function bolt(a: Vector3, b: Vector3, color: Color3, w: number)
	local pts = { a }
	local n = 5
	for i = 1, n - 1 do
		table.insert(pts, a:Lerp(b, i / n) + V(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)) * 0.8)
	end
	table.insert(pts, b)
	for i = 1, #pts - 1 do
		local p0, p1 = pts[i], pts[i + 1]
		local s = part({
			Size = V(w, w, (p1 - p0).Magnitude),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			Color = color,
		})
		Debris:AddItem(s, rnd(0.07, 0.14))
	end
end

-- Fighter modeli: FighterIdle/AuraFX ona toxunmur (tag silinir), Rig ilə əllə animasiya olunur
local function buildFighter(id: string, d, cf: CFrame)
	local ok, m = pcall(FighterBuilder.Build, id, tonumber(d.level) or 1, cf, d.variant or "Normal", d.rank, d.zk, d.weapon, nil, d.trait)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	for _, x in ipairs(m:GetDescendants()) do
		if x:IsA("BillboardGui") or x:IsA("Script") or x:IsA("LocalScript") then x:Destroy() end
	end
	local rig = { model = m, cap = Rig.Capture(m), extras = {}, looks = {} }
	local base = m:GetPivot()
	local known = rig.cap and rig.cap.known or {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			if not known[p] then
				table.insert(rig.extras, { part = p, rel = base:ToObjectSpace(p.CFrame) })
			end
			if p.Transparency < 1 then
				table.insert(rig.looks, { part = p, color = p.Color, mat = p.Material, tr = p.Transparency })
			end
		end
	end
	return rig
end

local function poseRig(rig, pose, rootCF: CFrame)
	local parts, cfs = {}, {}
	if rig.cap then
		rig.cap.base = rootCF
		local frames = Rig.Frames(rig.cap, Rig.Solve(pose))
		for i, p in ipairs(rig.cap.parts) do
			parts[#parts + 1] = p
			cfs[#cfs + 1] = frames[i]
		end
	end
	for _, e in ipairs(rig.extras) do
		parts[#parts + 1] = e.part
		cfs[#cfs + 1] = rootCF * e.rel
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- glow 0..1 = orijinal -> ağ neon, fade 0..1 = görünməz -> orijinal şəffaflıq
local function lookRig(rig, glow: number, fade: number)
	for _, l in ipairs(rig.looks) do
		l.part.Color = l.color:Lerp(WHITE, glow)
		if l.mat ~= Enum.Material.ForceField then -- aura topu bərk ağ kürəyə çevrilməsin
			l.part.Material = glow > 0.55 and Enum.Material.Neon or l.mat
		end
		l.part.Transparency = 1 - (1 - l.tr) * fade
	end
end

local function rarityColor(r: string?): Color3
	local rr = Config.RarityById[r or ""]
	return rr and rr.color or WHITE
end
local function fighterName(id: string, variant: string?): string
	local ok, name = pcall(Config.DisplayName, id, variant)
	local f = Config.FighterById[id]
	return (ok and name) or (f and f.name) or tostring(id)
end

-- UI ----------------------------------------------------------------------------
local function label(parent, text: string, size: UDim2, pos: UDim2, color: Color3?, z: number?)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.Text = text
	l.Size = size
	l.Position = pos
	l.TextColor3 = color or WHITE
	l.ZIndex = z or 5
	l.Parent = parent
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Parent = l
	return l
end

local function buildGui()
	local g = Instance.new("ScreenGui")
	g.Name = "EvolutionCutsceneUI"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 200
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = player:WaitForChild("PlayerGui")

	local ui = { gui = g }
	local function bar(top: boolean)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, top and 0 or 1)
		f.Position = UDim2.fromScale(0, top and 0 or 1)
		f.Size = UDim2.fromScale(1, 0)
		f.ZIndex = 3
		f.Parent = g
		return f
	end
	ui.barTop, ui.barBot = bar(true), bar(false)

	ui.tint = Instance.new("Frame")
	ui.tint.Size = UDim2.fromScale(1, 1)
	ui.tint.BorderSizePixel = 0
	ui.tint.BackgroundTransparency = 1
	ui.tint.ZIndex = 1
	ui.tint.Parent = g

	ui.flash = Instance.new("Frame")
	ui.flash.Size = UDim2.fromScale(1, 1)
	ui.flash.BorderSizePixel = 0
	ui.flash.BackgroundColor3 = WHITE
	ui.flash.BackgroundTransparency = 1
	ui.flash.ZIndex = 10
	ui.flash.Parent = g

	ui.title = label(g, "", UDim2.new(0.6, 0, 0.05, 0), UDim2.new(0.2, 0, 0.03, 0), GOLD, 4)
	ui.title.TextTransparency = 1
	ui.title.UIStroke.Transparency = 1

	-- Ad kartı
	local card = Instance.new("Frame")
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 0.86)
	card.Size = UDim2.fromScale(0.7, 0.26)
	card.ZIndex = 5
	card.Visible = false
	card.Parent = g
	ui.card = card
	ui.cardScale = Instance.new("UIScale")
	ui.cardScale.Parent = card
	ui.cardTop = label(card, "✦ EVOLUTION COMPLETE ✦", UDim2.fromScale(1, 0.16), UDim2.fromScale(0, 0), GOLD)
	ui.cardFrom = label(card, "", UDim2.fromScale(1, 0.14), UDim2.fromScale(0, 0.18), RGB(190, 195, 215))
	ui.cardName = label(card, "", UDim2.fromScale(1, 0.36), UDim2.fromScale(0, 0.33), WHITE)
	ui.cardGrad = Instance.new("UIGradient")
	ui.cardGrad.Parent = ui.cardName
	ui.cardInfo = label(card, "", UDim2.fromScale(1, 0.15), UDim2.fromScale(0, 0.72), WHITE)
	ui.cardNew = label(card, "★ NEW IN INDEX ★", UDim2.fromScale(0.4, 0.12), UDim2.fromScale(0.3, 0.89), RGB(120, 255, 160))
	ui.cardNew.Visible = false

	ui.skip = Instance.new("TextButton")
	ui.skip.AnchorPoint = Vector2.new(1, 1)
	ui.skip.Position = UDim2.new(1, -24, 1, -24)
	ui.skip.Size = UDim2.fromOffset(120, 40)
	ui.skip.BackgroundColor3 = RGB(30, 32, 50)
	ui.skip.BackgroundTransparency = 0.25
	ui.skip.Font = FONT
	ui.skip.TextScaled = true
	ui.skip.Text = "SKIP ⏭"
	ui.skip.TextColor3 = WHITE
	ui.skip.ZIndex = 20
	ui.skip.Visible = false
	ui.skip.Parent = g
	do
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = ui.skip
		local s = Instance.new("UIStroke"); s.Color = GOLD; s.Thickness = 2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = ui.skip
		local p = Instance.new("UIPadding"); p.PaddingTop = UDim.new(0, 6); p.PaddingBottom = UDim.new(0, 6); p.Parent = ui.skip
	end
	return ui
end

local function showTitle(ui, text: string)
	ui.title.Text = text
	ui.title.TextTransparency = 1
	ui.title.UIStroke.Transparency = 1
	tween(ui.title, 0.35, { TextTransparency = 0 })
	tween(ui.title.UIStroke, 0.35, { Transparency = 0 })
end

-- Kinematika ----------------------------------------------------------------------
local function stageCFrame(char: Model?): CFrame
	local cam = workspace.CurrentCamera
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local origin, look
	if root then
		origin = root.Position
		look = root.CFrame.LookVector
	else
		origin = cam.Focus.Position
		look = cam.CFrame.LookVector
	end
	look = V(look.X, 0, look.Z)
	if look.Magnitude < 1e-3 then look = V(0, 0, -1) end
	look = look.Unit
	local pos = origin + look * 11
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	if char then table.insert(ex, char) end
	if fx then table.insert(ex, fx) end
	params.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(pos + V(0, 12, 0), V(0, -60, 0), params)
	local y = hit and hit.Position.Y or (origin.Y - 3)
	local ground = V(pos.X, y, pos.Z)
	return CFrame.lookAt(ground, V(origin.X, y, origin.Z))
end

local playing = false
local queue = {}

local function play(d)
	local fromDef = Config.FighterById[d.from]
	local toDef = Config.FighterById[d.to]
	if not fromDef or not toDef then return end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera

	fx = Instance.new("Folder")
	fx.Name = "EvoCutsceneFX"
	fx.Parent = workspace

	local S = stageCFrame(char)
	local ui = buildGui()

	-- bərpa üçün yadda saxla
	-- digər ScreenGui-lər gizlədilir; sonradan yaranan / özünü yenidən açanlar hər kadr yenidən bağlanır
	local hiddenGuis = {}
	local function hideGuis()
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= ui.gui and g.Enabled then
				g.Enabled = false
				if not table.find(hiddenGuis, g) then table.insert(hiddenGuis, g) end
			end
		end
	end
	hideGuis()
	local coreTypes = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }
	local coreWas = {}
	for _, ct in ipairs(coreTypes) do
		local ok, en = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, ct)
		coreWas[ct] = ok and en
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, false)
	end
	local oldFov = cam.FieldOfView
	local hrpWasAnchored = hrp and hrp.Anchored
	if hrp then hrp.Anchored = true end
	cam.CameraType = Enum.CameraType.Scriptable

	local fromAura = fromDef.aura or RGB(120, 200, 255)
	local toAura = toDef.aura or rarityColor(toDef.rarity)
	local toRarity = rarityColor(toDef.rarity)

	-- Modellər
	local fromRig = buildFighter(d.from, d, S)
	local toRig = buildFighter(d.to, d, S)
	local partnerRig = d.partner and buildFighter(d.partner, { level = 1, variant = "Normal" }, S * CFrame.new(-7, 0, 0)) or nil
	local sc = fromRig and fromRig.model:GetScale() or 1
	if fromRig then
		lookRig(fromRig, 0, 0)
		fromRig.model.Parent = fx
	end
	if partnerRig then
		lookRig(partnerRig, 0, 0)
		partnerRig.model.Parent = fx
	end

	-- Effekt hissələri
	local feet = S.Position
	local auraBall = part({ Shape = Enum.PartType.Ball, Size = V(1, 1, 1), CFrame = S * CFrame.new(0, 3 * sc, 0),
		Color = fromAura, Material = Enum.Material.ForceField, Transparency = 1 })
	local emitPart = part({ Size = V(3, 0.2, 3) * sc, CFrame = S * CFrame.new(0, 0.2, 0), Transparency = 1 })
	local flames = Instance.new("ParticleEmitter")
	flames.Texture = "rbxasset://textures/particles/fire_main.dds"
	flames.Color = ColorSequence.new(fromAura, WHITE)
	flames.LightEmission = 1
	flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6 * sc), NumberSequenceKeypoint.new(1, 0.2) })
	flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	flames.Lifetime = NumberRange.new(0.5, 0.9)
	flames.Speed = NumberRange.new(8, 14)
	flames.SpreadAngle = Vector2.new(12, 12)
	flames.Acceleration = V(0, 6, 0)
	flames.Rate = 0
	flames.EmissionDirection = Enum.NormalId.Top
	flames.Parent = emitPart
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(WHITE, fromAura)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.5, 0)
	sparks.Lifetime = NumberRange.new(0.6, 1.2)
	sparks.Speed = NumberRange.new(4, 10)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Rate = 0
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = emitPart
	local light = Instance.new("PointLight")
	light.Color = fromAura
	light.Range = 18
	light.Brightness = 0
	light.Shadows = false
	light.Parent = auraBall
	local groundRing = part({ Shape = Enum.PartType.Cylinder, Size = V(0.15, 1, 1), Color = fromAura, Transparency = 1,
		CFrame = S * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.pi / 2) })
	local crack = part({ Shape = Enum.PartType.Cylinder, Size = V(0.1, 0.1, 0.1), Color = RGB(40, 34, 30),
		Material = Enum.Material.Slate, Transparency = 1, CFrame = S * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2) })
	local column = part({ Shape = Enum.PartType.Cylinder, Size = V(140, 0.1, 0.1), Color = WHITE, Transparency = 1,
		CFrame = S * CFrame.new(0, 70, 0) * CFrame.Angles(0, 0, math.pi / 2) })

	local rocks = {}
	for i = 1, 16 do
		local s = rnd(0.5, 1.3)
		local rock = part({ Size = V(s, s * rnd(0.6, 1), s), Color = RGB(105, 95, 85):Lerp(RGB(70, 66, 62), math.random()),
			Material = Enum.Material.Slate, CFrame = S * CFrame.new(0, -5, 0) })
		table.insert(rocks, { part = rock, r = rnd(3.5, 8) * sc, a = rnd(0, math.pi * 2), h = rnd(1, 6) * sc,
			spd = rnd(0.4, 1.1) * (math.random() < 0.5 and -1 or 1), delay = rnd(0, 1.2), spin = V(rnd(-2, 2), rnd(-2, 2), rnd(-2, 2)) })
	end

	local rumble
	local fired = {}
	local function once(name: string, cond: boolean): boolean
		if cond and not fired[name] then
			fired[name] = true
			return true
		end
		return false
	end

	local skip = false
	ui.skip.Activated:Connect(function() skip = true end)

	local shakeAmp = 0
	local swapped = false
	local rocksFree = false

	local function update(t: number, dt: number)
		-- one-shot hadisələr ------------------------------------------------------------
		if once("intro", true) then
			tween(ui.barTop, 0.6, { Size = UDim2.fromScale(1, 0.11) })
			tween(ui.barBot, 0.6, { Size = UDim2.fromScale(1, 0.11) })
			showTitle(ui, "⚡ KING KAI • EVOLUTION ⚡")
			sound(SOUNDS.whoosh, 0.6, 0.8)
		end
		if once("skipBtn", t > 1) then ui.skip.Visible = true end
		if once("charge", t >= T_CHARGE) then
			showTitle(ui, fighterName(d.from, d.variant):upper() .. (partnerRig and " + " .. fighterName(d.partner):upper() .. " • FUSION!" or " IS POWERING UP!"))
			flames.Rate = 45
			sparks.Rate = 20
			rumble = sound(SOUNDS.rumble, 0.5, 0.55, true)
			tween(groundRing, 1.2, { Size = V(0.15, 9 * sc, 9 * sc), Transparency = 0.35 })
		end
		if once("peak", t >= T_PEAK) then
			flames.Rate = 90
			sparks.Rate = 50
			tween(crack, 0.25, { Size = V(0.1, 8 * sc, 8 * sc), Transparency = 0 }, Enum.EasingStyle.Back)
			ui.tint.BackgroundColor3 = fromAura
			tween(ui.tint, 0.4, { BackgroundTransparency = 0.85 })
			sound(SOUNDS.whoosh, 0.8, 0.6)
			if rumble then tween(rumble, 1.5, { PlaybackSpeed = 0.8, Volume = 0.8 }) end
			showTitle(ui, "AAAAAAHHHHH!!")
		end
		if once("over", t >= T_OVER) then
			tween(ui.title, 0.3, { TextTransparency = 1 })
			tween(ui.title.UIStroke, 0.3, { Transparency = 1 })
			tween(ui.tint, 0.9, { BackgroundTransparency = 0.6, BackgroundColor3 = WHITE })
			tween(column, 1.0, { Size = V(140, 7 * sc, 7 * sc), Transparency = 0.1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		if once("burst", t >= T_BURST) then
			swapped = true
			rocksFree = true
			ui.flash.BackgroundTransparency = 0
			tween(ui.flash, 1.0, { BackgroundTransparency = 1 })
			tween(ui.tint, 0.6, { BackgroundTransparency = 1 })
			if rumble then rumble:Stop() end
			sound(SOUNDS.boom, 1, 0.55)
			sound(SOUNDS.boom, 0.7, 0.35)
			if fromRig then fromRig.model:Destroy() end
			if partnerRig then partnerRig.model:Destroy() end
			if toRig then
				lookRig(toRig, 1, 1)
				toRig.model.Parent = fx
			end
			auraBall.Color = toAura
			light.Color = toAura
			flames.Color = ColorSequence.new(toAura, WHITE)
			sparks.Color = ColorSequence.new(WHITE, toAura)
			flames:Emit(60)
			sparks:Emit(80)
			flames.Rate = 25
			sparks.Rate = 12
			tween(column, 0.8, { Size = V(140, 0.1, 0.1), Transparency = 1 })
			tween(groundRing, 0.6, { Transparency = 1 })
			-- şok dalğaları
			local ringA = part({ Shape = Enum.PartType.Cylinder, Size = V(0.3, 2, 2), Color = WHITE, Transparency = 0,
				CFrame = S * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2) })
			tween(ringA, 0.9, { Size = V(0.3, 70 * sc, 70 * sc), Transparency = 1 })
			local ringB = part({ Shape = Enum.PartType.Cylinder, Size = V(0.4, 2, 2), Color = toAura, Transparency = 0,
				CFrame = S * CFrame.new(0, 3.5 * sc, 0) * CFrame.Angles(0.35, 0, math.pi / 2) })
			tween(ringB, 1.1, { Size = V(0.4, 50 * sc, 50 * sc), Transparency = 1 })
			local orb = part({ Shape = Enum.PartType.Ball, Size = V(4, 4, 4) * sc, Color = WHITE, Transparency = 0.1,
				CFrame = S * CFrame.new(0, 3.5 * sc, 0) })
			tween(orb, 0.7, { Size = V(34, 34, 34) * sc, Transparency = 1 })
			-- daşlar səpələnir
			for _, rk in ipairs(rocks) do
				local p = rk.part
				local dir = (p.Position - feet)
				dir = V(dir.X, 0, dir.Z)
				dir = dir.Magnitude > 0.1 and dir.Unit or V(1, 0, 0)
				tween(p, 0.9, { CFrame = p.CFrame + dir * rnd(18, 30) + V(0, rnd(2, 8), 0), Transparency = 1 })
			end
		end
		if once("card", t >= T_CARD) then
			ui.cardFrom.Text = fighterName(d.from, d.variant) .. "  ➜"
			ui.cardName.Text = fighterName(d.to, d.variant):upper()
			ui.cardName.TextColor3 = WHITE
			ui.cardGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, toRarity),
				ColorSequenceKeypoint.new(0.5, WHITE),
				ColorSequenceKeypoint.new(1, toRarity),
			})
			ui.cardInfo.Text = "⬥ " .. tostring(toDef.rarity):upper() .. " ⬥   ⚔️ POWER x" .. tostring(EvolutionConfig.PowerBonus)
				.. "   💰 Ki x" .. tostring(EvolutionConfig.KiGrowth)
			ui.cardInfo.TextColor3 = toRarity
			ui.cardNew.Visible = d.isNew == true
			ui.card.Visible = true
			ui.cardScale.Scale = 0.5
			tween(ui.cardScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
			sound(SOUNDS.ping, 0.9, 0.9)
			showTitle(ui, "")
		end
		if once("outro", t >= T_END - 0.8) then
			tween(ui.barTop, 0.7, { Size = UDim2.fromScale(1, 0) })
			tween(ui.barBot, 0.7, { Size = UDim2.fromScale(1, 0) })
			for _, l in ipairs({ ui.cardTop, ui.cardFrom, ui.cardName, ui.cardInfo, ui.cardNew }) do
				tween(l, 0.6, { TextTransparency = 1 })
				tween(l.UIStroke, 0.6, { Transparency = 1 })
			end
		end

		-- davamlı -------------------------------------------------------------------
		local power = smooth(seg(t, T_CHARGE, T_PEAK)) * 0.6 + smooth(seg(t, T_PEAK, T_BURST)) * 0.4
		if swapped then power = 1 - smooth(seg(t, T_BURST, T_BURST + 1.6)) * 0.75 end
		shakeAmp = (swapped and (0.5 * (1 - smooth(seg(t, T_BURST, T_BURST + 0.8)))) or (power * power * 0.35))

		-- köhnə forma (+ partnyor)
		if not swapped and fromRig then
			local pose
			if t < T_CHARGE then
				pose = GUARD
			elseif t < T_PEAK then
				pose = lerpPose(GUARD, CHARGE, smooth(seg(t, T_CHARGE, T_CHARGE + 0.7)))
			else
				pose = lerpPose(CHARGE, SCREAM, smooth(seg(t, T_PEAK, T_PEAK + 0.45)))
			end
			local lift = 1.6 * sc * smooth(seg(t, T_OVER - 0.2, T_BURST))
			local tr = power * 0.12 * sc
			local cf = S * CFrame.new(rnd(-tr, tr), lift + rnd(-tr, tr) * 0.5, rnd(-tr, tr))
			poseRig(fromRig, pose, cf)
			lookRig(fromRig, smooth(seg(t, T_OVER, T_BURST - 0.15)), smooth(seg(t, 0.1, 0.8)))
			if partnerRig then
				local m = smooth(seg(t, T_PEAK + 0.4, T_BURST - 0.2))
				local pcf = S * CFrame.new(-7 * (1 - m), lift * m + rnd(-tr, tr) * 0.5, 0)
				poseRig(partnerRig, pose, pcf)
				lookRig(partnerRig, smooth(seg(t, T_PEAK + 0.4, T_OVER + 0.3)), smooth(seg(t, 0.1, 0.8)) * (1 - smooth(seg(t, T_BURST - 0.5, T_BURST - 0.1))))
			end
		end
		-- yeni forma
		if swapped and toRig then
			local land = smooth(seg(t, T_BURST, T_BURST + 1.3))
			local pose = lerpPose(SCREAM, HERO, smooth(seg(t, T_BURST + 0.3, T_BURST + 1.4)))
			local breathe = math.sin(t * 2.2) * 0.04
			pose.pel = pose.pel + V(0, breathe, 0)
			poseRig(toRig, pose, S * CFrame.new(0, 1.6 * sc * (1 - land), 0))
			lookRig(toRig, 1 - smooth(seg(t, T_BURST + 0.1, T_BURST + 1.6)), 1)
		end

		-- aura + işıq
		local auraSize = (swapped and (11 - 5 * smooth(seg(t, T_BURST, T_BURST + 2.5))) or (3 + 8 * power)) * sc
		auraSize *= 1 + math.sin(t * 22) * 0.04
		auraBall.Size = V(auraSize, auraSize, auraSize)
		local lift = swapped and 1.6 * sc * (1 - smooth(seg(t, T_BURST, T_BURST + 1.3))) or 1.6 * sc * smooth(seg(t, T_OVER - 0.2, T_BURST))
		auraBall.CFrame = S * CFrame.new(0, 3.2 * sc + lift, 0)
		local auraVis = swapped and (0.35 + 0.65 * smooth(seg(t, T_BURST + 1, T_END - 1))) or (1 - 0.75 * smooth(seg(t, T_CHARGE, T_CHARGE + 0.8)))
		auraBall.Transparency = math.clamp(auraVis, 0, 1)
		light.Brightness = (swapped and 4 * (1 - smooth(seg(t, T_BURST, T_END))) or power * 6)
		if t >= T_CHARGE and not swapped then
			local c = fromAura:Lerp(WHITE, smooth(seg(t, T_OVER, T_BURST)))
			auraBall.Color = c
		end

		-- şimşəklər
		local boltRate = swapped and (10 * (1 - smooth(seg(t, T_BURST, T_BURST + 2)))) or (t > T_CHARGE + 0.5 and (4 + 26 * power) or 0)
		if math.random() < boltRate * dt then
			local c = S.Position + V(0, (3.2 * sc) + lift, 0)
			local a = c + V(rnd(-1, 1), rnd(-1.5, 1.5), rnd(-1, 1)).Unit * rnd(1, 2) * sc
			local b = c + V(rnd(-1, 1), rnd(-1.5, 1.5), rnd(-1, 1)).Unit * rnd(3, 5.5) * sc
			bolt(a, b, math.random() < 0.5 and WHITE or (swapped and toAura or fromAura), rnd(0.08, 0.18))
		end

		-- daşlar
		if not rocksFree then
			for _, rk in ipairs(rocks) do
				local up = smooth(seg(t, T_CHARGE + rk.delay, T_CHARGE + rk.delay + 1.6))
				rk.a += rk.spd * dt * (0.5 + power)
				local h = -1.2 + (rk.h + 1.2) * up + math.sin(t * 3 + rk.a) * 0.25
				local pos = S * V(math.cos(rk.a) * rk.r, h, math.sin(rk.a) * rk.r)
				rk.part.CFrame = CFrame.new(pos) * CFrame.Angles(rk.spin.X * t, rk.spin.Y * t, rk.spin.Z * t)
			end
		end

		-- kamera ------------------------------------------------------------------------
		local pos, look
		if t < T_CHARGE then
			local a = smooth(seg(t, 0, T_CHARGE))
			pos = V(11, 5, -17):Lerp(V(6.5, 3.6, -12.5), a)
			look = V(0, 3.2, 0)
		elseif t < T_PEAK then
			local a = smooth(seg(t, T_CHARGE, T_PEAK))
			pos = V(-5.5, 1.0, -9.5):Lerp(V(-3.4, 1.3, -7.2), a)
			look = V(0, 4.2, 0)
		elseif t < T_BURST then
			local a = smooth(seg(t, T_PEAK, T_BURST))
			pos = V(0, 3.6, -9):Lerp(V(0, 4.2, -7), a)
			look = V(0, 4.3, 0) + V(0, lift / sc, 0)
		else
			local a = seg(t, T_BURST, T_END)
			local back = smooth(seg(t, T_BURST, T_BURST + 0.45))
			local ang = -0.8 + 1.2 * smooth(a)
			local r = 6 + 6.5 * back
			pos = V(math.sin(ang) * r, 1.4 + 1.0 * a, -math.cos(ang) * r)
			look = V(0, 3.9, 0)
		end
		local camCF = CFrame.lookAt(S * (pos * sc), S * (look * sc))
		if shakeAmp > 0 then
			camCF *= CFrame.Angles(rnd(-1, 1) * shakeAmp * 0.03, rnd(-1, 1) * shakeAmp * 0.03, rnd(-1, 1) * shakeAmp * 0.02)
		end
		cam.CFrame = camCF
		local fov = 60 - 10 * smooth(seg(t, T_CHARGE, T_BURST))
		if swapped then
			fov = 50 + 30 * (1 - smooth(seg(t, T_BURST, T_BURST + 0.7)))
		end
		cam.FieldOfView = fov

		-- öz personajını gizlət (kamera onun yanındadır)
		if char then
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA("BasePart") or p:IsA("Decal") then
					p.LocalTransparencyModifier = 1
				end
			end
		end
	end

	local ok, err = pcall(function()
		local t0 = os.clock()
		while not skip do
			local dt = RunService.RenderStepped:Wait()
			local t = os.clock() - t0
			if t >= T_END then break end
			update(t, dt)
			hideGuis()
			if cam.CameraType ~= Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Scriptable end
		end
	end)
	if not ok then warn("[EvolutionCutscene] " .. tostring(err)) end

	-- bərpa
	if rumble then rumble:Destroy() end
	if fx then fx:Destroy() end
	fx = nil
	ui.gui:Destroy()
	for _, g in ipairs(hiddenGuis) do
		if g.Parent then g.Enabled = true end
	end
	for _, ct in ipairs(coreTypes) do
		if coreWas[ct] then pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, true) end
	end
	if char then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") or p:IsA("Decal") then p.LocalTransparencyModifier = 0 end
		end
	end
	if hrp and hrp.Parent then hrp.Anchored = hrpWasAnchored == true end
	cam.FieldOfView = oldFov
	cam.CameraType = Enum.CameraType.Custom
	if hum and hum.Parent then cam.CameraSubject = hum end
end

local function pump()
	if playing then return end
	playing = true
	while #queue > 0 do
		local d = table.remove(queue, 1)
		local ok, err = pcall(play, d)
		if not ok then warn("[EvolutionCutscene] " .. tostring(err)) end
	end
	playing = false
end

local evoEvent = Remotes:WaitForChild("EvolutionDone", 60)
if evoEvent then
	evoEvent.OnClientEvent:Connect(function(d)
		if type(d) ~= "table" or type(d.from) ~= "string" or type(d.to) ~= "string" then return end
		table.insert(queue, d)
		task.spawn(pump)
	end)
end

-- Studio test: _G.KFF_EvoCutscene("Goku", "SuperSaiyanGoku")
_G.KFF_EvoCutscene = function(from: string, to: string, extra)
	local d = extra or {}
	d.from, d.to = from, to
	table.insert(queue, d)
	task.spawn(pump)
end
