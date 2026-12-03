-- LoadingCutscene (LocalScript, ReplicatedFirst)
-- Giriş yükləmə ekranı: mini "Gogeta vs Broly" döyüş səhnəsi (blok üslublu, tam kodla qurulur).
-- Səhnə xəritədən çox yuxarıda (CFG.Origin) yalnız bu client-də qurulur və sonda tam silinir.
-- Sağ altda SKIP. Səhnə bitəndə / keçiləndə başlıq ekranı oyun tam yüklənənə qədər gözləyir.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local ContextActionService = game:GetService("ContextActionService")

local CFG = {
	Title = "KI FIGHTER FARM",
	Subtitle = "The battle begins...",
	MusicId = 0, -- rbxassetid nömrəsi (0 = musiqi yoxdur)
	MusicVolume = 0.5,
	TitleHold = 1.6, -- başlıq ekranında ən az qalma müddəti (san)
	Origin = Vector3.new(0, 2500, 0),
}

ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
while not workspace.CurrentCamera do
	task.wait()
end
local function getCam()
	return workspace.CurrentCamera
end

local RGB = Color3.fromRGB
local V3 = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local NSK = NumberSequenceKeypoint.new
local CSK = ColorSequenceKeypoint.new
local IDENT = CFrame.identity
local O = CFG.Origin
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RENDER_NAME = "KFF_LoadingCutscene"

local function V(x: number, y: number, z: number): Vector3
	return O + V3(x, y, z)
end

local function new(cls: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(cls)
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function tweenGui(obj: Instance, props: { [string]: any }, dur: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(obj, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

---------------------------------------------------------------- GUI
local gui = new("ScreenGui", {
	Name = "KFF_LoadingCutscene",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 1000,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local BAR_H = 0.1
local barTop = new("Frame", { Size = UDim2.new(1, 0, BAR_H, 0), BackgroundColor3 = BLACK, BorderSizePixel = 0, ZIndex = 20 }, gui)
local barBot = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, BAR_H, 0),
	BackgroundColor3 = BLACK,
	BorderSizePixel = 0,
	ZIndex = 20,
}, gui)
local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 48 }, gui)
local fade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 50 }, gui)

-- Yükləmə zolağı (sol alt)
local load = new("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 28, 1 - BAR_H / 2, 0),
	Size = UDim2.new(0.3, 0, 0, 32),
	BackgroundTransparency = 1,
	ZIndex = 60,
}, gui)
local loadLbl = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "LOADING  0%",
	TextColor3 = RGB(235, 235, 245),
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 61,
}, load)
local track = new("Frame", {
	Position = UDim2.new(0, 0, 0, 24),
	Size = UDim2.new(1, 0, 0, 6),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.82,
	BorderSizePixel = 0,
	ZIndex = 61,
}, load)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 62 }, track)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
new("UIGradient", { Color = ColorSequence.new(RGB(70, 175, 255), RGB(110, 255, 120)) }, fill)

-- SKIP (sağ alt)
local skipBtn = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -28, 1 - BAR_H / 2, 0),
	Size = UDim2.new(0, 132, 0, 38),
	BackgroundColor3 = RGB(20, 20, 28),
	BackgroundTransparency = 0.25,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	Text = "SKIP  >>",
	TextColor3 = WHITE,
	TextSize = 17,
	ZIndex = 61,
	Visible = false,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, skipBtn)
new("UIStroke", { Color = WHITE, Transparency = 0.5, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, skipBtn)
skipBtn.MouseEnter:Connect(function()
	tweenGui(skipBtn, { BackgroundColor3 = RGB(70, 175, 255), BackgroundTransparency = 0 }, 0.15)
end)
skipBtn.MouseLeave:Connect(function()
	tweenGui(skipBtn, { BackgroundColor3 = RGB(20, 20, 28), BackgroundTransparency = 0.25 }, 0.15)
end)

-- Başlıq ekranı
local title = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 44, Visible = false }, gui)
new("UIGradient", {
	Color = ColorSequence.new({ CSK(0, RGB(25, 15, 45)), CSK(0.5, RGB(8, 6, 16)), CSK(1, RGB(10, 30, 45)) }),
	Rotation = 90,
}, title)
local tTxt = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.44),
	Size = UDim2.fromScale(0.78, 0.2),
	BackgroundTransparency = 1,
	Font = Enum.Font.FredokaOne,
	Text = CFG.Title,
	TextScaled = true,
	TextColor3 = WHITE,
	ZIndex = 46,
}, title)
local tGrad = new("UIGradient", {
	Color = ColorSequence.new({ CSK(0, RGB(255, 240, 120)), CSK(0.5, RGB(255, 170, 40)), CSK(1, RGB(255, 90, 30)) }),
	Rotation = 90,
}, tTxt)
new("UIStroke", { Thickness = 4, Color = RGB(60, 20, 0) }, tTxt)
local tScale = new("UIScale", {}, tTxt)
local tLine = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.56),
	Size = UDim2.new(0, 0, 0, 3),
	BackgroundColor3 = WHITE,
	BorderSizePixel = 0,
	ZIndex = 46,
}, title)
new("UIGradient", {
	Color = ColorSequence.new(RGB(70, 175, 255), RGB(110, 255, 120)),
	Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.5, 0), NSK(1, 1) }),
}, tLine)
local tSub = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.59),
	Size = UDim2.fromScale(0.6, 0.05),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = CFG.Subtitle,
	TextScaled = true,
	TextColor3 = RGB(210, 210, 230),
	TextTransparency = 1,
	ZIndex = 46,
}, title)

---------------------------------------------------------------- Oyunun öz GUI-ləri / idarəetmə / musiqi
local hiddenGuis = {}
local function hideGui(g: Instance)
	if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
		g.Enabled = false
		hiddenGuis[g] = true
	end
end
for _, g in playerGui:GetChildren() do
	hideGui(g)
end
local guiConn = playerGui.ChildAdded:Connect(hideGui)
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)

ContextActionService:BindActionAtPriority("KFF_LoadingBlock", function()
	return Enum.ContextActionResult.Sink
end, false, 3000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Thumbstick1, Enum.KeyCode.ButtonA)

-- Ehtiyat: skript xəta ilə dayansa belə 120 san sonra oyunçu qara ekranda qalmır
task.delay(120, function()
	if not gui.Parent then
		return
	end
	warn("[LoadingCutscene] məcburi bağlanma")
	pcall(RunService.UnbindFromRenderStep, RunService, RENDER_NAME)
	ContextActionService:UnbindAction("KFF_LoadingBlock")
	guiConn:Disconnect()
	for g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	local arena = workspace:FindFirstChild("KFF_LoadingArena")
	if arena then
		arena:Destroy()
	end
	local c = getCam()
	for _, n in { "KFF_LoadCC", "KFF_LoadBloom", "KFF_LoadBlur" } do
		local e = c:FindFirstChild(n)
		if e then
			e:Destroy()
		end
	end
	c.CameraType = Enum.CameraType.Custom
	c.FieldOfView = 70
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		c.CameraSubject = hum
	end
	gui:Destroy()
end)

local music
if CFG.MusicId > 0 then
	music = new("Sound", { SoundId = "rbxassetid://" .. CFG.MusicId, Volume = CFG.MusicVolume, Looped = true }, SoundService)
	music:Play()
end

---------------------------------------------------------------- Animasiya mühərriki
local Ease = {
	linear = function(a)
		return a
	end,
	inQuad = function(a)
		return a * a
	end,
	outQuad = function(a)
		return 1 - (1 - a) * (1 - a)
	end,
	outCubic = function(a)
		return 1 - (1 - a) ^ 3
	end,
	inOut = function(a)
		return a < 0.5 and 2 * a * a or 1 - (-2 * a + 2) ^ 2 / 2
	end,
	outExpo = function(a)
		return a >= 1 and 1 or 1 - 2 ^ (-10 * a)
	end,
}

local jobs = {}
local function run(dur: number, fn: (number) -> (), ease: ((number) -> number)?, done: (() -> ())?)
	local job = { t = 0, dur = math.max(dur, 1e-3), fn = fn, ease = ease or Ease.inOut, done = done, dead = false }
	table.insert(jobs, job)
	return job
end
local function cancel(job)
	if job then
		job.dead = true
	end
end
local function every(fn: (number) -> ())
	return run(math.huge, fn, Ease.linear)
end

local clock = 0
local shakeAmp, rumble = 0, 0
local function shake(a: number)
	shakeAmp = math.max(shakeAmp, a)
end

local function flashScreen(color: Color3, peak: number, dur: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - peak
	tweenGui(flash, { BackgroundTransparency = 1 }, dur)
end

---------------------------------------------------------------- Dünya (arena)
local worldActive = true
local world = new("Folder", { Name = "KFF_LoadingArena" }, workspace)
local rng = Random.new(20261118)

local function mk(props: { [string]: any }, cls: string?): any
	local p = Instance.new(cls or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CFrame = CFrame.new(O)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			(p :: any)[k] = v
		end
	end
	p.Parent = props.Parent or world
	return p
end

local camFx = {
	new("ColorCorrectionEffect", { Name = "KFF_LoadCC", Contrast = 0.18, Saturation = 0.12, Brightness = -0.02, TintColor = RGB(255, 222, 205) }, getCam()),
	new("BloomEffect", { Name = "KFF_LoadBloom", Intensity = 0.5, Size = 30, Threshold = 0.95 }, getCam()),
}
local blur = new("BlurEffect", { Name = "KFF_LoadBlur", Size = 0 }, getCam())
table.insert(camFx, blur)

do
	mk({ Name = "Ground", Size = V3(1400, 10, 1400), CFrame = CFrame.new(V(0, -5, 0)), Color = RGB(96, 78, 72), Material = Enum.Material.Slate, CastShadow = false })
	mk({
		Name = "Arena",
		Shape = Enum.PartType.Cylinder,
		Size = V3(0.2, 170, 170),
		CFrame = CFrame.new(V(0, 0, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color = RGB(122, 100, 88),
		Material = Enum.Material.Sand,
		CastShadow = false,
	})
	-- Uzaq qaya sütunları / mesalar
	for _ = 1, 46 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(150, 430)
		local h = rng:NextNumber(25, 150)
		local w = rng:NextNumber(14, 42)
		local col = RGB(100, 80, 70):Lerp(RGB(150, 110, 90), rng:NextNumber())
		local pos = V(math.cos(a) * r, h / 2 - 2, math.sin(a) * r)
		mk({
			Size = V3(w, h, w * rng:NextNumber(0.7, 1.3)),
			CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.06, 0.06), rng:NextNumber(0, math.pi), rng:NextNumber(-0.06, 0.06)),
			Color = col,
			Material = Enum.Material.Rock,
		})
		mk({
			Size = V3(w * 1.25, 4, w * 1.25),
			CFrame = CFrame.new(pos + V3(0, h / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			Color = col:Lerp(RGB(60, 50, 45), 0.3),
			Material = Enum.Material.Slate,
		})
	end
	-- Yaxın daşlar (döyüş xəttindən kənarda)
	for _ = 1, 70 do
		local x, z
		repeat
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(14, 120)
			x, z = math.cos(a) * r, math.sin(a) * r
		until not (math.abs(x) < 8 and math.abs(z) < 42)
		local s = rng:NextNumber(0.8, 4.5)
		mk({
			Size = V3(s * rng:NextNumber(0.8, 1.6), s, s * rng:NextNumber(0.8, 1.6)),
			CFrame = CFrame.new(V(x, s * 0.3, z)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)),
			Color = RGB(88, 72, 64):Lerp(RGB(130, 100, 85), rng:NextNumber()),
			Material = Enum.Material.Rock,
		})
	end
	-- Havada toz və qığılcım
	local field = mk({ Size = V3(160, 1, 160), CFrame = CFrame.new(V(0, 3, 0)), Transparency = 1 })
	new("ParticleEmitter", {
		Texture = SMOKE,
		Rate = 25,
		Lifetime = NumberRange.new(6, 10),
		Speed = NumberRange.new(0.5, 2),
		Size = NumberSequence.new(3, 7),
		Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.3, 0.85), NSK(1, 1) }),
		Color = ColorSequence.new(RGB(170, 140, 120)),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-20, 20),
	}, field)
	new("ParticleEmitter", {
		Texture = SPARK,
		Rate = 18,
		Lifetime = NumberRange.new(4, 7),
		Speed = NumberRange.new(1, 3),
		Size = NumberSequence.new(0.35, 0),
		LightEmission = 1,
		Color = ColorSequence.new(RGB(255, 190, 110)),
		Acceleration = V3(0, 1.5, 0),
	}, field)
end

---------------------------------------------------------------- Effektlər
local function shockwave(cf: CFrame, color: Color3, maxR: number, dur: number, thick: number?)
	local th = thick or 1
	local n = 22
	local segs = {}
	for i = 1, n do
		segs[i] = mk({ Size = V3(th, th * 0.35, 1), CFrame = cf, Color = color, Material = Enum.Material.Neon, CastShadow = false })
	end
	run(dur, function(a)
		local r = 1 + (maxR - 1) * a
		local len = 2 * math.pi * r / n * 1.08
		for i, p in segs do
			p.Size = V3(th * (1 - 0.5 * a), th * 0.35, len)
			p.CFrame = cf * CFrame.Angles(0, (i / n) * math.pi * 2, 0) * CFrame.new(r, 0, 0)
			p.Transparency = 0.1 + 0.9 * a
		end
	end, Ease.outCubic, function()
		for _, p in segs do
			p:Destroy()
		end
	end)
end

local function burst(pos: Vector3, color: Color3, maxS: number, dur: number)
	local outer = mk({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CFrame.new(pos), Color = color, Material = Enum.Material.Neon, Transparency = 0.1, CastShadow = false })
	local inner = mk({ Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CFrame.new(pos), Color = WHITE, Material = Enum.Material.Neon, CastShadow = false })
	local light = new("PointLight", { Color = color, Range = math.min(60, maxS * 2), Brightness = 8, Shadows = false }, outer)
	run(dur, function(a)
		local s = 1 + (maxS - 1) * a
		outer.Size = V3(s, s, s)
		outer.Transparency = 0.1 + 0.9 * a
		inner.Size = V3(s * 0.6, s * 0.6, s * 0.6)
		inner.Transparency = math.min(1, a * 1.3)
		light.Brightness = 8 * (1 - a)
	end, Ease.outExpo, function()
		outer:Destroy()
		inner:Destroy()
	end)
end

local function emitAt(pos: Vector3, count: number, props: { [string]: any })
	local p = mk({ Size = V3(1, 1, 1), CFrame = CFrame.new(pos), Transparency = 1 })
	local pe = new("ParticleEmitter", props, p)
	pe.Rate = 0
	pe:Emit(count)
	task.delay(3, function()
		p:Destroy()
	end)
end

local function dustBurst(pos: Vector3, count: number, size: number, speed: number)
	emitAt(pos, count, {
		Texture = SMOKE,
		Color = ColorSequence.new(RGB(175, 145, 125)),
		Size = NumberSequence.new(size * 0.4, size),
		Transparency = NumberSequence.new(0.35, 1),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(speed * 0.5, speed),
		SpreadAngle = Vector2.new(85, 85),
		Drag = 2.5,
		Acceleration = V3(0, -2, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
	})
end

local function sparkBurst(pos: Vector3, color: Color3, count: number)
	emitAt(pos, count, {
		Texture = SPARK,
		Color = ColorSequence.new(WHITE, color),
		LightEmission = 1,
		Size = NumberSequence.new(0.9, 0),
		Lifetime = NumberRange.new(0.2, 0.5),
		Speed = NumberRange.new(30, 60),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
	})
end

local function sparkStream(color: Color3)
	local p = mk({ Size = V3(1, 1, 1), Transparency = 1 })
	new("ParticleEmitter", {
		Texture = SPARK,
		Color = ColorSequence.new(WHITE, color),
		LightEmission = 1,
		Size = NumberSequence.new(1, 0),
		Lifetime = NumberRange.new(0.2, 0.45),
		Speed = NumberRange.new(25, 55),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Rate = 140,
	}, p)
	return p
end

local function debrisRise(center: Vector3, radius: number, count: number, height: number, dur: number)
	for _ = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(radius * 0.25, radius)
		local s = rng:NextNumber(0.5, 2.2)
		local start = center + V3(math.cos(a) * r, 0, math.sin(a) * r)
		local rot = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
		local spin = V3(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-2, 2))
		local h = rng:NextNumber(height * 0.4, height)
		local delayT = rng:NextNumber(0, 0.5)
		local total = dur + delayT
		local p = mk({
			Size = V3(s, s * rng:NextNumber(0.6, 1.2), s),
			CFrame = CFrame.new(start) * rot,
			Color = RGB(105, 85, 72):Lerp(RGB(140, 110, 90), rng:NextNumber()),
			Material = Enum.Material.Rock,
		})
		run(total, function(a2)
			local k = math.max(0, (a2 * total - delayT) / dur)
			local e = 1 - (1 - k) ^ 3
			p.CFrame = CFrame.new(start + V3(0, h * e, 0)) * rot * CFrame.Angles(spin.X * k * 3, spin.Y * k * 3, spin.Z * k * 3)
		end, Ease.linear)
	end
end

local function makeOrb(color: Color3, size: number)
	local outer = mk({ Shape = Enum.PartType.Ball, Size = V3(size, size, size), Color = color, Material = Enum.Material.Neon, Transparency = 0.15, CastShadow = false })
	local inner = mk({ Shape = Enum.PartType.Ball, Size = V3(size, size, size) * 0.6, Color = WHITE, Material = Enum.Material.Neon, CastShadow = false })
	new("PointLight", { Color = color, Range = 22, Brightness = 4, Shadows = false }, outer)
	return { outer = outer, inner = inner }
end
local function setOrb(orb, pos: Vector3, s: number)
	s = math.max(s, 0.05)
	orb.outer.CFrame = CFrame.new(pos)
	orb.outer.Size = V3(s, s, s)
	orb.inner.CFrame = CFrame.new(pos)
	orb.inner.Size = V3(s, s, s) * 0.6
end

local function makeBeam(color: Color3, width: number)
	local core = mk({ Shape = Enum.PartType.Cylinder, Size = V3(1, 1, 1), Color = WHITE:Lerp(color, 0.25), Material = Enum.Material.Neon, Transparency = 1, CastShadow = false })
	local glow = mk({ Shape = Enum.PartType.Cylinder, Size = V3(1, 1, 1), Color = color, Material = Enum.Material.Neon, Transparency = 1, CastShadow = false })
	return { core = core, glow = glow, width = width, hidden = false }
end
local function setBeam(b, from: Vector3, to: Vector3, pulse: number)
	local d = to - from
	local len = d.Magnitude
	if len < 0.1 or b.hidden then
		b.core.Transparency = 1
		b.glow.Transparency = 1
		return
	end
	local cf = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
	local w = b.width * pulse
	b.core.Size = V3(len, w * 0.55, w * 0.55)
	b.core.CFrame = cf
	b.core.Transparency = 0
	b.glow.Size = V3(len, w, w)
	b.glow.CFrame = cf
	b.glow.Transparency = 0.45
end

local function impact(pos: Vector3, color: Color3, power: number)
	burst(pos, color, 8 * power, 0.45)
	sparkBurst(pos, color, math.floor(30 * power))
	flashScreen(WHITE, 0.25 * power, 0.25)
	shake(0.7 * power)
end

local function blurPulse(size: number, dur: number)
	blur.Size = size
	tweenGui(blur, { Size = 0 }, dur)
end

---------------------------------------------------------------- Döyüşçülər (blok rig)
local JOINTS = {
	{ "Waist", "Root" },
	{ "Neck", "Waist" },
	{ "ShoulderR", "Waist" },
	{ "ShoulderL", "Waist" },
	{ "HipR", "Root" },
	{ "HipL", "Root" },
}

local R = CFrame.Angles
local POSES = {
	Idle = { ShoulderR = R(0, 0, 0.12), ShoulderL = R(0, 0, -0.12) },
	Hunch = { Waist = R(-0.35, 0, 0), Neck = R(-0.15, 0, 0), ShoulderR = R(0.35, 0, 0.2), ShoulderL = R(0.35, 0, -0.2), HipR = R(0.15, 0, 0.1), HipL = R(-0.1, 0, -0.1) },
	Roar = { Waist = R(0.3, 0, 0), Neck = R(0.5, 0, 0), ShoulderR = R(0.35, 0, 0.95), ShoulderL = R(0.35, 0, -0.95), HipR = R(0, 0, 0.28), HipL = R(0, 0, -0.28) },
	Stance = { Waist = R(0, 0.25, 0), ShoulderR = R(1.2, 0, -0.2), ShoulderL = R(1.45, 0, 0.25), HipR = R(-0.25, 0, 0.12), HipL = R(0.3, 0, -0.12) },
	Descend = { Neck = R(-0.15, 0, 0), ShoulderR = R(0.1, 0, 0.35), ShoulderL = R(0.1, 0, -0.35), HipR = R(0.25, 0, 0.06), HipL = R(-0.2, 0, -0.06) },
	Fly = { Waist = R(-0.25, 0, 0), ShoulderR = R(-0.5, 0, 0.3), ShoulderL = R(-0.5, 0, -0.3), HipR = R(-0.35, 0, 0.05), HipL = R(-0.6, 0, -0.05) },
	Punch = { Waist = R(0, 0.45, 0), ShoulderR = R(1.57, 0, -0.1), ShoulderL = R(1.1, 0, 0.35), HipR = R(-0.35, 0, 0.1), HipL = R(0.35, 0, -0.1) },
	PunchL = { Waist = R(0, -0.45, 0), ShoulderL = R(1.57, 0, 0.1), ShoulderR = R(1.1, 0, -0.35), HipL = R(-0.35, 0, -0.1), HipR = R(0.35, 0, 0.1) },
	Kick = { Waist = R(0.25, 0, 0), HipR = R(1.5, 0, 0), HipL = R(-0.1, 0, -0.1), ShoulderR = R(-0.3, 0, 0.6), ShoulderL = R(0.9, 0, -0.2) },
	Block = { Waist = R(-0.1, 0, 0), Neck = R(-0.2, 0, 0), ShoulderR = R(1.6, 0, -0.85), ShoulderL = R(1.75, 0, 0.85) },
	Hit = { Waist = R(0.55, 0, 0), Neck = R(0.5, 0, 0), ShoulderR = R(-0.6, 0, 0.7), ShoulderL = R(-0.4, 0, -0.8), HipR = R(0.5, 0, 0.1), HipL = R(-0.2, 0, -0.1) },
	ArmsUp = { Waist = R(0.2, 0, 0), Neck = R(0.25, 0, 0), ShoulderR = R(3.0, 0, -0.3), ShoulderL = R(3.0, 0, 0.3) },
	Smash = { Waist = R(-0.55, 0, 0), ShoulderR = R(1.1, 0, -0.3), ShoulderL = R(1.1, 0, 0.3), HipR = R(0.3, 0, 0), HipL = R(-0.3, 0, 0) },
	Charge = { Waist = R(0, -0.6, 0), ShoulderR = R(-0.55, 0, 0.15), ShoulderL = R(-0.35, 0, 0.75), HipR = R(0.25, 0, 0.35), HipL = R(-0.15, 0, -0.35) },
	Fire = { Waist = R(-0.1, 0, 0), ShoulderR = R(1.57, 0, -0.6), ShoulderL = R(1.57, 0, 0.6), HipR = R(0.3, 0, 0.35), HipL = R(-0.3, 0, -0.35) },
	Throw = { Waist = R(-0.2, 0, 0), ShoulderR = R(1.75, 0, -0.35), ShoulderL = R(1.75, 0, 0.35), HipR = R(0.3, 0, 0.2), HipL = R(-0.3, 0, -0.2) },
}

local function brolyHair()
	local t = { { V3(1.45, 0.5, 1.38), V3(0, 0.55, 0.06) } }
	for k = -3, 3 do
		local a = k * 0.33
		table.insert(t, { V3(0.55, 1.9 - math.abs(k) * 0.15, 0.55), V3(math.sin(a) * 0.65, 0.95 - math.abs(k) * 0.08, 0.3), R(0.6, 0, -a * 1.5) })
	end
	for k = -2, 2 do
		table.insert(t, { V3(0.55, 2.0, 0.5), V3(k * 0.28, 0.1, 0.72), R(2.55, 0, k * 0.25) })
	end
	for _, sx in { 1, -1 } do
		table.insert(t, { V3(0.45, 1.2, 0.45), V3(0.72 * sx, 0.25, 0.25), R(0.5, 0, -1.2 * sx) })
		table.insert(t, { V3(0.3, 0.7, 0.15), V3(0.3 * sx, 0.3, -0.65), R(-0.2, 0, 0.4 * sx) })
	end
	return t
end

local GOGETA = {
	name = "Gogeta",
	scale = 1,
	shoulderX = 1.45,
	torsoW = 2,
	torsoD = 1.05,
	armW = 0.9,
	skin = RGB(245, 205, 165),
	torso = RGB(28, 32, 58),
	arm = RGB(245, 205, 165),
	pants = RGB(236, 236, 242),
	belt = RGB(40, 95, 215),
	boots = RGB(30, 30, 38),
	wrist = RGB(240, 240, 245),
	eye = RGB(40, 170, 190),
	brow = RGB(30, 120, 200),
	hairColor = RGB(55, 185, 255),
	aura = RGB(70, 175, 255),
	hair = {
		{ V3(1.35, 0.45, 1.3), V3(0, 0.55, 0.06) },
		{ V3(0.5, 1.5, 0.5), V3(0, 1.05, 0.25), R(0.55, 0, 0) },
		{ V3(0.42, 1.3, 0.42), V3(0.42, 0.95, 0.25), R(0.45, 0, -0.4) },
		{ V3(0.42, 1.3, 0.42), V3(-0.42, 0.95, 0.25), R(0.45, 0, 0.4) },
		{ V3(0.36, 1.05, 0.36), V3(0.68, 0.55, 0.2), R(0.25, 0, -0.95) },
		{ V3(0.36, 1.05, 0.36), V3(-0.68, 0.55, 0.2), R(0.25, 0, 0.95) },
		{ V3(0.48, 1.35, 0.48), V3(0, 0.75, 0.68), R(1.05, 0, 0) },
		{ V3(0.16, 0.65, 0.12), V3(0.22, 0.12, -0.66), R(0, 0, 0.3) },
		{ V3(0.3, 0.55, 0.2), V3(0.62, 0.05, -0.1) },
		{ V3(0.3, 0.55, 0.2), V3(-0.62, 0.05, -0.1) },
	},
	extras = function(add)
		local ORANGE = RGB(245, 150, 40)
		for _, sx in { 1, -1 } do
			add("Waist", V3(0.16, 1.75, 0.06), CFrame.new(0.36 * sx, 1.05, -0.53), ORANGE)
			add("Waist", V3(0.9, 0.32, 1.12), CFrame.new(0.62 * sx, 1.92, 0), RGB(28, 32, 58))
		end
		add("Waist", V3(0.56, 0.75, 0.05), CFrame.new(0, 1.55, -0.535), RGB(245, 205, 165))
		add("Root", V3(0.5, 0.75, 0.08), CFrame.new(0.45, -0.25, -0.55), RGB(40, 95, 215))
	end,
}

local BROLY = {
	name = "Broly",
	scale = 1.3,
	shoulderX = 1.6,
	torsoW = 2.5,
	torsoD = 1.25,
	armW = 1.08,
	skin = RGB(222, 172, 130),
	torso = RGB(222, 172, 130),
	arm = RGB(222, 172, 130),
	pants = RGB(232, 226, 206),
	belt = RGB(205, 160, 60),
	boots = RGB(70, 58, 40),
	wrist = RGB(210, 165, 60),
	eye = WHITE,
	eyeNeon = true,
	brow = RGB(140, 230, 80),
	hairColor = RGB(150, 250, 90),
	aura = RGB(90, 255, 110),
	hair = brolyHair(),
	extras = function(add)
		local GOLD = RGB(215, 170, 60)
		local SHADE = RGB(185, 135, 100)
		local CLOTH = RGB(70, 105, 60)
		add("Neck", V3(1.55, 0.3, 1.45), CFrame.new(0, 0, 0), GOLD)
		add("Waist", V3(0.07, 0.65, 0.05), CFrame.new(0, 1.55, -0.63), SHADE)
		add("Waist", V3(1.5, 0.06, 0.05), CFrame.new(0, 1.2, -0.63), SHADE)
		add("Waist", V3(1.0, 0.06, 0.05), CFrame.new(0, 0.85, -0.63), SHADE)
		add("Waist", V3(1.0, 0.06, 0.05), CFrame.new(0, 0.55, -0.63), SHADE)
		add("Waist", V3(0.07, 0.6, 0.05), CFrame.new(0, 0.7, -0.63), SHADE)
		add("Root", V3(1.0, 1.0, 0.1), CFrame.new(0, -0.35, -0.58), CLOTH)
		add("Root", V3(1.0, 1.0, 0.1), CFrame.new(0, -0.35, 0.58), CLOTH)
	end,
}

local fighters = {}

local function buildFighter(def)
	local s = def.scale
	local f = {
		scale = s,
		root = CFrame.new(O),
		parts = {},
		major = {},
		pose = {},
		target = {},
		base = {},
		J = {},
		poseSpeed = 10,
		aura = 0,
		auraColor = def.aura,
		phase = rng:NextNumber(0, 6),
	}
	f.base.Waist = CFrame.new(0, 0.2 * s, 0)
	f.base.Neck = CFrame.new(0, 1.95 * s, 0)
	f.base.ShoulderR = CFrame.new(def.shoulderX * s, 1.75 * s, 0)
	f.base.ShoulderL = CFrame.new(-def.shoulderX * s, 1.75 * s, 0)
	f.base.HipR = CFrame.new(0.5 * s, 0, 0)
	f.base.HipL = CFrame.new(-0.5 * s, 0, 0)
	for _, jd in JOINTS do
		f.pose[jd[1]] = IDENT
	end

	local model = new("Model", { Name = def.name }, world)
	local function add(joint: string, size: Vector3, off: CFrame, color: Color3, props: { [string]: any }?, major: boolean?)
		local p = mk({ Size = size * s, Color = color, CastShadow = true, Parent = model })
		if props then
			for k, v in pairs(props) do
				(p :: any)[k] = v
			end
		end
		local rec = { p = p, j = joint, off = CFrame.new(off.Position * s) * off.Rotation }
		table.insert(f.parts, rec)
		if major then
			table.insert(f.major, rec)
		end
		return p
	end

	add("Root", V3(2, 0.6, 1.05), CFrame.new(0, 0.05, 0), def.pants, nil, true)
	add("Waist", V3(2.1, 0.4, 1.1), CFrame.new(0, 0.1, 0), def.belt)
	f.torso = add("Waist", V3(def.torsoW, 1.85, def.torsoD), CFrame.new(0, 1.05, 0), def.torso, nil, true)
	for _, side in { "R", "L" } do
		add("Hip" .. side, V3(0.95, 1.5, 1), CFrame.new(0, -0.75, 0), def.pants, nil, true)
		add("Hip" .. side, V3(1.02, 0.55, 1.2), CFrame.new(0, -1.72, -0.07), def.boots)
		add("Shoulder" .. side, V3(def.armW, 1.25, def.armW), CFrame.new(0, -0.45, 0), def.arm, nil, true)
		add("Shoulder" .. side, V3(def.armW * 1.04, 0.32, def.armW * 1.04), CFrame.new(0, -1.15, 0), def.wrist)
		add("Shoulder" .. side, V3(def.armW * 0.95, 0.5, def.armW * 0.95), CFrame.new(0, -1.5, 0), def.skin, nil, true)
	end
	add("Neck", V3(1.25, 1.25, 1.19), CFrame.new(0, 0.65, 0), def.skin, nil, true)
	local hc = V3(0, 0.65, 0)
	local function hp(size: Vector3, off: Vector3, color: Color3, rot: CFrame?, props: { [string]: any }?)
		return add("Neck", size, CFrame.new(hc + off) * (rot or IDENT), color, props)
	end
	for _, sx in { 1, -1 } do
		hp(V3(0.26, 0.14, 0.05), V3(0.27 * sx, 0.05, -0.6), def.eye, nil, def.eyeNeon and { Material = Enum.Material.Neon } or nil)
		hp(V3(0.34, 0.08, 0.06), V3(0.27 * sx, 0.22, -0.61), def.brow, R(0, 0, 0.3 * sx))
	end
	hp(V3(0.4, 0.07, 0.05), V3(0, -0.3, -0.6), RGB(70, 40, 40))
	for _, h in def.hair do
		hp(h[1], h[2], def.hairColor, h[3], { Material = Enum.Material.Neon })
	end
	def.extras(add)

	-- Aura: yumurta formalı parıltı + alov hissəcikləri + işıq + iz
	local egg = add("Root", V3(5.4, 8.6, 5.4), CFrame.new(0, 0.6, 0), def.aura, { Material = Enum.Material.Neon, Transparency = 1, CastShadow = false })
	f.egg, f.eggMesh = egg, new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, egg)
	local eggIn = add("Root", V3(4.2, 7, 4.2), CFrame.new(0, 0.6, 0), WHITE:Lerp(def.aura, 0.5), { Material = Enum.Material.Neon, Transparency = 1, CastShadow = false })
	f.eggIn = eggIn
	new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, eggIn)
	local vol = add("Root", V3(2.6, 5, 1.8), CFrame.new(0, 0.7, 0), def.aura, { Transparency = 1, CastShadow = false })
	f.flames = new("ParticleEmitter", {
		Texture = FIRE,
		Color = ColorSequence.new(def.aura:Lerp(WHITE, 0.5), def.aura),
		LightEmission = 1,
		LightInfluence = 0,
		Size = NumberSequence.new({ NSK(0, 1.8 * s), NSK(1, 0.3 * s) }),
		Transparency = NumberSequence.new({ NSK(0, 0.75), NSK(0.4, 0.65), NSK(1, 1) }),
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(8 * s, 13 * s),
		SpreadAngle = Vector2.new(22, 22),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = V3(0, 10, 0),
		Rate = 0,
	}, vol)
	f.sparks = new("ParticleEmitter", {
		Texture = SPARK,
		Color = ColorSequence.new(WHITE, def.aura),
		LightEmission = 1,
		Size = NumberSequence.new(0.5 * s, 0),
		Lifetime = NumberRange.new(0.15, 0.3),
		Speed = NumberRange.new(4, 8),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 0,
	}, vol)
	f.light = new("PointLight", { Color = def.aura, Range = 18 * s, Brightness = 0, Shadows = false }, f.torso)
	local a0 = new("Attachment", { Position = V3(0, 0.9 * s, 0) }, f.torso)
	local a1 = new("Attachment", { Position = V3(0, -0.9 * s, 0) }, f.torso)
	f.trail = new("Trail", {
		Attachment0 = a0,
		Attachment1 = a1,
		Color = ColorSequence.new(def.aura),
		LightEmission = 1,
		Lifetime = 0.22,
		Transparency = NumberSequence.new(0.35, 1),
		FaceCamera = true,
		Enabled = false,
	}, f.torso)

	table.insert(fighters, f)
	return f
end

local G = buildFighter(GOGETA)
local B = buildFighter(BROLY)

local bulkParts, bulkCF = {}, {}
local function updateFighters(dt: number)
	local n = 0
	for _, f in fighters do
		local alpha = 1 - math.exp(-f.poseSpeed * dt)
		for name, cur in f.pose do
			f.pose[name] = cur:Lerp(f.target[name] or IDENT, alpha)
		end
		local J = f.J
		J.Root = f.root * CFrame.new(0, math.sin(clock * 2.4 + f.phase) * 0.07 * f.scale, 0)
		for _, jd in JOINTS do
			J[jd[1]] = J[jd[2]] * f.base[jd[1]] * f.pose[jd[1]]
		end
		for _, rec in f.parts do
			n += 1
			bulkParts[n] = rec.p
			bulkCF[n] = J[rec.j] * rec.off
		end
		local lv = f.aura
		f.egg.Transparency = 1 - 0.12 * lv
		f.eggIn.Transparency = 1 - 0.05 * lv
		local k = (0.75 + 0.25 * lv) * (1 + 0.05 * math.sin(clock * 21 + f.phase))
		f.eggMesh.Scale = V3(k, k * (1 + 0.04 * math.sin(clock * 13)), k)
		f.flames.Rate = 50 * lv
		f.sparks.Rate = lv > 0.7 and 25 or 0
		f.light.Brightness = 5 * lv
	end
	workspace:BulkMoveTo(bulkParts, bulkCF, Enum.BulkMoveMode.FireCFrameChanged)
end
updateFighters(0)

local function setPose(f, name: string, speed: number?)
	f.target = POSES[name] or {}
	f.poseSpeed = speed or 10
end
local function snapPose(f, name: string)
	setPose(f, name)
	for j in f.pose do
		f.pose[j] = f.target[j] or IDENT
	end
end
local function setRoot(f, cf: CFrame)
	cancel(f.moveJob)
	f.root = cf
	f.trail:Clear()
end
local function moveRoot(f, cf: CFrame, dur: number, ease)
	cancel(f.moveJob)
	local from = f.root
	f.moveJob = run(dur, function(a)
		f.root = from:Lerp(cf, a)
	end, ease)
end
local function setAura(f, level: number, dur: number)
	cancel(f.auraJob)
	if dur <= 0 then
		f.aura = level
		return
	end
	local from = f.aura
	f.auraJob = run(dur, function(a)
		f.aura = from + (level - from) * a
	end, Ease.outQuad)
end
local function groundCF(f, x: number, z: number, tx: number, tz: number): CFrame
	local y = 2 * f.scale
	return CFrame.lookAt(V(x, y, z), V(tx, y, tz))
end
local function handPos(f, side: string): Vector3
	return (f.J["Shoulder" .. side] * CFrame.new(0, -1.6 * f.scale, 0)).Position
end
local function torsoPos(f): Vector3
	return (f.J.Waist * CFrame.new(0, 1.05 * f.scale, 0)).Position
end
local function afterimage(f)
	local ghosts = {}
	for _, rec in f.major do
		table.insert(ghosts, mk({ Size = rec.p.Size, CFrame = rec.p.CFrame, Color = f.auraColor, Material = Enum.Material.Neon, Transparency = 0.45, CastShadow = false }))
	end
	run(0.4, function(a)
		for _, g in ghosts do
			g.Transparency = 0.45 + 0.55 * a
		end
	end, Ease.linear, function()
		for _, g in ghosts do
			g:Destroy()
		end
	end)
end

---------------------------------------------------------------- Kamera
local cam = { cf = CFrame.lookAt(V(0, 20, -60), O), fov = 60, follow = nil, job = nil }
local function camMove(p0: Vector3, l0: Vector3, p1: Vector3, l1: Vector3, dur: number, ease, fov: number?)
	cancel(cam.job)
	cam.follow = nil
	if fov then
		cam.fov = fov
	end
	cam.cf = CFrame.lookAt(p0, l0)
	cam.job = run(dur, function(a)
		cam.cf = CFrame.lookAt(p0:Lerp(p1, a), l0:Lerp(l1, a))
	end, ease)
end
local function camFollow(fn: () -> CFrame)
	cancel(cam.job)
	cam.follow = fn
end
local function camOrbit(center: Vector3, radius: number, height: number, a0: number, a1: number, dur: number, fov: number?)
	cancel(cam.job)
	cam.follow = nil
	if fov then
		cam.fov = fov
	end
	cam.job = run(dur, function(a)
		local ang = a0 + (a1 - a0) * a
		cam.cf = CFrame.lookAt(center + V3(math.cos(ang) * radius, height, math.sin(ang) * radius), center)
	end, Ease.linear)
end

---------------------------------------------------------------- GUI ardıcıllıqları
local function showTitle()
	title.Visible = true
	tScale.Scale = 1.35
	tweenGui(tScale, { Scale = 1 }, 0.7, Enum.EasingStyle.Back)
	tweenGui(tLine, { Size = UDim2.new(0.5, 0, 0, 3) }, 0.8, Enum.EasingStyle.Quint)
	tweenGui(tSub, { TextTransparency = 0 }, 0.8)
end

---------------------------------------------------------------- Bitiş / bərpa
local ended = false
local stepFailed = false
local timelineThread: thread? = nil
local progressShown = 0

local function destroyWorld()
	if not worldActive then
		return
	end
	worldActive = false
	jobs = {}
	shakeAmp, rumble = 0, 0
	world:Destroy()
	for _, e in camFx do
		e:Destroy()
	end
end

local function restoreGame()
	ContextActionService:UnbindAction("KFF_LoadingBlock")
	guiConn:Disconnect()
	for g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	local c = getCam()
	c.CameraType = Enum.CameraType.Custom
	c.FieldOfView = 70
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		c.CameraSubject = hum
	end
	if music then
		local m = music
		tweenGui(m, { Volume = 0 }, 1.5)
		task.delay(1.6, function()
			m:Destroy()
		end)
	end
end

local function endCutscene(skipped: boolean)
	if ended then
		return
	end
	ended = true
	if timelineThread and coroutine.status(timelineThread) == "suspended" then
		task.cancel(timelineThread)
	end
	skipBtn.Visible = false
	if skipped then
		tweenGui(fade, { BackgroundTransparency = 0 }, 0.3)
		task.wait(0.32)
	end
	destroyWorld()
	showTitle()
	tweenGui(fade, { BackgroundTransparency = 1 }, 0.5)
	tweenGui(flash, { BackgroundTransparency = 1 }, 1.0)
	local shownAt = os.clock()
	while not game:IsLoaded() do
		task.wait(0.1)
	end
	local barWait = os.clock()
	while progressShown < 1 and os.clock() - barWait < 3 do
		task.wait(0.05)
	end
	local remain = CFG.TitleHold - (os.clock() - shownAt)
	if remain > 0 then
		task.wait(remain)
	end
	tweenGui(fade, { BackgroundTransparency = 0 }, 0.45)
	task.wait(0.5)
	title.Visible = false
	barTop.Visible = false
	barBot.Visible = false
	load.Visible = false
	restoreGame()
	tweenGui(fade, { BackgroundTransparency = 1 }, 0.8)
	task.wait(0.85)
	RunService:UnbindFromRenderStep(RENDER_NAME)
	gui:Destroy()
end

skipBtn.Activated:Connect(function()
	endCutscene(true)
end)

---------------------------------------------------------------- Səhnə ssenarisi (~28 san)
local GZ, BZ = -26, 26

local function timeline()
	G.root = CFrame.lookAt(V(0, 80, GZ), V(0, 80, BZ))
	B.root = groundCF(B, 0, BZ, 0, GZ)
	snapPose(G, "Descend")
	snapPose(B, "Hunch")
	setAura(B, 0.2, 0)

	-- 1) Ümumi plan: səhra, Broly gözləyir
	camMove(V(75, 28, -85), V(0, 6, BZ), V(28, 9, -18), V(0, 6, BZ), 4.4, Ease.inOut, 60)
	tweenGui(fade, { BackgroundTransparency = 1 }, 1.2)
	task.wait(3.6)

	-- 2) Broly nərə çəkir
	camMove(V(-7, 2.2, BZ - 12), V(0, 5.5, BZ), V(-5, 1.6, BZ - 8.5), V(0, 6.5, BZ), 3.2, Ease.outQuad, 60)
	task.wait(0.6)
	setPose(B, "Roar", 7)
	setAura(B, 1, 0.35)
	shake(1.2)
	rumble = 0.25
	shockwave(CFrame.new(V(0, 0.4, BZ)), B.auraColor, 55, 1.3, 1.6)
	burst(torsoPos(B), B.auraColor, 22, 0.7)
	flashScreen(B.auraColor, 0.35, 0.5)
	dustBurst(V(0, 0.5, BZ), 40, 8, 30)
	debrisRise(V(0, 0, BZ), 26, 26, 14, 2.4)
	task.wait(2.6)
	rumble = 0

	-- 3) Gogeta göydən enir
	setPose(B, "Stance", 6)
	setAura(B, 0.55, 0.6)
	setAura(G, 1, 0)
	G.trail.Enabled = true
	moveRoot(G, groundCF(G, 0, GZ, 0, BZ), 2.1, Ease.outCubic)
	cam.fov = 60
	camFollow(function()
		return CFrame.lookAt(V(13, 2.5, GZ - 15), torsoPos(G) + V3(0, 1, 0))
	end)
	task.wait(2.1)
	G.trail.Enabled = false
	setPose(G, "Stance", 9)
	shockwave(CFrame.new(V(0, 0.4, GZ)), G.auraColor, 40, 1.0, 1.2)
	dustBurst(V(0, 0.5, GZ), 35, 7, 26)
	shake(0.9)
	setAura(G, 0.55, 0.5)
	task.wait(0.5)

	-- 5) Yumruq-yumruğa toqquşma
	setPose(G, "Fly", 14)
	setPose(B, "Fly", 14)
	setAura(G, 1, 0.2)
	setAura(B, 1, 0.2)
	G.trail.Enabled = true
	B.trail.Enabled = true
	camMove(V(-24, 4.5, -10), V(0, 5, -2), V(-20, 5, -4), V(0, 5.5, 0), 0.55, Ease.linear, 60)
	moveRoot(G, CFrame.lookAt(V(0, 3.4, -2.1), V(0, 3.4, 10)), 0.5, Ease.inQuad)
	moveRoot(B, CFrame.lookAt(V(0, 2.9, 3.2), V(0, 2.9, -10)), 0.5, Ease.inQuad)
	task.wait(0.28)
	setPose(G, "Punch", 22)
	setPose(B, "PunchL", 22)
	task.wait(0.22)
	local mid = V(-1.6, 5.4, 0.15)
	impact(mid, WHITE, 1.6)
	shockwave(CFrame.new(mid) * CFrame.Angles(math.pi / 2, 0, 0), WHITE, 45, 0.9, 1.2)
	shockwave(CFrame.new(V(0, 0.3, 0)), RGB(255, 230, 180), 60, 1.4, 1.4)
	dustBurst(V(0, 0.5, 0), 50, 10, 40)
	blurPulse(14, 0.6)
	local clashSparks = sparkStream(RGB(255, 240, 200))
	clashSparks.CFrame = CFrame.new(mid)
	G.trail.Enabled = false
	B.trail.Enabled = false
	camOrbit(mid, 15, 2, math.pi + 0.75, math.pi - 0.75, 1.5, 62)
	rumble = 0.2
	task.wait(1.5)
	clashSparks:Destroy()
	rumble = 0

	-- 6) Havada sürətli zərbələr (teleport + kəsik kadrlar)
	local combos = {
		{ "Punch", "Block", G },
		{ "Block", "PunchL", B },
		{ "Kick", "Hit", G },
		{ "Hit", "Smash", B },
		{ "Punch", "Hit", G },
		{ "Kick", "Block", G },
	}
	for i, cmb in combos do
		local c = V(rng:NextNumber(-20, 20), rng:NextNumber(9, 22), rng:NextNumber(-16, 16))
		local ang = rng:NextNumber(0, math.pi * 2)
		local dir = V3(math.cos(ang), 0, math.sin(ang))
		afterimage(G)
		afterimage(B)
		setRoot(G, CFrame.lookAt(c - dir * 2.3, c + dir * 10))
		local bc = c + dir * 3.1 - V3(0, 0.45, 0)
		setRoot(B, CFrame.lookAt(bc, bc - dir * 10))
		setPose(G, cmb[1], 26)
		setPose(B, cmb[2], 26)
		local attacker = cmb[3]
		local hitPos = c + dir * 0.4 + V3(0, 1.9, 0)
		local perp = dir:Cross(Vector3.yAxis)
		local side = (i % 2 == 0) and 1 or -1
		local cp = hitPos + perp * side * 15 + V3(0, 2.5, 0) - dir * 2
		camMove(cp, hitPos, cp - perp * side * 2.5, hitPos, 0.4, Ease.outQuad, 64)
		task.wait(0.06)
		impact(hitPos, attacker.auraColor, 0.9)
		shockwave(CFrame.lookAt(hitPos, hitPos + dir) * CFrame.Angles(math.pi / 2, 0, 0), attacker.auraColor, 14, 0.4, 0.5)
		local victim = attacker == G and B or G
		local push = attacker == G and dir or -dir
		moveRoot(victim, victim.root + push * 1.8, 0.3, Ease.outQuad)
		task.wait(0.3)
	end

	-- 7) Broly Gogeta-nı yerə çırpır
	local gz = -20
	local c = V(0, 20, -6)
	afterimage(G)
	afterimage(B)
	setRoot(G, CFrame.lookAt(c, c + V3(0, 0, 10)))
	setRoot(B, CFrame.lookAt(c + V3(0, 4.2, 3.4), c + V3(0, 4.2, -10)))
	setPose(B, "ArmsUp", 30)
	setPose(G, "Block", 30)
	camMove(V(-24, 14, -26), c + V3(0, 2, 0), V(-20, 13, -22), c + V3(0, 2, 0), 0.6, Ease.outQuad, 58)
	task.wait(0.4)
	setPose(B, "Smash", 28)
	task.wait(0.1)
	impact(c + V3(0, 3, 0.8), B.auraColor, 1.3)
	setPose(G, "Hit", 20)
	G.trail.Enabled = true
	moveRoot(G, groundCF(G, 0, gz, 0, BZ), 0.45, Ease.inQuad)
	camFollow(function()
		return CFrame.lookAt(V(-20, 9, -14), G.root.Position)
	end)
	task.wait(0.45)
	G.trail.Enabled = false
	local cp = V(0, 0.3, gz)
	mk({ Shape = Enum.PartType.Cylinder, Size = V3(0.3, 16, 16), CFrame = CFrame.new(V(0, 0.05, gz)) * CFrame.Angles(0, 0, math.pi / 2), Color = RGB(60, 48, 42), Material = Enum.Material.Slate, CastShadow = false })
	shockwave(CFrame.new(cp), RGB(255, 200, 140), 45, 1.1, 1.6)
	dustBurst(cp, 60, 12, 42)
	debrisRise(V(0, 0, gz), 18, 18, 9, 1.6)
	shake(1.6)
	flashScreen(RGB(255, 220, 180), 0.3, 0.4)
	setPose(G, "Hunch", 10)
	moveRoot(B, groundCF(B, 0, BZ, 0, gz), 1.3, Ease.inOut)
	setPose(B, "Stance", 6)
	task.wait(1.1)

	-- 8) Enerji toplama
	setPose(G, "Charge", 7)
	setAura(G, 1, 0.4)
	setPose(B, "ArmsUp", 7)
	setAura(B, 1, 0.4)
	local gOrb = makeOrb(RGB(110, 205, 255), 0.2)
	local bOrb = makeOrb(RGB(120, 255, 130), 0.2)
	local orbSt = { g = 0.2, b = 0.2, bLift = 1, bFwd = 0 }
	local bOrbPos = torsoPos(B)
	every(function()
		setOrb(gOrb, (handPos(G, "R") + handPos(G, "L")) * 0.5, orbSt.g * (1 + 0.1 * math.sin(clock * 31)))
		local bh = (handPos(B, "R") + handPos(B, "L")) * 0.5
		bOrbPos = bh + Vector3.yAxis * (orbSt.bLift * orbSt.b * 0.5) + B.root.LookVector * orbSt.bFwd
		setOrb(bOrb, bOrbPos, orbSt.b * (1 + 0.08 * math.sin(clock * 27)))
	end)
	run(2.3, function(a)
		orbSt.g = 0.2 + 2.0 * a
		orbSt.b = 0.2 + 4.2 * a
	end, Ease.outQuad)
	rumble = 0.18
	debrisRise(V(0, 0, gz), 20, 16, 10, 2.5)
	camMove(V(-4.5, 4.2, gz - 7.5), V(0, 5, BZ), V(-3.5, 4, gz - 6), V(0, 5, BZ), 1.3, Ease.outQuad, 58)
	task.wait(1.3)
	camMove(V(5, 3, BZ - 11), V(0, 7.5, BZ), V(4, 2.5, BZ - 9), V(0, 8.5, BZ), 1.0, Ease.outQuad, 60)
	task.wait(1.0)

	-- 9) Şüa toqquşması
	setPose(G, "Fire", 18)
	setPose(B, "Throw", 18)
	orbSt.bLift, orbSt.bFwd = 0, 1.5
	run(0.3, function(a)
		orbSt.g = 2.2 - 0.5 * a
		orbSt.b = 4.4 - 1.6 * a
	end, Ease.outQuad)
	task.wait(0.12)
	local gBeam = makeBeam(RGB(90, 190, 255), 2.2)
	local bBeam = makeBeam(RGB(110, 255, 120), 2.8)
	local clash = makeOrb(RGB(235, 255, 255), 0.1)
	local stream = sparkStream(RGB(255, 255, 220))
	local st = { gExt = 0, bExt = 0, meetZ = 3, clashSize = 0 }
	every(function()
		local gFrom = (handPos(G, "R") + handPos(G, "L")) * 0.5 + G.root.LookVector * 0.6
		local meet = V(0, 4.6 + math.sin(clock * 25) * 0.15, st.meetZ)
		setBeam(gBeam, gFrom, gFrom:Lerp(meet, st.gExt), 1 + 0.12 * math.sin(clock * 40))
		setBeam(bBeam, bOrbPos, bOrbPos:Lerp(meet, st.bExt), 1 + 0.12 * math.sin(clock * 37 + 1))
		setOrb(clash, meet, st.clashSize * (1 + 0.18 * math.sin(clock * 33)))
		stream.CFrame = CFrame.new(meet)
	end)
	run(0.35, function(a)
		st.gExt = a
		st.bExt = a
	end, Ease.inQuad)
	camMove(V(-36, 8, -8), V(0, 5, 2), V(-32, 7, -2), V(0, 5, 0), 2.2, Ease.linear, 58)
	task.wait(0.35)
	st.clashSize = 7
	impact(V(0, 4.6, 3), WHITE, 1.8)
	shockwave(CFrame.new(V(0, 4.6, 3)) * CFrame.Angles(math.pi / 2, 0, 0), RGB(255, 255, 230), 50, 1.0, 1.4)
	shockwave(CFrame.new(V(0, 0.4, 3)), RGB(255, 240, 200), 70, 1.4, 1.6)
	dustBurst(V(0, 0.5, 3), 60, 12, 45)
	rumble = 0.45
	-- Broly üstün gəlir
	run(1.1, function(a)
		st.meetZ = 3 + (-10 - 3) * a
	end, Ease.inOut)
	task.wait(1.1)
	-- Gogeta gücünü artırır
	camMove(V(5, 3.6, gz + 6.5), V(0, 4.6, gz), V(4.2, 3.6, gz + 5.5), V(0, 4.6, gz), 0.8, Ease.outQuad, 48)
	run(0.8, function(a)
		st.meetZ = -10 + math.sin(a * 30) * 0.6
	end, Ease.linear)
	task.wait(0.25)
	burst(torsoPos(G), G.auraColor, 16, 0.6)
	flashScreen(G.auraColor, 0.45, 0.4)
	shake(1.2)
	gBeam.width = 3.6
	shockwave(CFrame.new(V(0, 0.4, gz)), G.auraColor, 40, 0.9, 1.2)
	task.wait(0.55)
	-- Geri itir
	camMove(V(-7, 6.5, gz - 10), V(0, 5, BZ), V(-5, 6, gz - 7), V(0, 5, BZ), 1.6, Ease.outQuad, 62)
	run(0.9, function(a)
		st.meetZ = -10 + 22 * a
	end, Ease.inQuad)
	task.wait(0.9)
	-- Son itələmə
	bBeam.hidden = true
	setPose(B, "Hit", 14)
	run(0.35, function(a)
		st.meetZ = 12 + (BZ - 12) * a
	end, Ease.linear)
	task.wait(0.35)
	-- Partlayış
	rumble = 0
	burst(torsoPos(B), RGB(200, 245, 255), 120, 1.4)
	shockwave(CFrame.new(V(0, 0.5, BZ)), RGB(255, 245, 220), 140, 1.6, 3)
	dustBurst(V(0, 1, BZ), 80, 20, 70)
	shake(3)
	flash.BackgroundColor3 = WHITE
	tweenGui(flash, { BackgroundTransparency = 0 }, 0.35)
	task.wait(0.9)
end

---------------------------------------------------------------- Kadr döngüsü
local function updateProgress(dt: number)
	local target = game:IsLoaded() and 1 or math.min(0.9, clock / 14)
	progressShown += (target - progressShown) * math.min(1, dt * 4)
	if target >= 1 and progressShown > 0.995 then
		progressShown = 1
	end
	fill.Size = UDim2.fromScale(progressShown, 1)
	loadLbl.Text = progressShown >= 1 and "READY!" or ("LOADING  " .. math.floor(progressShown * 100) .. "%")
end

local function step(dt: number)
	clock += dt
	if worldActive and not stepFailed then
		local list = jobs
		for i = #list, 1, -1 do
			local job = list[i]
			if job.dead then
				table.remove(list, i)
			else
				job.t += dt
				local a = math.clamp(job.t / job.dur, 0, 1)
				job.fn(job.ease(a))
				if a >= 1 then
					table.remove(list, i)
					job.dead = true
					if job.done then
						job.done()
					end
				end
			end
		end
		if cam.follow then
			cam.cf = cam.follow()
		end
		updateFighters(dt)

		local c = getCam()
		c.CameraType = Enum.CameraType.Scriptable
		shakeAmp *= math.exp(-dt * 5)
		local amp = math.max(shakeAmp, rumble)
		local off = IDENT
		if amp > 0.001 then
			off = CFrame.new(math.noise(clock * 22, 1.3) * amp * 1.2, math.noise(clock * 22, 7.1) * amp * 1.2, 0)
				* CFrame.Angles(0, 0, math.noise(clock * 18, 3.7) * amp * 0.04)
		end
		c.CFrame = cam.cf * off
		c.FieldOfView = cam.fov
	end
	updateProgress(dt)
	if title.Visible then
		tGrad.Offset = Vector2.new(0, math.sin(clock * 2) * 0.2)
	end
end

RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
	local ok, err = pcall(step, dt)
	if not ok and not stepFailed then
		stepFailed = true
		warn("[LoadingCutscene] " .. tostring(err))
		task.spawn(endCutscene, true)
	end
end)

task.delay(0.8, function()
	if not ended then
		skipBtn.Visible = true
	end
end)

timelineThread = task.spawn(function()
	local ok, err = pcall(timeline)
	if not ok then
		warn("[LoadingCutscene] timeline: " .. tostring(err))
	end
	task.defer(endCutscene, not ok)
end)

-- Ehtiyat: nə olursa olsun 90 san sonra bağlanır
task.delay(90, function()
	if not ended then
		endCutscene(true)
	end
end)
