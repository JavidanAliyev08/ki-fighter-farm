-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvoCinematicKit (yalnız client)
-- Özəl Evolution cutscene-ləri (GoldenFrieza, GokuSSJ, BeastGohan, MajinVegeta, UltraEgo...) üçün ortaq kinematik baza:
--   - Lighting / Sky / Atmosphere / CC / Bloom / DOF yadda saxlama və tam bərpa
--   - Letterbox, altyazı, başlıq, flash/tint, Evolution Complete kartı, SKIP düyməsi
--   - Təmiz FighterBuilder + FighterRig (ForceField aura kürələri, RarityRing, GodRing silinir)
--   - Şimşək (Bolt), şok dalğası (Shockwave), GameAudio inteqrasiyası
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local EvolutionConfig = require(Shared:WaitForChild("EvolutionConfig"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))

local Kit = {}

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local FONT = Enum.Font.FredokaOne

-- Riyazi köməkçilər -----------------------------------------------------------
function Kit.Clamp01(x: number): number return math.clamp(x, 0, 1) end
function Kit.Seg(t: number, a: number, b: number): number return math.clamp((t - a) / (b - a), 0, 1) end
function Kit.Smooth(x: number): number x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
function Kit.OutCubic(x: number): number x = math.clamp(x, 0, 1) return 1 - (1 - x) ^ 3 end
function Kit.Rnd(a: number, b: number): number return a + math.random() * (b - a) end
function Kit.Tween(o: Instance, dur: number, goal, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

-- Poza köməkçiləri ------------------------------------------------------------
Kit.Joints = Rig.Joints
function Kit.MakePose(t: { [string]: Vector3 })
	local p = Rig.RestPose()
	for k, v in pairs(t) do p[k] = v end
	return p
end
function Kit.LerpPose(a, b, k: number)
	local out = {}
	for _, f in ipairs(Rig.Fields) do out[f] = a[f]:Lerp(b[f], k) end
	return out
end

-- Hissə və VFX köməkçiləri ----------------------------------------------------
function Kit.NewPart(parent: Instance, props): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	props.ClassName = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do (p :: any)[k] = v end
	p.Parent = parent
	return p
end

function Kit.Bolt(parent: Instance, a: Vector3, b: Vector3, color: Color3, w: number, life: number?)
	local pts = { a }
	for i = 1, 4 do
		table.insert(pts, a:Lerp(b, i / 5) + V(Kit.Rnd(-1, 1), Kit.Rnd(-1, 1), Kit.Rnd(-1, 1)) * 0.8)
	end
	table.insert(pts, b)
	local d = life or Kit.Rnd(0.06, 0.13)
	for i = 1, #pts - 1 do
		local p0, p1 = pts[i], pts[i + 1]
		local s = Kit.NewPart(parent, {
			Size = V(w, w, math.max((p1 - p0).Magnitude, 0.1)),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			Color = color,
		})
		task.delay(d, function() if s.Parent then s:Destroy() end end)
	end
end

function Kit.Shockwave(parent: Instance, cf: CFrame, color: Color3, rEnd: number, dur: number, thickness: number?)
	local w = Kit.NewPart(parent, {
		Shape = Enum.PartType.Cylinder,
		Size = V(thickness or 0.35, 2.5, 2.5),
		CFrame = cf * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Transparency = 0.08,
	})
	Kit.Tween(w, dur, { Size = V(thickness or 0.35, rEnd, rEnd), Transparency = 1 })
	task.delay(dur + 0.1, function() if w.Parent then w:Destroy() end end)
	return w
end

-- Təmiz fighter modeli --------------------------------------------------------
local STRIP = { RarityRing = true, RarityGlow = true, Aura = true, AuraBall = true, AuraSphere = true, GodRing = true, GodRingOrb = true }
function Kit.BuildFighter(parent: Instance, id: string, d, cf: CFrame)
	local ok, m = pcall(FighterBuilder.Build, id, tonumber(d and d.level) or 60, cf, (d and d.variant) or "Normal",
		d and d.rank, d and d.zk, d and d.weapon, nil, d and d.trait)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	for _, x in ipairs(m:GetDescendants()) do
		if x:IsA("BillboardGui") or x:IsA("Script") or x:IsA("LocalScript")
			or x:IsA("ParticleEmitter") or x:IsA("PointLight") or x:IsA("Highlight") then
			x:Destroy()
		elseif x:IsA("BasePart") then
			if x.Material == Enum.Material.ForceField or STRIP[x.Name] or x.Name:sub(1, 7) == "GodRing" then
				x:Destroy()
			end
		end
	end
	m.Parent = parent
	local rig = { model = m, cap = Rig.Capture(m), extras = {}, looks = {}, head = nil :: BasePart?, irises = {} }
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
			if p.Name == "Head" then rig.head = p end
			if p.Name == "Iris" then table.insert(rig.irises, p) end
		end
	end
	return rig
end

function Kit.PoseRig(rig, pose, rootCF: CFrame)
	if not rig then return end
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
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end

function Kit.SetVisible(rig, vis: boolean)
	if not rig then return end
	for _, l in ipairs(rig.looks) do l.part.Transparency = vis and l.tr or 1 end
end

function Kit.GlowRig(rig, glow: number, color: Color3?)
	if not rig then return end
	local c = color or WHITE
	for _, l in ipairs(rig.looks) do
		l.part.Color = l.color:Lerp(c, glow)
		l.part.Material = glow > 0.65 and Enum.Material.Neon or l.mat
	end
end

function Kit.FighterName(id: string, variant: string?): string
	local ok, name = pcall(Config.DisplayName, id, variant)
	local f = Config.FighterById[id]
	return (ok and name) or (f and f.name) or tostring(id)
end

function Kit.PreloadMusic(key: string)
	task.spawn(function()
		local def = GameAudio.Lib.Music[key]
		if not def then return end
		local pre = Instance.new("AudioPlayer")
		pre.Asset = "rbxassetid://" .. def.id
		pcall(ContentProvider.PreloadAsync, ContentProvider, { pre })
		pre:Destroy()
	end)
end

-- İşıq / Səma / Atmosfer ------------------------------------------------------
local LIGHT_KEYS = {
	"ClockTime", "Brightness", "ExposureCompensation", "OutdoorAmbient", "Ambient",
	"ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
	"FogColor", "FogStart", "FogEnd",
}
local ATM_KEYS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }

local function setupLighting(preset)
	local saved = { light = {}, disabled = {}, oldSkies = {}, atmSaved = nil, ownAtm = false }
	for _, k in ipairs(LIGHT_KEYS) do
		local ok, v = pcall(function() return (Lighting :: any)[k] end)
		if ok then saved.light[k] = v end
	end
	for _, e in ipairs(Lighting:GetChildren()) do
		if (e:IsA("ColorCorrectionEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect")) and e.Enabled then
			e.Enabled = false
			table.insert(saved.disabled, e)
		elseif e:IsA("Sky") then
			e.Parent = nil
			table.insert(saved.oldSkies, e)
		end
	end
	local sky = Instance.new("Sky")
	sky.Name = "KFF_EvoSky"
	sky.CelestialBodiesShown = false
	sky.StarCount = preset.stars or 2500
	sky.SkyboxBk = "rbxassetid://159454299"
	sky.SkyboxDn = "rbxassetid://159454296"
	sky.SkyboxFt = "rbxassetid://159454293"
	sky.SkyboxLf = "rbxassetid://159454286"
	sky.SkyboxRt = "rbxassetid://159454300"
	sky.SkyboxUp = "rbxassetid://159454288"
	sky.Parent = Lighting
	saved.sky = sky

	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		saved.atmSaved = {}
		for _, k in ipairs(ATM_KEYS) do saved.atmSaved[k] = (atm :: any)[k] end
	else
		atm = Instance.new("Atmosphere")
		atm.Name = "KFF_EvoAtm"
		atm.Parent = Lighting
		saved.ownAtm = true
	end
	saved.atm = atm

	for k, v in pairs(preset.light or {}) do pcall(function() (Lighting :: any)[k] = v end) end
	for k, v in pairs(preset.atm or {}) do pcall(function() (atm :: any)[k] = v end) end

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KFF_EvoCC"
	cc.Brightness = (preset.cc and preset.cc.b) or -0.02
	cc.Contrast = (preset.cc and preset.cc.c) or 0.18
	cc.Saturation = (preset.cc and preset.cc.s) or 0.05
	cc.TintColor = (preset.cc and preset.cc.tint) or WHITE
	cc.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "KFF_EvoBloom"
	bloom.Intensity = (preset.bloom and preset.bloom.i) or 0.55
	bloom.Size = 24
	bloom.Threshold = (preset.bloom and preset.bloom.th) or 1.78
	bloom.Parent = Lighting

	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "KFF_EvoDOF"
	dof.FarIntensity = 0.25
	dof.NearIntensity = 0.04
	dof.FocusDistance = 16
	dof.InFocusRadius = 14
	dof.Parent = Lighting

	saved.cc, saved.bloom, saved.dof = cc, bloom, dof
	return saved
end

local function restoreLighting(saved)
	if not saved then return end
	if saved.sky then saved.sky:Destroy() end
	for _, s in ipairs(saved.oldSkies or {}) do s.Parent = Lighting end
	if saved.cc then saved.cc:Destroy() end
	if saved.bloom then saved.bloom:Destroy() end
	if saved.dof then saved.dof:Destroy() end
	if saved.ownAtm and saved.atm then
		saved.atm:Destroy()
	elseif saved.atm and saved.atmSaved then
		for k, v in pairs(saved.atmSaved) do pcall(function() (saved.atm :: any)[k] = v end) end
	end
	for k, v in pairs(saved.light) do pcall(function() (Lighting :: any)[k] = v end) end
	for _, e in ipairs(saved.disabled) do if e.Parent then e.Enabled = true end end
end

-- UI --------------------------------------------------------------------------
local function makeLabel(parent, text: string, size: UDim2, pos: UDim2, color: Color3?, z: number?)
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
	st.Thickness = 2.4
	st.Color = BLACK
	st.Parent = l
	return l
end

local function buildGui(player: Player, accent: Color3)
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
		f.BackgroundColor3 = BLACK
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, top and 0 or 1)
		f.Position = UDim2.fromScale(0, top and 0 or 1)
		f.Size = UDim2.fromScale(1, 0)
		f.ZIndex = 4
		f.Parent = g
		return f
	end
	ui.barTop, ui.barBot = bar(true), bar(false)

	ui.tint = Instance.new("Frame")
	ui.tint.Size = UDim2.fromScale(1, 1)
	ui.tint.BorderSizePixel = 0
	ui.tint.BackgroundTransparency = 1
	ui.tint.ZIndex = 2
	ui.tint.Parent = g

	ui.flash = Instance.new("Frame")
	ui.flash.Size = UDim2.fromScale(1, 1)
	ui.flash.BorderSizePixel = 0
	ui.flash.BackgroundColor3 = WHITE
	ui.flash.BackgroundTransparency = 1
	ui.flash.ZIndex = 12
	ui.flash.Parent = g

	-- Beast Gohan qırmızı şaquli xətt effekti üçün (digərlərində gizli)
	ui.redLine = Instance.new("Frame")
	ui.redLine.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.redLine.Position = UDim2.fromScale(0.5, 0.5)
	ui.redLine.Size = UDim2.fromScale(1, 0.008)
	ui.redLine.BackgroundColor3 = RGB(255, 35, 55)
	ui.redLine.BorderSizePixel = 0
	ui.redLine.Visible = false
	ui.redLine.ZIndex = 14
	ui.redLine.Parent = g

	ui.title = makeLabel(g, "", UDim2.new(0.68, 0, 0.055, 0), UDim2.new(0.16, 0, 0.025, 0), accent, 6)
	ui.title.TextTransparency, ui.title.UIStroke.Transparency = 1, 1

	ui.subSpeaker = makeLabel(g, "", UDim2.new(0.5, 0, 0.032, 0), UDim2.new(0.25, 0, 0.892, 0), accent, 9)
	ui.subText = makeLabel(g, "", UDim2.new(0.84, 0, 0.048, 0), UDim2.new(0.08, 0, 0.928, 0), WHITE, 9)
	ui.subSpeaker.TextTransparency, ui.subSpeaker.UIStroke.Transparency = 1, 1
	ui.subText.TextTransparency, ui.subText.UIStroke.Transparency = 1, 1

	local card = Instance.new("Frame")
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.fromScale(0.5, 0.86)
	card.Size = UDim2.fromScale(0.74, 0.27)
	card.ZIndex = 8
	card.Visible = false
	card.Parent = g
	ui.card = card
	ui.cardScale = Instance.new("UIScale"); ui.cardScale.Parent = card
	ui.cardTop = makeLabel(card, "✦ EVOLUTION COMPLETE ✦", UDim2.fromScale(1, 0.16), UDim2.fromScale(0, 0), accent, 8)
	ui.cardFrom = makeLabel(card, "", UDim2.fromScale(1, 0.14), UDim2.fromScale(0, 0.18), RGB(200, 205, 225), 8)
	ui.cardName = makeLabel(card, "", UDim2.fromScale(1, 0.36), UDim2.fromScale(0, 0.33), WHITE, 8)
	ui.cardGrad = Instance.new("UIGradient"); ui.cardGrad.Parent = ui.cardName
	ui.cardInfo = makeLabel(card, "", UDim2.fromScale(1, 0.15), UDim2.fromScale(0, 0.72), WHITE, 8)
	ui.cardNew = makeLabel(card, "★ NEW IN INDEX ★", UDim2.fromScale(0.4, 0.12), UDim2.fromScale(0.3, 0.89), RGB(120, 255, 160), 8)
	ui.cardNew.Visible = false

	ui.skip = Instance.new("TextButton")
	ui.skip.AnchorPoint = Vector2.new(1, 1)
	ui.skip.Position = UDim2.new(1, -24, 1, -24)
	ui.skip.Size = UDim2.fromOffset(120, 40)
	ui.skip.BackgroundColor3 = RGB(24, 28, 48)
	ui.skip.BackgroundTransparency = 0.25
	ui.skip.Font = FONT
	ui.skip.TextScaled = true
	ui.skip.Text = "SKIP ⏭"
	ui.skip.TextColor3 = WHITE
	ui.skip.ZIndex = 20
	ui.skip.Visible = false
	ui.skip.Parent = g
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = ui.skip
	local s = Instance.new("UIStroke"); s.Color = accent; s.Thickness = 2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = ui.skip
	local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 6); pad.Parent = ui.skip

	return ui
end

function Kit.SetSubtitle(ui, speaker: string, text: string, color: Color3?)
	if text == "" then
		Kit.Tween(ui.subSpeaker, 0.18, { TextTransparency = 1 })
		Kit.Tween(ui.subSpeaker.UIStroke, 0.18, { Transparency = 1 })
		Kit.Tween(ui.subText, 0.18, { TextTransparency = 1 })
		Kit.Tween(ui.subText.UIStroke, 0.18, { Transparency = 1 })
		return
	end
	ui.subSpeaker.Text = speaker
	if color then ui.subSpeaker.TextColor3 = color end
	ui.subText.Text = text
	ui.subText.TextColor3 = WHITE
	ui.subSpeaker.TextTransparency, ui.subSpeaker.UIStroke.Transparency = 0, 0
	ui.subText.TextTransparency, ui.subText.UIStroke.Transparency = 0, 0
end

function Kit.ShowTitle(ui, text: string, color: Color3?)
	ui.title.Text = text
	if color then ui.title.TextColor3 = color end
	if text == "" then
		Kit.Tween(ui.title, 0.25, { TextTransparency = 1 })
		Kit.Tween(ui.title.UIStroke, 0.25, { Transparency = 1 })
		return
	end
	ui.title.TextTransparency, ui.title.UIStroke.Transparency = 1, 1
	Kit.Tween(ui.title, 0.3, { TextTransparency = 0 })
	Kit.Tween(ui.title.UIStroke, 0.3, { Transparency = 0 })
end

function Kit.ShowCard(ui, d, accent: Color3, score)
	local toDef = Config.FighterById[d.to]
	if not toDef then return end
	local toRarity = (Config.RarityById[toDef.rarity] and Config.RarityById[toDef.rarity].color) or accent
	ui.cardFrom.Text = Kit.FighterName(d.from, d.variant) .. "  ➜"
	ui.cardName.Text = Kit.FighterName(d.to, d.variant):upper()
	ui.cardGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, accent),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(1, accent),
	})
	ui.cardInfo.Text = "⬥ " .. tostring(toDef.rarity):upper() .. " ⬥   ⚔️ POWER x" .. tostring(EvolutionConfig.PowerBonus)
		.. "   💰 Ki x" .. tostring(EvolutionConfig.KiGrowth)
	ui.cardInfo.TextColor3 = toRarity
	ui.cardNew.Visible = d.isNew == true
	ui.card.Visible = true
	ui.cardScale.Scale = 0.55
	Kit.Tween(ui.cardScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	if score then score:sfx("sparkle") end
	Kit.ShowTitle(ui, "")
end

function Kit.FadeOutro(ui)
	Kit.Tween(ui.barTop, 0.65, { Size = UDim2.fromScale(1, 0) })
	Kit.Tween(ui.barBot, 0.65, { Size = UDim2.fromScale(1, 0) })
	for _, l in ipairs({ ui.cardTop, ui.cardFrom, ui.cardName, ui.cardInfo, ui.cardNew }) do
		Kit.Tween(l, 0.55, { TextTransparency = 1 })
		Kit.Tween(l.UIStroke, 0.55, { Transparency = 1 })
	end
end

-- Cutscene icraçısı: bütün setup/loop/bərpa avtomatik idarə olunur
function Kit.Run(d, opts, fn: (env: any) -> ((number, number) -> ()))
	local player = Players.LocalPlayer
	local fromDef = Config.FighterById[d.from]
	local toDef = Config.FighterById[d.to]
	if not fromDef or not toDef then return end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera

	local fx = Instance.new("Folder")
	fx.Name = "EvoCutsceneFX"
	fx.Parent = workspace

	local ui = buildGui(player, opts.accent or WHITE)
	local light = setupLighting(opts.lighting or {})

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

	local function hideBodies(mod: number)
		for _, root in ipairs({ char or false, workspace:FindFirstChild("FollowSquad_Local") or false }) do
			for _, p in ipairs(root and root:GetDescendants() or {}) do
				if p:IsA("BasePart") or p:IsA("Decal") then p.LocalTransparencyModifier = mod end
			end
		end
	end

	local score = GameAudio.scene("Evolution")
	score.keep = opts.keepMusic or 8
	score:bind(fx)

	local skip = false
	ui.skip.Activated:Connect(function() skip = true end)

	local fired = {}
	local function once(name: string, cond: boolean): boolean
		if cond and not fired[name] then fired[name] = true return true end
		return false
	end

	local env = {
		d = d, fx = fx, ui = ui, light = light, score = score, cam = cam,
		once = once, origin = opts.origin or CFrame.new(0, 3200, 0),
		duration = opts.duration or 18.0,
	}

	local ok, err = pcall(function()
		local step = fn(env)
		Kit.Tween(ui.barTop, 0.55, { Size = UDim2.fromScale(1, 0.115) })
		Kit.Tween(ui.barBot, 0.55, { Size = UDim2.fromScale(1, 0.115) })
		local t0 = os.clock()
		while not skip do
			local dt = RunService.RenderStepped:Wait()
			local t = os.clock() - t0
			if t >= env.duration then break end
			if t >= 1.0 and not ui.skip.Visible then ui.skip.Visible = true end
			step(t, dt)
			hideBodies(1)
			hideGuis()
			if cam.CameraType ~= Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Scriptable end
		end
	end)
	if not ok then warn("[EvoCinematicKit] " .. tostring(err)) end

	GameAudio.setMusicVolume(1, 0.5)
	restoreLighting(light)
	if fx then fx:Destroy() end
	ui.gui:Destroy()
	for _, g in ipairs(hiddenGuis) do if g.Parent then g.Enabled = true end end
	for _, ct in ipairs(coreTypes) do
		if coreWas[ct] then pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, true) end
	end
	hideBodies(0)
	if hrp and hrp.Parent then hrp.Anchored = hrpWasAnchored == true end
	cam.FieldOfView = oldFov
	cam.CameraType = Enum.CameraType.Custom
	if hum and hum.Parent then cam.CameraSubject = hum end
end

return Kit
