-- Cutscene VFX: event adına görə effekt (Charge / Explosion / Shake / Mark / Sleep / Bubble / Tear / Dust / Aftermath).
-- Hər şey yalnız bu client-də yaranır (workspace.KFF_CutsceneFX + kamera post-effektləri), :destroy() hamısını silir.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local CutsceneFx = {}
CutsceneFx.__index = CutsceneFx

local RGB = Color3.fromRGB
local NSK = NumberSequenceKeypoint.new
local CSK = ColorSequenceKeypoint.new
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local GOLD = RGB(255, 214, 90)
local KI_WHITE = RGB(255, 250, 225)
local BOLT = RGB(170, 220, 255)

local function new(cls: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(cls)
	for k, v in props do (o :: any)[k] = v end
	o.Parent = parent
	return o
end

local function tw(obj: Instance, props: { [string]: any }, dur: number, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(obj, TweenInfo.new(dur, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- ctx = { actors, camera (CutsceneCamera), gui (ScreenGui), quality (0..1), onLogo = fn }
function CutsceneFx.new(ctx)
	local self = setmetatable({}, CutsceneFx)
	self.ctx = ctx
	self.q = ctx.quality or 1
	self.alive = true
	self.folder = new("Folder", { Name = "KFF_CutsceneFX" }, workspace)
	local cam = workspace.CurrentCamera
	self.cc = new("ColorCorrectionEffect", { Name = "KFF_CutsceneCC", TintColor = RGB(255, 236, 215), Saturation = -0.1, Contrast = 0.08 }, cam)
	self.bloom = new("BloomEffect", { Name = "KFF_CutsceneBloom", Intensity = 0.6, Size = 30, Threshold = 1.4 }, cam)
	self.flash = new("Frame", {
		Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 15, -- qara zolaqların (20) altında
	}, ctx.gui)
	self.charge = nil
	return self
end

function CutsceneFx:n(x: number): number
	return math.max(1, math.floor(x * self.q + 0.5))
end

-- köməkçi: görünməz anchored part
function CutsceneFx:anchor(cf: CFrame, name: string?): BasePart
	return new("Part", {
		Name = name or "FxAnchor", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Transparency = 1, Size = Vector3.one, CFrame = cf,
	}, self.folder)
end

function CutsceneFx:headOf(actor: string): BasePart?
	local m = self.ctx.actors:get(actor)
	local h = m and m:FindFirstChild("Head")
	return (h and h:IsA("BasePart")) and h or nil
end

function CutsceneFx:torsoOf(actor: string): BasePart?
	local m = self.ctx.actors:get(actor)
	local t = m and (m:FindFirstChild("UpperTorso") or m:FindFirstChild("HumanoidRootPart"))
	return (t and t:IsA("BasePart")) and t or nil
end

------------------------------------------------------------------ event-lər
local Handlers = {}

-- külək + toz (plan 1)
function Handlers.Dust(self)
	local o = self.ctx.actors.origin
	local a = self:anchor(o * CFrame.new(0, 3, -10), "Dust")
	a.Size = Vector3.new(120, 2, 120)
	new("ParticleEmitter", {
		Texture = SMOKE, Rate = 14 * self.q, Lifetime = NumberRange.new(4, 7),
		Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(10, 10),
		Acceleration = Vector3.new(6, 0.4, 0), Size = NumberSequence.new({ NSK(0, 6), NSK(1, 14) }),
		Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.3, 0.75), NSK(1, 1) }),
		Color = ColorSequence.new(RGB(150, 125, 100)), LightInfluence = 1, RotSpeed = NumberRange.new(-15, 15),
		EmissionDirection = Enum.NormalId.Right,
	}, a)
end

-- alındakı lənət möhürü: arg 1 = parlayır, 0 = sönür
function Handlers.Mark(self, arg)
	local m = self.ctx.actors:get("Kaizar")
	local mark = m and m:FindFirstChild("Mark", true)
	if not (mark and mark:IsA("BasePart")) then return end
	local on = tonumber(arg) ~= 0
	tw(mark, { Transparency = on and 0 or 1 }, on and 0.4 or 1.2)
	local light = mark:FindFirstChildOfClass("PointLight") or new("PointLight", { Color = RGB(255, 40, 60), Range = 6, Brightness = 0 }, mark)
	tw(light, { Brightness = on and 3 or 0 }, on and 0.4 or 1.2)
end

-- Rionun alnına mavi toxunuş -> yuxu
function Handlers.Sleep(self)
	local head = self:headOf("Rion")
	if not head then return end
	local orb = new("Part", {
		Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = RGB(120, 190, 255),
		Anchored = true, CanCollide = false, CanQuery = false, Size = Vector3.one * 0.3,
		CFrame = head.CFrame * CFrame.new(0, 0.2, -0.65),
	}, self.folder)
	new("PointLight", { Color = RGB(120, 190, 255), Range = 8, Brightness = 4 }, orb)
	tw(orb, { Size = Vector3.one * 1.6, Transparency = 1 }, 1.1)
	Debris:AddItem(orb, 1.3)
end

-- Rion ki-kürəsində uçur (kürə HRP-yə yapışır)
function Handlers.Bubble(self)
	local root = self.ctx.actors:root("Rion")
	if not root then return end
	local ball = new("Part", {
		Name = "Bubble", Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = RGB(110, 180, 255),
		Anchored = false, Massless = true, CanCollide = false, CanQuery = false, Size = Vector3.one * 0.5,
		CFrame = root.CFrame, Transparency = 0.15,
	}, self.folder)
	new("WeldConstraint", { Part0 = ball, Part1 = root }, ball)
	tw(ball, { Size = Vector3.one * 7 }, 0.5, Enum.EasingStyle.Back)
	new("PointLight", { Color = RGB(120, 190, 255), Range = 14, Brightness = 2 }, ball)
	local a0 = new("Attachment", { Position = Vector3.new(0, 1.5, 0) }, ball)
	local a1 = new("Attachment", { Position = Vector3.new(0, -1.5, 0) }, ball)
	new("Trail", {
		Attachment0 = a0, Attachment1 = a1, Lifetime = 0.6, LightEmission = 1,
		Color = ColorSequence.new(RGB(150, 210, 255)), Transparency = NumberSequence.new(0.3, 1),
		WidthScale = NumberSequence.new(1, 0),
	}, ball)
end

-- göz yaşı parıltısı
function Handlers.Tear(self)
	local head = self:headOf("Kaizar")
	if not head then return end
	local a = new("Attachment", { Position = Vector3.new(0.25, 0.05, -0.55) }, head)
	local e = new("ParticleEmitter", {
		Texture = SPARK, Rate = 0, Lifetime = NumberRange.new(0.6, 0.9), Speed = NumberRange.new(0.5, 1),
		Acceleration = Vector3.new(0, -3, 0), Size = NumberSequence.new(0.18, 0), LightEmission = 1,
		Color = ColorSequence.new(RGB(200, 230, 255)),
	}, a)
	e:Emit(4)
	Debris:AddItem(a, 1.5)
end

-- ildırım: Beam-lər hər ~0.07 san yerini dəyişir
function CutsceneFx:startLightning(count: number)
	local ch = self.charge
	if ch.bolts then return end
	ch.bolts = {}
	local holder = self:anchor(CFrame.new(), "Bolts")
	for _ = 1, count do
		local a0 = new("Attachment", {}, holder)
		local a1 = new("Attachment", {}, holder)
		local b = new("Beam", {
			Attachment0 = a0, Attachment1 = a1, LightEmission = 1, LightInfluence = 0, FaceCamera = true,
			Color = ColorSequence.new(BOLT, Color3.new(1, 1, 1)), Width0 = 0.25, Width1 = 0.05, Segments = 6,
			Transparency = NumberSequence.new(0.1),
		}, holder)
		table.insert(ch.bolts, { a0 = a0, a1 = a1, b = b })
	end
	task.spawn(function()
		while self.alive and self.charge == ch and ch.bolts do
			local torso = self:torsoOf("Kaizar")
			if torso then
				local c = torso.Position
				for _, bolt in ch.bolts do
					local r = 2 + ch.level * 1.6
					local p0 = c + Vector3.new(math.random(-10, 10) / 10 * r, math.random(-12, 14) / 10 * r, math.random(-10, 10) / 10 * r)
					bolt.a0.WorldPosition = p0
					bolt.a1.WorldPosition = p0 + Vector3.new(math.random(-30, 30) / 10, math.random(-30, 30) / 10, math.random(-30, 30) / 10)
					bolt.b.CurveSize0 = math.random(-20, 20) / 10
					bolt.b.CurveSize1 = math.random(-20, 20) / 10
					bolt.b.Enabled = math.random() < 0.7
				end
			end
			task.wait(0.07)
		end
	end)
end

-- havaya qalxan daşlar
function CutsceneFx:floatRocks(count: number)
	local o = self.ctx.actors:root("Kaizar")
	if not o then return end
	local base = self.ctx.actors.origin.Position
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + math.random() * 0.4
		local r = 5 + math.random() * 9
		local s = 0.5 + math.random() * 1.4
		local p = new("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, Material = Enum.Material.Slate,
			Color = RGB(105, 92, 80), Size = Vector3.new(s, s * 0.8, s * 1.1),
			CFrame = CFrame.new(Vector3.new(o.Position.X + math.cos(ang) * r, base.Y + s * 0.4, o.Position.Z + math.sin(ang) * r))
				* CFrame.Angles(math.random(), math.random(), math.random()),
		}, self.folder)
		tw(p, { CFrame = p.CFrame * CFrame.new(0, 3 + math.random() * 6, 0) * CFrame.Angles(math.random(), math.random(), 0) }, 4 + math.random() * 2, Enum.EasingStyle.Sine)
	end
end

-- enerji toplanması: arg 1..3
function Handlers.Charge(self, arg)
	local level = math.clamp(tonumber(arg) or 1, 1, 3)
	local root = self.ctx.actors:root("Kaizar")
	local torso = self:torsoOf("Kaizar")
	if not (root and torso) then return end
	local ch = self.charge
	if not ch then
		ch = { level = 0 }
		self.charge = ch
		local att = new("Attachment", { Name = "KFF_Aura" }, torso)
		ch.att = att
		ch.aura = new("ParticleEmitter", {
			Texture = FIRE, LockedToPart = true, Rate = 0, Lifetime = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(25, 25), EmissionDirection = Enum.NormalId.Top,
			Size = NumberSequence.new({ NSK(0, 2.2), NSK(1, 0.4) }), LightEmission = 1, LightInfluence = 0,
			Transparency = NumberSequence.new({ NSK(0, 0.4), NSK(1, 1) }),
			Color = ColorSequence.new({ CSK(0, KI_WHITE), CSK(1, GOLD) }), ZOffset = 1,
		}, att)
		ch.sparks = new("ParticleEmitter", {
			Texture = SPARK, Rate = 0, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(8, 16),
			SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.3, 0), LightEmission = 1,
			Color = ColorSequence.new(BOLT),
		}, att)
		ch.light = new("PointLight", { Color = GOLD, Range = 0, Brightness = 0, Shadows = false }, torso)
		-- yerdə parlayan halqa
		ch.ring = new("Part", {
			Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = GOLD, Anchored = true,
			CanCollide = false, CanQuery = false, Transparency = 0.6, Size = Vector3.new(0.15, 2, 2),
			CFrame = CFrame.new(root.Position.X, self.ctx.actors.origin.Position.Y + 0.1, root.Position.Z) * CFrame.Angles(0, 0, math.rad(90)),
		}, self.folder)
		ch.hl = new("Highlight", { FillTransparency = 1, OutlineTransparency = 0.6, OutlineColor = GOLD, DepthMode = Enum.HighlightDepthMode.Occluded }, self.ctx.actors:get("Kaizar"))
	end
	if level <= ch.level then return end
	ch.level = level
	ch.aura.Rate = (40 + level * 45) * self.q
	ch.aura.Size = NumberSequence.new({ NSK(0, 1.6 + level * 0.9), NSK(1, 0.4) })
	ch.sparks.Rate = (level - 1) * 30 * self.q
	tw(ch.light, { Range = 10 + level * 8, Brightness = 1.5 + level * 1.5 }, 0.5)
	local ringSize = 8 + level * 10
	tw(ch.ring, { Size = Vector3.new(0.15, ringSize, ringSize), Transparency = 0.35 }, 0.8)
	tw(self.bloom, { Intensity = 0.8 + level * 0.5, Threshold = 1.3 - level * 0.2 }, 0.8)
	tw(self.cc, { Saturation = -0.1 + level * 0.12, Contrast = 0.08 + level * 0.06, TintColor = RGB(255, 240 - level * 8, 210 - level * 20) }, 0.8)
	self.ctx.camera:shake(0.12 * level, 2)
	if level >= 2 then
		self:startLightning(self:n(10))
		self:floatRocks(self:n(12))
	end
	if level >= 3 then
		ch.aura.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_WHITE)
		ch.hl.FillColor = Color3.new(1, 1, 1)
		tw(ch.hl, { FillTransparency = 0.45, OutlineTransparency = 0 }, 1.2)
		tw(self.cc, { Brightness = 0.12 }, 1.5)
	end
end

function Handlers.Shake(self, arg)
	self.ctx.camera:shake(tonumber(arg) or 0.5, 3.5)
end

-- partlayış: ağ-qızılı günbəz böyüyür, ekran ağarır
function Handlers.Explosion(self)
	local torso = self:torsoOf("Kaizar")
	local center = torso and torso.Position or self.ctx.actors.origin.Position
	local core = new("Part", {
		Name = "Blast", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = KI_WHITE, Anchored = true,
		CanCollide = false, CanQuery = false, CastShadow = false, Size = Vector3.one * 2, CFrame = CFrame.new(center),
	}, self.folder)
	local shell = new("Part", {
		Name = "BlastShell", Shape = Enum.PartType.Ball, Material = Enum.Material.ForceField, Color = GOLD, Anchored = true,
		CanCollide = false, CanQuery = false, CastShadow = false, Size = Vector3.one * 4, CFrame = CFrame.new(center),
	}, self.folder)
	new("PointLight", { Color = KI_WHITE, Range = 60, Brightness = 10 }, core)
	tw(core, { Size = Vector3.one * 380 }, 3.2, Enum.EasingStyle.Quart)
	tw(shell, { Size = Vector3.one * 440 }, 3.2, Enum.EasingStyle.Quart)
	-- şok dalğası halqası
	local ring = new("Part", {
		Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = GOLD, Anchored = true, CanCollide = false,
		CanQuery = false, Size = Vector3.new(0.4, 4, 4), Transparency = 0.2,
		CFrame = CFrame.new(center.X, self.ctx.actors.origin.Position.Y + 0.5, center.Z) * CFrame.Angles(0, 0, math.rad(90)),
	}, self.folder)
	tw(ring, { Size = Vector3.new(0.4, 600, 600), Transparency = 1 }, 2.4, Enum.EasingStyle.Quad)
	-- işıq: bloom + CC partlayır
	self.flash.BackgroundTransparency = 0.1
	tw(self.flash, { BackgroundTransparency = 0.85 }, 0.5)
	tw(self.bloom, { Intensity = 3, Size = 56, Threshold = 0.5 }, 0.4)
	tw(self.cc, { Brightness = 0.55, Contrast = 0.3, Saturation = -0.3, TintColor = RGB(255, 245, 225) }, 0.6)
	-- aura dayansın, aktyorlar yox olsun
	if self.charge then
		self.charge.aura.Enabled = false
		self.charge.sparks.Enabled = false
		self.charge.bolts = nil
	end
	task.delay(0.35, function()
		if not self.alive then return end
		self.ctx.actors:hide("Kaizar")
		self.ctx.actors:hide("Gorrum")
	end)
	-- sonda ekran tam ağ (plan 15 ağdan açılır)
	task.delay(2.4, function()
		if self.alive then tw(self.flash, { BackgroundTransparency = 0 }, 0.9) end
	end)
end

-- sükut: ağdan açılır, rəngsiz krater, tüstü və tək işıq zərrəsi
function Handlers.Aftermath(self)
	for _, n in { "Blast", "BlastShell", "Bolts" } do
		local p = self.folder:FindFirstChild(n)
		if p then p:Destroy() end
	end
	if self.charge then
		self.charge.ring:Destroy()
		self.charge.hl:Destroy()
		self.charge.light.Enabled = false
	end
	self.flash.BackgroundTransparency = 0
	tw(self.flash, { BackgroundTransparency = 1 }, 1.8, Enum.EasingStyle.Sine)
	tw(self.bloom, { Intensity = 0.4, Size = 24, Threshold = 1.6 }, 1.5)
	tw(self.cc, { Brightness = 0, Contrast = 0.05, Saturation = -0.55, TintColor = RGB(225, 230, 240) }, 1.5)
	local o = self.ctx.actors.origin
	local smoke = self:anchor(o * CFrame.new(0, 1, -6), "Smoke")
	smoke.Size = Vector3.new(30, 1, 30)
	new("ParticleEmitter", {
		Texture = SMOKE, Rate = 10 * self.q, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(1, 3),
		Acceleration = Vector3.new(1.5, 1.2, 0), Size = NumberSequence.new({ NSK(0, 5), NSK(1, 16) }),
		Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.3, 0.6), NSK(1, 1) }), Color = ColorSequence.new(RGB(90, 88, 92)),
		RotSpeed = NumberRange.new(-10, 10),
	}, smoke)
	-- ruh zərrəsi: yavaşca göyə qalxır
	local mote = new("Part", {
		Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = GOLD, Anchored = true, CanCollide = false,
		CanQuery = false, Size = Vector3.one * 0.5, CFrame = o * CFrame.new(0, 2, 0),
	}, self.folder)
	new("PointLight", { Color = GOLD, Range = 8, Brightness = 2 }, mote)
	tw(mote, { CFrame = o * CFrame.new(1.5, 26, -3) }, 5, Enum.EasingStyle.Sine)
end

function Handlers.Logo(self)
	if self.ctx.onLogo then task.spawn(self.ctx.onLogo) end
end

------------------------------------------------------------------
function CutsceneFx:trigger(name: string, arg: any)
	if not self.alive then return end
	local h = Handlers[name]
	if not h then
		warn("[Cutscene] naməlum FX event: " .. tostring(name))
		return
	end
	local ok, err = pcall(h, self, arg)
	if not ok then warn("[Cutscene] FX " .. name .. ": " .. tostring(err)) end
end

function CutsceneFx:destroy()
	self.alive = false
	if self.charge then
		if self.charge.att then self.charge.att:Destroy() end
		if self.charge.light then self.charge.light:Destroy() end
		if self.charge.hl then self.charge.hl:Destroy() end
	end
	self.charge = nil
	self.folder:Destroy()
	self.cc:Destroy()
	self.bloom:Destroy()
	self.flash:Destroy()
	-- Mark işığı
	local m = self.ctx.actors:get("Kaizar")
	local mark = m and m:FindFirstChild("Mark", true)
	local l = mark and mark:FindFirstChildOfClass("PointLight")
	if l then l:Destroy() end
end

return CutsceneFx
