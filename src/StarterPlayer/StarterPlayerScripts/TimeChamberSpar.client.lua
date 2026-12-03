-- LocalScript: StarterPlayerScripts/TimeChamberSpar
-- Time Chamber-də seçilmiş 2 fighter (data.Chamber) havada bir-biri ilə spar edir (yalnız bu oyunçunun ekranında).
-- Modellər FighterBuilder + FighterRig pozaları ilə canlanır; səhnələr təsadüfi növbələnir:
--   Dash & Clash, zərbə seriyası, Ki Blast yağışı, Beam Struggle, Instant Transmission zərbəsi, dairəvi təqib.
-- Effekt rəngləri fighterin aura rəngindən. Otaqdan çıxanda / partnyor dəyişəndə hər şey silinir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local DataEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DataUpdate")

local V = Vector3.new
local ZERO = Vector3.zero
local CENTER_OFFSET = V(0, 24, -62) -- TimeChamber.Arrival-a görə deyil, ORIGIN-ə görə (build ilə eyni)
local ORIGIN = V(2400, 400, 2400)

-- Pozalar -----------------------------------------------------------------------
local function pose(t)
	local p = Rig.GuardPose()
	for k, v in pairs(t) do p[k] = v end
	return p
end
local P = {
	guard = Rig.GuardPose(),
	fly = pose({ pel = ZERO, pelR = ZERO, chest = V(-0.1, 0, 0), head = V(0.15, 0, 0), uaR = V(0.3, 0, 0.35), laR = V(0.6, 0, 0),
		uaL = V(0.3, 0, -0.35), laL = V(0.6, 0, 0), fR = V(0.5, 0.9, 0.7), fL = V(-0.5, 1.3, 1.0), frR = V(0.6, 0, 0), frL = V(0.6, 0, 0) }),
	punchR = pose({ uaR = V(1.55, 0, 0.1), laR = V(0.1, 0, 0), chest = V(-0.05, -0.35, 0) }),
	punchL = pose({ uaL = V(1.55, 0, -0.1), laL = V(0.1, 0, 0), chest = V(-0.05, 0.35, 0) }),
	kick = pose({ pel = ZERO, pelR = V(0, 0.3, 0), chest = V(0.15, 0.3, 0), head = V(-0.1, 0, 0), uaR = V(0.3, 0, 0.6), laR = V(1.2, 0, 0),
		uaL = V(0.4, 0, -0.6), laL = V(1.2, 0, 0), fR = V(0.6, 2.9, -2.3), fL = V(-0.5, 0.65, 0.4), frR = V(1.2, 0, 0), frL = ZERO }),
	blast = pose({ pel = ZERO, pelR = ZERO, chest = V(-0.05, 0, 0), head = ZERO, uaR = V(1.45, 0, -0.28), laR = V(0.05, 0, 0),
		uaL = V(1.45, 0, 0.28), laL = V(0.05, 0, 0), fR = V(0.6, 0.65, 0.5), fL = V(-0.6, 0.65, -0.4), frR = ZERO, frL = ZERO }),
	charge = pose({ chest = V(0, -0.5, 0), head = V(0, 0.3, 0), uaR = V(-0.2, 0, 0.25), laR = V(1.2, 0, 0), uaL = V(0.4, 0, 0.9), laL = V(1.3, 0, 0),
		fR = V(0.8, 0.65, 0.3), fL = V(-0.7, 0.65, -0.4) }),
	power = pose({ pel = ZERO, chest = V(0.15, 0, 0), head = V(-0.2, 0, 0), uaR = V(0.2, 0, 0.5), laR = V(1.6, 0, 0), uaL = V(0.2, 0, -0.5), laL = V(1.6, 0, 0),
		fR = V(0.9, 0.65, 0), fL = V(-0.9, 0.65, 0), frR = ZERO, frL = ZERO }),
	hit = pose({ chest = V(0.4, 0, 0), head = V(0.5, 0, 0), uaR = V(-0.3, 0, 0.9), laR = V(0.3, 0, 0), uaL = V(-0.3, 0, -0.9), laL = V(0.3, 0, 0),
		fR = V(0.5, 1.2, -1), fL = V(-0.5, 1.0, -0.8) }),
}

-- Döyüşçü -----------------------------------------------------------------------
local folder: Folder? = nil
local fighters = {} -- [1], [2] = { model, cap, pos, goal, speed, look, pose, target, tilt, color, hidden }
local running = false
local runId = 0

local function newFighter(item, pos: Vector3)
	local ok, m = pcall(Builder.Build, item.id, item.level or 1, CFrame.new(), item.variant, item.rank, item.zk, item.weapon, nil, item.trait)
	if not ok or not m then return nil end
	CollectionService:RemoveTag(m, "KFF_Fighter")
	local info = m:FindFirstChild("Info", true)
	if info then info:Destroy() end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("BillboardGui") then
			d:Destroy()
		end
	end
	local cap = Rig.Capture(m)
	if not cap then m:Destroy() return nil end
	m.Parent = folder
	local f = Config.FighterById[item.id]
	local color = (f and f.aura) or (f and f.hair) or Color3.fromRGB(255, 220, 120)
	local fp = {}
	for k, v in pairs(P.fly) do fp[k] = v end
	return { model = m, cap = cap, pos = pos, goal = pos, speed = 4, look = nil, pose = fp, target = P.fly, tilt = 0, color = color, hidden = false }
end

local solved = {}
local frames = {}
local function stepFighter(f, other, dt: number, t: number)
	f.pos = f.pos:Lerp(f.goal, 1 - math.exp(-f.speed * dt))
	local a = 1 - math.exp(-14 * dt)
	for k, v in pairs(f.target) do
		f.pose[k] = f.pose[k]:Lerp(v, a)
	end
	local lookAt = f.look or (other and other.pos) or (f.pos + V(0, 0, -1))
	if (lookAt - f.pos).Magnitude < 0.05 then lookAt = f.pos + V(0, 0, -1) end
	local bob = V(0, math.sin(t * 2.2 + f.pos.X) * 0.35, 0)
	local base = CFrame.lookAt(f.pos + bob, Vector3.new(lookAt.X, f.pos.Y + (lookAt.Y - f.pos.Y) * 0.5, lookAt.Z)) * CFrame.Angles(-f.tilt, 0, 0)
	f.cap.base = base * CFrame.new(0, -3, 0) -- model ayaqdan qurulub: mərkəz bel hündürlüyündə
	Rig.Solve(f.pose, solved)
	Rig.Frames(f.cap, solved, frames)
	local parts = f.cap.parts
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function setHidden(f, on: boolean)
	f.hidden = on
	for _, d in ipairs(f.model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = on and 1 or 0
		end
	end
end

-- Effektlər ----------------------------------------------------------------------
local function fxPart(size: Vector3, cf: CFrame, color: Color3, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	if shape then p.Shape = shape end
	p.Parent = folder
	return p
end

local function burst(pos: Vector3, color: Color3, size: number, life: number?)
	if not folder then return end
	life = life or 0.45
	local b = fxPart(V(1, 1, 1), CFrame.new(pos), color, Enum.PartType.Ball)
	b.Transparency = 0.1
	TweenService:Create(b, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = V(size, size, size), Transparency = 1 }):Play()
	local w = fxPart(V(0.6, 0.6, 0.6), CFrame.new(pos), Color3.new(1, 1, 1), Enum.PartType.Ball)
	TweenService:Create(w, TweenInfo.new(life * 0.6), { Size = V(size * 0.5, size * 0.5, size * 0.5), Transparency = 1 }):Play()
	task.delay(life + 0.05, function() b:Destroy() w:Destroy() end)
end

local function ring(pos: Vector3, normal: Vector3, color: Color3, size: number)
	if not folder then return end
	local cf = CFrame.lookAt(pos, pos + normal) * CFrame.Angles(0, math.rad(90), 0)
	local r = fxPart(V(0.3, 2, 2), cf, color, Enum.PartType.Cylinder)
	r.Transparency = 0.2
	TweenService:Create(r, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = V(0.1, size, size), Transparency = 1 }):Play()
	task.delay(0.55, function() r:Destroy() end)
end

local function kiBall(from: Vector3, to: Vector3, color: Color3, travel: number)
	if not folder then return end
	local b = fxPart(V(1.3, 1.3, 1.3), CFrame.new(from), color, Enum.PartType.Ball)
	local core = fxPart(V(0.7, 0.7, 0.7), CFrame.new(from), Color3.new(1, 1, 1), Enum.PartType.Ball)
	TweenService:Create(b, TweenInfo.new(travel, Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) }):Play()
	TweenService:Create(core, TweenInfo.new(travel, Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) }):Play()
	task.delay(travel, function()
		b:Destroy()
		core:Destroy()
		burst(to, color, 5, 0.35)
	end)
end

-- şüa: from-dan "tip" nöqtəsinə qədər uzanan silindr (hər kadr yenilənir)
local function newBeam(color: Color3)
	local outer = fxPart(V(1, 2.2, 2.2), CFrame.new(), color, Enum.PartType.Cylinder)
	outer.Transparency = 0.25
	local inner = fxPart(V(1, 1, 1), CFrame.new(), Color3.new(1, 1, 1), Enum.PartType.Cylinder)
	local head = fxPart(V(3.4, 3.4, 3.4), CFrame.new(), color, Enum.PartType.Ball)
	head.Transparency = 0.15
	local beam = {}
	function beam.set(a: Vector3, b: Vector3, width: number)
		local len = math.max(0.2, (b - a).Magnitude)
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
		outer.Size = V(len, 2.2 * width, 2.2 * width)
		outer.CFrame = cf
		inner.Size = V(len, 1 * width, 1 * width)
		inner.CFrame = cf
		head.Size = V(3.4, 3.4, 3.4) * width
		head.CFrame = CFrame.new(b)
	end
	function beam.destroy()
		outer:Destroy() inner:Destroy() head:Destroy()
	end
	return beam
end

local function handPos(f): Vector3
	return f.pos + (f.cap.base.LookVector * 2.2) + V(0, 0.8, 0)
end

-- Səhnələr -------------------------------------------------------------------------
local function alive(id: number): boolean
	return running and runId == id
end

local function wait(id: number, s: number): boolean
	local t0 = os.clock()
	while os.clock() - t0 < s do
		if not alive(id) then return false end
		task.wait()
	end
	return alive(id)
end

local function home(c: Vector3)
	local a, b = fighters[1], fighters[2]
	a.goal, b.goal = c + V(-14, 0, 0), c + V(14, 0, 0)
	a.speed, b.speed = 3, 3
	a.target, b.target = P.guard, P.guard
	a.tilt, b.tilt = 0, 0
	a.look, b.look = nil, nil
end

local scenes = {}

-- 1) Dash & Clash: qarşı-qarşıya uçub toqquşurlar, şok dalğası, geri atılırlar
function scenes.clash(id, c, a, b)
	a.target, b.target = P.fly, P.fly
	a.tilt, b.tilt = 0.6, 0.6
	local y = math.random(-4, 6)
	a.goal, b.goal = c + V(-1.6, y, 0), c + V(1.6, y, 0)
	a.speed, b.speed = 9, 9
	if not wait(id, 0.45) then return end
	a.target, b.target = P.punchR, P.punchR
	a.tilt, b.tilt = 0.1, 0.1
	local mid = (a.pos + b.pos) / 2
	burst(mid, Color3.new(1, 1, 1), 9)
	ring(mid, V(1, 0, 0), a.color, 22)
	ring(mid, V(1, 0, 0), b.color, 16)
	if not wait(id, 0.3) then return end
	a.target, b.target = P.hit, P.hit
	a.goal, b.goal = c + V(-16, y + 3, math.random(-6, 6)), c + V(16, y - 2, math.random(-6, 6))
	a.speed, b.speed = 6, 6
	wait(id, 0.9)
end

-- 2) Zərbə seriyası: yaxın məsafədə sürətli yumruq/təpik, hər zərbədə qığılcım
function scenes.rush(id, c, a, b)
	a.target, b.target = P.fly, P.fly
	a.tilt, b.tilt = 0.5, 0.5
	a.goal, b.goal = c + V(-1.8, 2, 0), c + V(1.8, 2, 0)
	a.speed, b.speed = 8, 8
	if not wait(id, 0.5) then return end
	a.tilt, b.tilt = 0, 0
	local moves = { P.punchR, P.punchL, P.kick, P.punchR, P.punchL, P.guard }
	for i = 1, 12 do
		local atk, def = (i % 2 == 1) and a or b, (i % 2 == 1) and b or a
		atk.target = moves[math.random(1, #moves - 1)]
		def.target = math.random() < 0.6 and P.guard or P.hit
		local jitter = V(math.random(-10, 10) / 10, math.random(-8, 8) / 10, math.random(-10, 10) / 10)
		atk.goal = atk.goal + jitter * 0.3
		def.goal = def.goal + jitter * 0.3
		burst((a.pos + b.pos) / 2 + jitter, (i % 3 == 0) and Color3.new(1, 1, 1) or atk.color, 4, 0.25)
		if not wait(id, 0.14) then return end
	end
	-- son zərbə: biri təpiklə uzağa
	local atk, def = a, b
	if math.random() < 0.5 then atk, def = b, a end
	atk.target = P.kick
	def.target = P.hit
	burst(def.pos, atk.color, 10)
	ring(def.pos, def.pos - atk.pos, Color3.new(1, 1, 1), 18)
	def.goal = def.pos + (def.pos - atk.pos).Unit * 24 + V(0, math.random(-6, 6), 0)
	def.speed = 5
	wait(id, 1)
end

-- 3) Ki Blast yağışı: biri seriya ilə ki topları atır, digəri yana qaçıb yayınır
function scenes.barrage(id, c, a, b)
	local atk, def = a, b
	if math.random() < 0.5 then atk, def = b, a end
	atk.target = P.guard
	def.target = P.guard
	if not wait(id, 0.3) then return end
	for i = 1, 10 do
		atk.target = (i % 2 == 0) and P.punchR or P.punchL
		local aim = def.pos + V(math.random(-25, 25) / 10, math.random(-20, 20) / 10, math.random(-25, 25) / 10)
		kiBall(handPos(atk), aim, atk.color, 0.35)
		if i % 3 == 0 then
			def.goal = def.goal + V(0, math.random(-5, 5), math.random(-7, 7))
			def.speed = 10
		end
		if not wait(id, 0.16) then return end
	end
	atk.target = P.blast
	def.target = P.power
	if not wait(id, 0.25) then return end
	kiBall(handPos(atk), def.pos, atk.color, 0.4)
	if not wait(id, 0.42) then return end
	def.target = P.hit
	burst(def.pos, atk.color, 12)
	wait(id, 0.7)
end

-- 4) Beam Struggle: hər ikisi şüa atır, ortada toqquşur, güc balansı oynayır, partlayış
function scenes.beam(id, c, a, b)
	a.goal, b.goal = c + V(-18, 3, 0), c + V(18, 3, 0)
	a.speed, b.speed = 4, 4
	a.target, b.target = P.charge, P.charge
	-- yüklənmə: əllərdə böyüyən kürə
	local orbs = {}
	for _, f in ipairs({ a, b }) do
		local o = fxPart(V(0.5, 0.5, 0.5), CFrame.new(handPos(f)), f.color, Enum.PartType.Ball)
		table.insert(orbs, { f = f, p = o })
	end
	local t0 = os.clock()
	while os.clock() - t0 < 1.3 do
		if not alive(id) then for _, o in ipairs(orbs) do o.p:Destroy() end return end
		local k = (os.clock() - t0) / 1.3
		for _, o in ipairs(orbs) do
			o.p.Size = V(1, 1, 1) * (0.5 + 2.5 * k)
			o.p.CFrame = CFrame.new(o.f.pos - o.f.cap.base.RightVector * 1.4 + V(0, 0.3, 0))
		end
		task.wait()
	end
	for _, o in ipairs(orbs) do o.p:Destroy() end
	a.target, b.target = P.blast, P.blast
	local ba, bb = newBeam(a.color), newBeam(b.color)
	local clashBall = fxPart(V(4, 4, 4), CFrame.new(c), Color3.new(1, 1, 1), Enum.PartType.Ball)
	clashBall.Transparency = 0.1
	local t1 = os.clock()
	local dur = 2.4
	while os.clock() - t1 < dur do
		if not alive(id) then break end
		local s = os.clock() - t1
		local pa, pb = handPos(a), handPos(b)
		local grow = math.min(1, s / 0.3)
		local balance = 0.5 + math.sin(s * 5) * 0.12 + (s / dur) * (math.random() < 0.5 and -0.02 or 0.02)
		local meet = pa:Lerp(pb, math.clamp(balance, 0.2, 0.8))
		ba.set(pa, pa:Lerp(meet, grow), 1 + math.sin(s * 20) * 0.08)
		bb.set(pb, pb:Lerp(meet, grow), 1 + math.cos(s * 20) * 0.08)
		local sz = 4 + s * 3 + math.sin(s * 25) * 0.8
		clashBall.Size = V(sz, sz, sz)
		clashBall.CFrame = CFrame.new(meet)
		if math.random() < 0.15 then burst(meet + V(math.random(-3, 3), math.random(-3, 3), math.random(-3, 3)), math.random() < 0.5 and a.color or b.color, 4, 0.3) end
		task.wait()
	end
	local where = clashBall.Position
	ba.destroy() bb.destroy() clashBall:Destroy()
	if not alive(id) then return end
	burst(where, Color3.new(1, 1, 1), 26, 0.7)
	ring(where, V(0, 1, 0), a.color, 40)
	ring(where, V(1, 0, 0), b.color, 34)
	a.target, b.target = P.hit, P.hit
	a.goal, b.goal = a.pos + V(-10, 4, 0), b.pos + V(10, 4, 0)
	a.speed, b.speed = 5, 5
	wait(id, 1.1)
end

-- 5) Instant Transmission: biri yox olur, rəqibin arxasında peyda olub təpik vurur
function scenes.teleport(id, c, a, b)
	local atk, def = a, b
	if math.random() < 0.5 then atk, def = b, a end
	atk.target, def.target = P.guard, P.guard
	if not wait(id, 0.3) then return end
	for _ = 1, 2 do
		burst(atk.pos, atk.color, 5, 0.3)
		setHidden(atk, true)
		if not wait(id, 0.18) then setHidden(atk, false) return end
		local side = V(math.random(-1, 1) * 6, math.random(-2, 4), math.random(-1, 1) * 6)
		atk.pos = def.pos + side
		atk.goal = atk.pos
		setHidden(atk, false)
		burst(atk.pos, atk.color, 4, 0.25)
		def.look = atk.pos
		if not wait(id, 0.25) then return end
	end
	-- son: düz arxadan
	burst(atk.pos, atk.color, 5, 0.3)
	setHidden(atk, true)
	if not wait(id, 0.2) then setHidden(atk, false) return end
	local behind = def.pos - def.cap.base.LookVector * 3.5
	atk.pos, atk.goal = behind, behind
	atk.look = def.pos
	setHidden(atk, false)
	atk.target = P.kick
	if not wait(id, 0.15) then return end
	burst(def.pos, atk.color, 11)
	ring(def.pos, def.cap.base.LookVector, Color3.new(1, 1, 1), 20)
	def.target = P.hit
	def.look = nil
	atk.look = nil
	def.goal = def.pos + def.cap.base.LookVector * 20 + V(0, -4, 0)
	def.speed = 5
	wait(id, 1)
end

-- 6) Dairəvi təqib: havada fırlanaraq uçurlar, arada toqquşma qığılcımları
function scenes.chase(id, c, a, b)
	a.target, b.target = P.fly, P.fly
	a.tilt, b.tilt = 0.7, 0.7
	a.speed, b.speed = 7, 7
	local t0 = os.clock()
	local dur = 3
	while os.clock() - t0 < dur do
		if not alive(id) then return end
		local s = os.clock() - t0
		local ang = s * 2.6
		local r = 18
		a.goal = c + V(math.cos(ang) * r, math.sin(s * 1.7) * 6, math.sin(ang) * r)
		b.goal = c + V(math.cos(ang - 0.5) * r, math.sin(s * 1.7 + 0.6) * 6, math.sin(ang - 0.5) * r)
		a.look = c + V(math.cos(ang + 0.4) * r, 0, math.sin(ang + 0.4) * r)
		b.look = a.pos
		if math.random() < 0.05 then
			burst((a.pos + b.pos) / 2, Color3.new(1, 1, 1), 6, 0.3)
			b.target = P.punchR
		elseif math.random() < 0.05 then
			b.target = P.fly
		end
		task.wait()
	end
	a.look, b.look = nil, nil
	scenes.clash(id, c, a, b)
end

local ORDER = { "clash", "rush", "barrage", "beam", "teleport", "chase" }

-- İdarə ----------------------------------------------------------------------------
local stepConn
local function stop()
	running = false
	runId += 1
	if stepConn then stepConn:Disconnect() stepConn = nil end
	if folder then folder:Destroy() folder = nil end
	fighters = {}
end

local function start(itemA, itemB)
	stop()
	running = true
	local id = runId
	folder = Instance.new("Folder")
	folder.Name = "ChamberSpar_Local"
	folder.Parent = workspace
	local c = ORIGIN + CENTER_OFFSET
	local a = newFighter(itemA, c + V(-14, 0, 0))
	local b = newFighter(itemB, c + V(14, 0, 0))
	if not a or not b then stop() return end
	fighters = { a, b }
	stepConn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		stepFighter(a, b, dt, t)
		stepFighter(b, a, dt, t)
	end)
	task.spawn(function()
		local last
		while alive(id) do
			home(c)
			-- güc toplama (ara)
			if math.random() < 0.35 then
				a.target, b.target = P.power, P.power
				burst(a.pos, a.color, 8, 0.6)
				burst(b.pos, b.color, 8, 0.6)
			end
			if not wait(id, 1 + math.random() * 0.8) then break end
			local name
			repeat name = ORDER[math.random(1, #ORDER)] until name ~= last
			last = name
			local ok, err = pcall(scenes[name], id, c, a, b)
			if not ok then warn("[TimeChamberSpar] " .. tostring(err)) end
			setHidden(a, false)
			setHidden(b, false)
		end
	end)
end

-- Data / vəziyyət -------------------------------------------------------------------
local inventory, chamber = {}, {}
local curSig = ""
local function refresh()
	local inside = player:GetAttribute("InTimeChamber") == true
	local ia = chamber["1"] and inventory[chamber["1"]]
	local ib = chamber["2"] and inventory[chamber["2"]]
	if not inside or not ia or not ib then
		if running then stop() end
		curSig = ""
		return
	end
	local function sig(it, uid) return uid .. ":" .. it.id .. ":" .. tostring(it.variant) .. ":" .. tostring(it.weapon) .. ":" .. tostring(it.level) end
	local s = sig(ia, chamber["1"]) .. "|" .. sig(ib, chamber["2"])
	if s ~= curSig or not running then
		curSig = s
		start(ia, ib)
	end
end

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	if type(d.Inventory) == "table" then inventory = d.Inventory end
	if type(d.Chamber) == "table" then chamber = d.Chamber end
	refresh()
end)
player:GetAttributeChangedSignal("InTimeChamber"):Connect(refresh)
