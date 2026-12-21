-- ModuleScript: ReplicatedStorage/Shared/Vfx (yalnız client)
-- Ortaq effekt dəsti. Hər şey hovuzdan (pool) gəlir: zərbə başına yeni obyekt yaradılmır. Yalnız Roblox-un daxili teksturaları.
--   Vfx.ring(cf, color, radius, dur, width?, r0?)   -- içi BOŞ genişlənən halqa (Beam), cf-in Y oxu = halqanın normalı
--   Vfx.groundRing(pos, color, radius, dur, width?)  -- yerdə halqa
--   Vfx.burst(kind, pos, color, count, size?, up?)   -- "spark" | "streak" | "dust" | "smoke" | "ember" | "core"
--   Vfx.light(pos, color, range, brightness, dur)    -- sönən işıq
--   Vfx.impact(pos, color, strength)                 -- zərbə: parıltı + halqa + qığılcım (+ işıq), strength 0..1
--   Vfx.blast(pos, color, radius)                    -- yer partlayışı: iki halqa + toz + köz
--   Vfx.low() -> bool                                -- zəif cihaz (telefon / aşağı qrafika): effektlər azalır
-- RANGE-dən uzaq effektlər çəkilmir.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Vfx = {}

local RANGE = 350
local WHITE = Color3.new(1, 1, 1)
local TEX = "rbxasset://textures/particles/"
local V = Vector3.new
local NSK, CS = NumberSequenceKeypoint.new, ColorSequence.new
local function NS(...): NumberSequence
	local pts = { ... } -- t1, v1, t2, v2, ...
	local out = {}
	for i = 1, #pts, 2 do table.insert(out, NSK(pts[i], pts[i + 1])) end
	return NumberSequence.new(out)
end

local lowAt, lowVal = -10, false
function Vfx.low(): boolean
	local t = os.clock()
	if t - lowAt > 3 then
		lowAt = t
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local ok, lvl = pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value end)
		lowVal = touch or (ok and lvl > 0 and lvl <= 3) or false
	end
	return lowVal
end

local function tooFar(pos: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam == nil or (cam.CFrame.Position - pos).Magnitude > RANGE
end

local folder: Folder? = nil
local function root(): Folder
	if folder and folder.Parent then return folder end
	local f = Instance.new("Folder")
	f.Name = "KFF_Vfx"
	f.Parent = workspace
	folder = f
	return f
end

local function holder(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = V(0.2, 0.2, 0.2)
	p.Parent = root()
	return p
end

---------------------------------------------------------------- animasiya növbəsi (yalnız iş olanda kadr döngüsü var)
local anims = {} -- { t0, dur, fn(k), done }
local conn: RBXScriptConnection? = nil
local function animate(dur: number, fn: (number) -> (), done: (() -> ())?)
	table.insert(anims, { os.clock(), dur, fn, done })
	fn(0)
	if conn then return end
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for i = #anims, 1, -1 do
			local a = anims[i]
			local k = (t - a[1]) / a[2]
			if k >= 1 then
				table.remove(anims, i)
				if a[4] then a[4]() end
			else
				a[3](k)
			end
		end
		if #anims == 0 and conn then
			conn:Disconnect()
			conn = nil
		end
	end)
end

---------------------------------------------------------------- içi boş halqa: iki yarımçevrə Beam
local MAX_RINGS = 20
local freeRings, ringCount = {}, 0
local K = 4 / 3 -- yarımçevrə üçün Bezier əmsalı

local function newRing()
	local p = holder("Ring")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = p, p
	local beams = {}
	for i = 1, 4 do -- 1-2 nüvə, 3-4 ətrafındakı enli zəif parıltı
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.FaceCamera = true
		b.LightEmission, b.LightInfluence = i > 2 and 1 or 0.2, 0 -- nüvə tam additiv olsa açıq fonda rəng ağarır
		b.Segments = 24
		b.Parent = p
		beams[i] = b
	end
	return { part = p, a0 = a0, a1 = a1, b = beams }
end

local function shapeRing(r, radius: number, width: number, alpha: number)
	r.a0.CFrame = CFrame.fromMatrix(V(-radius, 0, 0), Vector3.zAxis, Vector3.yAxis)
	r.a1.CFrame = CFrame.fromMatrix(V(radius, 0, 0), -Vector3.zAxis, Vector3.yAxis)
	local core, glow = NumberSequence.new(alpha), NumberSequence.new(0.72 + 0.28 * alpha)
	for i, b in r.b do
		local c = (i % 2 == 1 and K or -K) * radius
		local w = i > 2 and width * 2.6 or width
		b.CurveSize0, b.CurveSize1 = c, c
		b.Width0, b.Width1 = w, w
		b.Transparency = i > 2 and glow or core
	end
end

function Vfx.ring(cf: CFrame, color: Color3, radius: number, dur: number, width: number?, r0: number?)
	if tooFar(cf.Position) then return end
	local r = table.remove(freeRings)
	if r and not r.part.Parent then r = nil end
	if not r then
		if ringCount >= MAX_RINGS then return end
		ringCount += 1
		r = newRing()
		r.part.Destroying:Once(function() ringCount -= 1 end)
	end
	r.part.CFrame = cf
	local col = CS(color)
	for _, b in r.b do
		b.Color = col
		b.Enabled = true
	end
	local w, from = width or math.clamp(radius * 0.12, 0.25, 3), r0 or radius * 0.15
	animate(dur, function(k)
		local e = 1 - (1 - k) ^ 3 -- sürətli açılır, sonda yavaşıyır
		shapeRing(r, from + (radius - from) * e, w * (1 - k * 0.75), 0.1 + 0.9 * k * k)
	end, function()
		for _, b in r.b do b.Enabled = false end
		if r.part.Parent then table.insert(freeRings, r) end
	end)
end

function Vfx.groundRing(pos: Vector3, color: Color3, radius: number, dur: number, width: number?)
	Vfx.ring(CFrame.new(pos), color, radius, dur, width)
end

---------------------------------------------------------------- hissəciklər
-- size = əsas ölçü (burst-un size parametri ilə vurulur)
local KINDS = {
	spark = { Texture = TEX .. "sparkles_main.dds", size = { 0, 0.9, 1, 0 }, Lifetime = NumberRange.new(0.25, 0.55), Speed = NumberRange.new(16, 34),
		SpreadAngle = Vector2.new(180, 180), Drag = 6, Acceleration = V(0, -20, 0), LightEmission = 1, tint = true },
	-- sürət istiqamətinə uzanan nazik zolaqlar
	streak = { Texture = TEX .. "sparkles_main.dds", size = { 0, 0.5, 0.3, 0.7, 1, 0 }, Lifetime = NumberRange.new(0.14, 0.26), Speed = NumberRange.new(45, 80),
		SpreadAngle = Vector2.new(180, 180), Drag = 9, Squash = NumberSequence.new(2.4), Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1, tint = true },
	-- yer boyu yayılan toz
	dust = { Texture = TEX .. "smoke_main.dds", size = { 0, 1, 1, 3 }, Lifetime = NumberRange.new(0.45, 0.8), Speed = NumberRange.new(9, 15),
		SpreadAngle = Vector2.new(6, 180), EmissionDirection = Enum.NormalId.Front, Drag = 5, Acceleration = V(0, 1.5, 0),
		Transparency = NS(0, 0.9, 0.12, 0.3, 0.45, 0.55, 1, 1), scale = true, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), LightInfluence = 1 },
	smoke = { Texture = TEX .. "smoke_main.dds", size = { 0, 1.6, 1, 4 }, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(4, 11),
		SpreadAngle = Vector2.new(70, 70), EmissionDirection = Enum.NormalId.Top, Drag = 3, Acceleration = V(0, 3, 0),
		Transparency = NS(0, 0.4, 0.4, 0.65, 1, 1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50), LightInfluence = 0.8 },
	ember = { Texture = TEX .. "sparkles_main.dds", size = { 0, 0.5, 0.7, 0.35, 1, 0 }, Lifetime = NumberRange.new(0.8, 1.5), Speed = NumberRange.new(10, 26),
		SpreadAngle = Vector2.new(55, 55), EmissionDirection = Enum.NormalId.Top, Drag = 1.2, Acceleration = V(0, -22, 0), LightEmission = 1, tint = true },
	-- kameraya baxan tək parıltı
	core = { Texture = TEX .. "sparkles_main.dds", size = { 0, 0.5, 0.25, 1, 1, 0 }, Lifetime = NumberRange.new(0.16, 0.16), Speed = NumberRange.new(0, 0),
		Transparency = NS(0, 0, 0.6, 0.2, 1, 1), Rotation = NumberRange.new(0, 90), LightEmission = 1, ZOffset = 1.5, tint = true },
}
local SLOTS = 5 -- eyni kadrda bir neçə yerdə partlayış: hər çağırış növbəti yuvadan çıxır
local pools = {}

local function slot(kind: string)
	local def = KINDS[kind]
	local pool = pools[kind]
	if not pool then
		pool = { i = 0 }
		pools[kind] = pool
	end
	pool.i = pool.i % SLOTS + 1
	local s = pool[pool.i]
	if s and s.part.Parent then return s, def end
	local p = holder(kind)
	local a = Instance.new("Attachment")
	a.Parent = p
	local e = Instance.new("ParticleEmitter")
	for k, v in def do
		if k ~= "size" and k ~= "tint" and k ~= "scale" then (e :: any)[k] = v end
	end
	e.Rate = 0
	e.Enabled = false
	e.Parent = a
	s = { part = p, e = e }
	pool[pool.i] = s
	return s, def
end

function Vfx.burst(kind: string, pos: Vector3, color: Color3, count: number?, size: number?, up: Vector3?)
	if tooFar(pos) then return end
	local s, def = slot(kind)
	s.part.CFrame = up and CFrame.lookAt(pos, pos + up) * CFrame.Angles(-math.pi / 2, 0, 0) or CFrame.new(pos)
	local e = s.e
	if def.scale then
		-- böyük toz uzağa yayılır və yerə batmır
		local m = math.max(1, size or 1)
		e.Speed = NumberRange.new(def.Speed.Min * m, def.Speed.Max * m)
		s.part.CFrame += V(0, 0.5 * (size or 1), 0)
	end
	e.Color = def.tint and CS(WHITE, color) or CS(color)
	local k = size or 1
	local pts = {}
	for i = 1, #def.size, 2 do table.insert(pts, NSK(def.size[i], def.size[i + 1] * k)) end
	e.Size = NumberSequence.new(pts)
	local n = count or 1
	if n > 2 and Vfx.low() then n = math.ceil(n * 0.5) end
	e:Emit(n)
end

---------------------------------------------------------------- işıq
local MAX_LIGHTS = 6
local lights, lightI = {}, 0
function Vfx.light(pos: Vector3, color: Color3, range: number, brightness: number, dur: number)
	if Vfx.low() or tooFar(pos) then return end
	lightI = lightI % MAX_LIGHTS + 1
	local l = lights[lightI]
	if not l or not l.part.Parent then
		local p = holder("Light")
		local pl = Instance.new("PointLight")
		pl.Parent = p
		l = { part = p, light = pl, token = 0 }
		lights[lightI] = l
	end
	l.token += 1
	local my = l.token
	l.part.CFrame = CFrame.new(pos)
	l.light.Color, l.light.Range, l.light.Enabled = color, math.min(range, 60), true
	animate(dur, function(k)
		if l.token == my then l.light.Brightness = brightness * (1 - k) ^ 2 end
	end, function()
		if l.token == my then l.light.Enabled = false end
	end)
end

---------------------------------------------------------------- hazır dəstlər
function Vfx.impact(pos: Vector3, color: Color3, strength: number?)
	local k = math.clamp(strength or 0.5, 0, 1)
	Vfx.burst("core", pos, color, 1, 2 + 4 * k)
	local cam = workspace.CurrentCamera
	if cam then Vfx.ring(CFrame.lookAt(pos, cam.CFrame.Position) * CFrame.Angles(math.pi / 2, 0, 0), color, 1.6 + 2.4 * k, 0.24, 0.3 + 0.3 * k) end
	Vfx.burst("streak", pos, color, math.floor(4 + 8 * k), 0.8 + 0.8 * k)
	if k >= 0.6 then Vfx.light(pos, color, 10 + 14 * k, 4 * k, 0.25) end
end

function Vfx.blast(pos: Vector3, color: Color3, radius: number)
	Vfx.groundRing(pos, color, radius, 0.55, math.clamp(radius * 0.14, 0.4, 4))
	Vfx.groundRing(pos + V(0, 0.3, 0), WHITE, radius * 0.7, 0.4, math.clamp(radius * 0.05, 0.2, 1.5))
	local n = math.clamp(math.floor(radius * 0.9), 8, 30)
	Vfx.burst("dust", pos, Color3.fromRGB(190, 176, 160), n, math.clamp(radius * 0.14, 0.8, 4))
	Vfx.burst("ember", pos, color, n, math.clamp(radius * 0.06, 0.7, 2))
end

return Vfx
