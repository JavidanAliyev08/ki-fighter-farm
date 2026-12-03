-- LocalScript: StarterPlayer/StarterPlayerScripts/GolemFX (yalnız client)
-- Meteor Golem skill görüntüləri (server: ServerScriptService/Modules/GolemSkills, Remotes.GolemFX):
--   qırmızı xəbərdarlıq dairələri, nəhəng daş yumruqlar (Ground Slam / Fist Smash), atılan meteor, meteor yağışı,
--   zərbə anında şok dalğası + daş qırıntıları + kamera titrəməsi. Zərər yalnız serverdədir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GolemFX") :: RemoteEvent

local V = Vector3.new
local RGB = Color3.fromRGB
local UP = Vector3.yAxis
local ROCK = RGB(66, 55, 50)
local ROCK_DARK = RGB(40, 33, 30)
local LAVA = RGB(255, 115, 30)
local WARN = RGB(255, 60, 40)
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindri yerə yatırır

local folder = Instance.new("Folder")
folder.Name = "_GolemFX"
folder.Parent = Workspace

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function easeIn(x: number): number
	return x * x * x
end

local function easeOut(x: number): number
	return 1 - (1 - x) ^ 3
end

local function part(props: { [string]: any }, parent: Instance?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent or folder
	return p
end

---------------------------------------------------------------- kadr yeniləmə növbəsi
local updates: { (number) -> boolean } = {} -- true qaytaranda silinir

RunService.RenderStepped:Connect(function()
	local t = now()
	for i = #updates, 1, -1 do
		local ok, done = pcall(updates[i], t)
		if not ok or done then
			table.remove(updates, i)
		end
	end
end)

local function onUpdate(fn: (number) -> boolean)
	table.insert(updates, fn)
end

---------------------------------------------------------------- kamera titrəməsi
local shakeUntil, shakePower = 0, 0
RunService:BindToRenderStep("GolemShake", Enum.RenderPriority.Camera.Value + 1, function()
	local left = shakeUntil - os.clock()
	if left <= 0 then return end
	local cam = Workspace.CurrentCamera
	local k = shakePower * math.min(1, left / 0.35)
	cam.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * k), math.rad((math.random() - 0.5) * k), 0)
end)

local function shake(c: Vector3, r: number, power: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	local d = (root.Position - c).Magnitude
	if d > r * 2.2 then return end
	shakePower = math.max(shakePower * (shakeUntil > os.clock() and 1 or 0), power * (1 - d / (r * 2.2)))
	shakeUntil = os.clock() + 0.35
end

---------------------------------------------------------------- xəbərdarlıq dairəsi (zərbə anına qədər dolur)
local function telegraph(c: Vector3, r: number, t0: number, t1: number)
	local ring = part({ Name = "GolemWarn", Size = V(0.12, r * 2, r * 2), CFrame = CFrame.new(c + V(0, 0.12, 0)) * FLAT,
		Shape = Enum.PartType.Cylinder, Color = WARN, Material = Enum.Material.Neon, Transparency = 0.7 })
	local fill = part({ Name = "GolemWarnFill", Size = V(0.14, 0.1, 0.1), CFrame = CFrame.new(c + V(0, 0.16, 0)) * FLAT,
		Shape = Enum.PartType.Cylinder, Color = RGB(255, 140, 60), Material = Enum.Material.Neon, Transparency = 0.45 })
	onUpdate(function(t)
		if t >= t1 then
			ring:Destroy()
			fill:Destroy()
			return true
		end
		local k = clamp01((t - t0) / math.max(0.05, t1 - t0))
		local d = math.max(0.1, r * 2 * k)
		fill.Size = V(0.14, d, d)
		ring.Transparency = 0.7 - 0.25 * math.abs(math.sin(t * 10))
		return false
	end)
end

---------------------------------------------------------------- zərbə: şok dalğası + daşlar + işıq
local function impact(c: Vector3, r: number, power: number)
	local t0 = now()
	local wave = part({ Name = "GolemWave", Size = V(0.3, 1, 1), CFrame = CFrame.new(c + V(0, 0.3, 0)) * FLAT,
		Shape = Enum.PartType.Cylinder, Color = LAVA, Material = Enum.Material.Neon, Transparency = 0.2 })
	local dust = part({ Name = "GolemDust", Size = V(1, 1, 1), CFrame = CFrame.new(c), Shape = Enum.PartType.Ball,
		Color = RGB(120, 100, 90), Material = Enum.Material.SmoothPlastic, Transparency = 0.35 })
	local light = Instance.new("PointLight")
	light.Color = LAVA
	light.Range = r * 2
	light.Brightness = 6
	light.Parent = wave
	local rocks = {}
	for _ = 1, 7 do
		local a = math.random() * math.pi * 2
		local dir = V(math.cos(a), 0, math.sin(a))
		local s = 0.8 + math.random() * 1.6
		local rock = part({ Name = "GolemRock", Size = V(s, s, s), CFrame = CFrame.new(c + V(0, 1, 0)),
			Color = math.random() < 0.5 and ROCK or ROCK_DARK, Material = Enum.Material.Basalt })
		table.insert(rocks, { p = rock, v = dir * (12 + math.random() * 14) + V(0, 22 + math.random() * 16, 0),
			spin = CFrame.Angles(math.random() * 4, math.random() * 4, math.random() * 4) })
	end
	shake(c, r, power)
	local last = t0
	onUpdate(function(t)
		local k = (t - t0) / 0.5
		local dt = t - last
		last = t
		if k >= 1.6 then
			wave:Destroy()
			dust:Destroy()
			for _, rk in ipairs(rocks) do rk.p:Destroy() end
			return true
		end
		local w = r * 2.3 * easeOut(clamp01(k))
		wave.Size = V(0.3, w, w)
		wave.Transparency = 0.2 + 0.8 * clamp01(k)
		light.Brightness = 6 * (1 - clamp01(k))
		local ds = r * 0.9 * easeOut(clamp01(k))
		dust.Size = V(ds, ds, ds) * 0.6 -- Ball forması bərabər ölçü tələb edir
		dust.Transparency = 0.35 + 0.65 * clamp01(k / 1.4)
		for _, rk in ipairs(rocks) do
			rk.v += V(0, -90 * dt, 0)
			rk.p.CFrame = (rk.p.CFrame + rk.v * dt) * rk.spin:Lerp(CFrame.new(), 0.9)
			rk.p.Transparency = clamp01((k - 1) / 0.6)
		end
		return false
	end)
end

---------------------------------------------------------------- daş yumruq (aşağı baxır, oynaqlar altda)
local function makeFist(scale: number): Model
	local m = Instance.new("Model")
	m.Name = "GolemFist"
	local s = scale
	local root = part({ Name = "Palm", Size = V(6, 5, 7) * s, Color = ROCK, Material = Enum.Material.Basalt }, m)
	m.PrimaryPart = root
	local function add(name: string, size: Vector3, off: Vector3, color: Color3, mat: Enum.Material)
		local p = part({ Name = name, Size = size * s, Color = color, Material = mat }, m)
		p.CFrame = root.CFrame * CFrame.new(off * s)
		return p
	end
	for i = 0, 3 do
		add("Knuckle", V(1.4, 1.8, 1.7), V(-2.2 + i * 1.47, -3.1, -1.6), ROCK_DARK, Enum.Material.Basalt)
	end
	add("Thumb", V(1.6, 2.6, 3), V(3.4, -1.2, 0.4), ROCK, Enum.Material.Basalt)
	add("Wrist", V(4.6, 3.2, 5.4), V(0, 3.6, 0.6), ROCK_DARK, Enum.Material.Slate)
	add("CrackA", V(0.25, 0.25, 6.2), V(-1.2, 2.55, 0), LAVA, Enum.Material.Neon)
	add("CrackB", V(5.2, 0.25, 0.25), V(0, 2.55, 1.4), LAVA, Enum.Material.Neon)
	add("CrackC", V(0.25, 4, 0.25), V(3.05, 0, -2), LAVA, Enum.Material.Neon)
	local glow = Instance.new("PointLight")
	glow.Color = LAVA
	glow.Range = 14 * s
	glow.Brightness = 1.6
	glow.Parent = root
	m.Parent = folder
	return m
end

local function fadeOut(m: Model, from: CFrame)
	local t0 = now()
	onUpdate(function(t)
		local k = (t - t0) / 0.6
		if k >= 1 then
			m:Destroy()
			return true
		end
		m:PivotTo(from - V(0, 4 * k, 0))
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then d.Transparency = k end
		end
		return false
	end)
end

-- yumruq: a -> (qalxma) b, sonra b -> c sürətlə enir (tImpact)
local function fistPath(fist: Model, a: Vector3, b: Vector3, c: Vector3, t0: number, tTop: number, tImpact: number, onHit: () -> ())
	local function at(p: Vector3, tilt: number): CFrame
		return CFrame.new(p) * CFrame.Angles(tilt, 0, 0)
	end
	fist:PivotTo(at(a, 0))
	onUpdate(function(t)
		if t >= tImpact then
			local final = at(c, 0)
			fist:PivotTo(final)
			onHit()
			task.delay(0.35, fadeOut, fist, final)
			return true
		end
		if t < tTop then
			local k = easeOut(clamp01((t - t0) / math.max(0.05, tTop - t0)))
			fist:PivotTo(at(a:Lerp(b, k), -0.35 * k) * CFrame.Angles(0, 0, math.sin(t * 18) * 0.04))
		else
			local k = easeIn(clamp01((t - tTop) / math.max(0.05, tImpact - tTop)))
			fist:PivotTo(at(b:Lerp(c, k), -0.35 * (1 - k)))
		end
		return false
	end)
end

---------------------------------------------------------------- meteor daşı
local function makeMeteor(size: number): BasePart
	local core = part({ Name = "GolemMeteor", Size = V(size, size, size), Shape = Enum.PartType.Ball,
		Color = ROCK_DARK, Material = Enum.Material.Basalt })
	part({ Name = "MeteorGlow", Size = V(size, size, size) * 1.25, Shape = Enum.PartType.Ball,
		Color = LAVA, Material = Enum.Material.Neon, Transparency = 0.55 }, core)
	local att = Instance.new("Attachment")
	att.Parent = core
	local fire = Instance.new("ParticleEmitter")
	fire.Color = ColorSequence.new(RGB(255, 200, 80), RGB(255, 60, 20))
	fire.LightEmission = 1
	fire.Size = NumberSequence.new(size * 0.7, 0)
	fire.Transparency = NumberSequence.new(0.1, 1)
	fire.Lifetime = NumberRange.new(0.3, 0.5)
	fire.Speed = NumberRange.new(1, 3)
	fire.Rate = 60
	fire.Parent = att
	return core
end

local function moveMeteor(m: BasePart, pos: Vector3)
	m.CFrame = CFrame.new(pos) * CFrame.Angles(pos.X * 0.1, pos.Y * 0.1, 0)
	local glow = m:FindFirstChild("MeteorGlow") :: BasePart?
	if glow then glow.CFrame = m.CFrame end
end

-- qövslə uçuş (a -> c, hündürlük h), t1-də zərbə
local function meteorArc(m: BasePart, a: Vector3, c: Vector3, h: number, t1: number, t2: number, onHit: () -> ())
	local mid = (a + c) / 2 + V(0, h, 0)
	onUpdate(function(t)
		if t >= t2 then
			m:Destroy()
			onHit()
			return true
		end
		if t < t1 then
			moveMeteor(m, a + V(0, math.sin(t * 6) * 0.4, 0))
		else
			local k = clamp01((t - t1) / math.max(0.05, t2 - t1))
			local p = a:Lerp(mid, k):Lerp(mid:Lerp(c, k), k) -- kvadrat Bezier
			moveMeteor(m, p)
		end
		return false
	end)
end

---------------------------------------------------------------- skill görüntüləri
local Show = {}

Show.GroundSlam = function(d)
	local s = d.shapes[1]
	if not s then return end
	local H = (d.top - d.origin).Y
	local hw = d.halfWidth or 6
	local tTop = d.t0 + (s.t - d.t0) * 0.72
	for _, side in ipairs({ -1, 1 }) do
		local off = d.right * side * (hw + 6)
		local fist = makeFist(1.25)
		local hitPos = d.origin + off + V(0, 3, 0)
		fistPath(fist, d.origin + off * 0.8 + V(0, H * 0.55, 0), d.origin + off + V(0, H + 12, 0), hitPos,
			d.t0, tTop, s.t, function() impact(hitPos - V(0, 3, 0), 8, 2) end)
	end
	telegraph(s.c, s.r, d.t0, s.t)
	task.delay(math.max(0, s.t - now()), impact, s.c, s.r, 4)
end

Show.FistSmash = function(d)
	local H = (d.top - d.origin).Y
	local hw = d.halfWidth or 6
	for i, s in ipairs(d.shapes) do
		local side = (i % 2 == 0) and 1 or -1
		local start = d.origin + d.right * side * (hw + 4) + V(0, H * 0.6, 0)
		local fist = makeFist(1)
		local hitPos = s.c + V(0, 2.5, 0)
		local tTop = s.t - 0.32
		fistPath(fist, start, s.c + V(0, 26, 0), hitPos, d.t0, tTop, s.t, function() impact(s.c, s.r, 3) end)
		telegraph(s.c, s.r, d.t0, s.t)
	end
end

Show.MeteorThrow = function(d)
	local throwAt = d.t0 + 0.45
	for _, s in ipairs(d.shapes) do
		local m = makeMeteor(4)
		local start = d.top + V(0, 4, 0)
		local h = math.max(18, (s.c - start).Magnitude * 0.35)
		meteorArc(m, start, s.c, h, throwAt, s.t, function() impact(s.c, s.r, 2.5) end)
		telegraph(s.c, s.r, d.t0, s.t)
	end
end

Show.MeteorRain = function(d)
	for _, s in ipairs(d.shapes) do
		local m = makeMeteor(2.6)
		local start = s.c + V(math.random(-25, 25), 90, math.random(-25, 25))
		local t1 = s.t - 0.75
		moveMeteor(m, start)
		meteorArc(m, start, s.c, 0, t1, s.t, function() impact(s.c, s.r, 1.5) end)
		telegraph(s.c, s.r, d.t0, s.t)
	end
end

fx.OnClientEvent:Connect(function(kind: string, data)
	if kind ~= "Cast" or type(data) ~= "table" then return end
	local show = Show[data.name]
	if show then
		local ok, err = pcall(show, data)
		if not ok then warn("[GolemFX] " .. tostring(err)) end
	end
end)
