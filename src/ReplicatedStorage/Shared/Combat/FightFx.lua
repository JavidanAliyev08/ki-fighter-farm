-- ModuleScript: ReplicatedStorage/Shared/Combat/FightFx (client only)
-- The 12 effect blocks signature moves are built from: beam, orb, volley, disc, slash, rush, blink, quake, dome,
-- clones, timestop, rift (+ "pulse" push wave, "ball" single shot). Neon parts and arcs are pooled; rings and sparks = Vfx.
--   FightFx.Play(ctx, block, hit)   block = { kind = , ...numbers }, hit(pos, strength) is called at every landing
--   ctx = { actor, target = Vector3, ground = Y, color, scale, quiet (no visuals), dead (stop now) }
local RunService = game:GetService("RunService")
local Shared = script.Parent.Parent
local Vfx = require(Shared:WaitForChild("Vfx")) :: any
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local SOUND = { beam = "kiBlast", orb = "kiShot", ball = "kiShot", volley = "kiShot", disc = "slash", slash = "slash", rush = "dash", blink = "teleport",
	quake = "deepHit", dome = "zap", pulse = "zap", clones = "whoosh", timestop = "gong", rift = "glass" }

local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local HIDE = CFrame.new(0, 5000, 0)
local FightFx = {}

local folder: Folder? = nil
local function root(): Folder
	if folder and folder.Parent then return folder end
	local f = Instance.new("Folder")
	f.Name = "KFF_FightFx"
	f.Parent = workspace
	folder = f
	return f
end

-- one shared update loop, connected only while something plays ------------------
local runs, conn = {}, nil
local function stepAll()
	local now = os.clock()
	for i = #runs, 1, -1 do
		local r = runs[i]
		local u = now - r.t0
		local ended = u >= r.dur or r.ctx.dead
		if not ended then
			local ok, err = pcall(r.fn, u, u / r.dur)
			if not ok then
				warn("[FightFx]", err)
				ended = true
			end
		end
		if ended then
			table.remove(runs, i)
			if r.done then
				local ok, err = pcall(r.done)
				if not ok then warn("[FightFx]", err) end
			end
		end
	end
	if #runs == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end
local function run(ctx, dur: number, fn: (number, number) -> (), done: (() -> ())?)
	table.insert(runs, { t0 = os.clock(), dur = dur, fn = fn, done = done, ctx = ctx })
	if not conn then conn = RunService.PreRender:Connect(stepAll) end
end
local function nop() end
local function after(ctx, s: number, fn: () -> ())
	run(ctx, s, nop, function() if not ctx.dead then fn() end end)
end
FightFx.Run, FightFx.After = run, after

-- part pool ---------------------------------------------------------------------
local free = { Ball = {}, Cylinder = {}, Block = {} }
local function part(ctx, shape: string, color: Color3, size: Vector3, cf: CFrame, tr: number): Part
	local p = table.remove(free[shape])
	if not p or not p.Parent then
		p = Instance.new("Part")
		p.Name = "Fx" .. shape
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Shape = (Enum.PartType :: any)[shape]
		p.Parent = root()
	end
	p.Material = Enum.Material.Neon
	p.LocalTransparencyModifier = ctx.quiet and 1 or 0
	p.Color, p.Size, p.CFrame, p.Transparency = color, size, cf, tr
	return p
end
local function drop(p: Part)
	p.CFrame = HIDE
	p.Transparency = 1
	if p.Parent then table.insert(free[p.Shape.Name], p) end
end

-- slash arcs: a bent Beam between two attachments --------------------------------
local freeArcs = {}
local function arc(ctx, cf: CFrame, color: Color3, size: number, dur: number)
	if ctx.quiet then return end
	local a = table.remove(freeArcs)
	if not a or not a.part.Parent then
		local p = Instance.new("Part")
		p.Name = "Arc"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Transparency, p.Size = 1, V(0.2, 0.2, 0.2)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = p, p
		local beams = {}
		for i = 1, 2 do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = a0, a1
			b.FaceCamera, b.LightEmission, b.LightInfluence, b.Segments = true, 1, 0, 14
			b.Parent = p
			beams[i] = b
		end
		p.Parent = root()
		a = { part = p, a0 = a0, a1 = a1, b = beams }
	end
	a.part.CFrame = cf
	a.b[1].Color, a.b[2].Color = ColorSequence.new(color), ColorSequence.new(WHITE)
	for _, b in a.b do b.Enabled = true end
	run(ctx, dur, function(_, k)
		local r = size * (0.7 + 0.5 * k)
		-- attachment X axis = curve tangent: leaves the left end and reaches the right end through -Z (forward)
		a.a0.CFrame = CFrame.new(-r, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		a.a1.CFrame = CFrame.new(r, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
		for i, b in a.b do
			b.CurveSize0, b.CurveSize1 = r * 1.1, r * 1.1
			local w = size * (i == 1 and 0.34 or 0.12) * (1 - k)
			b.Width0, b.Width1 = w, w
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, k * 0.8), NumberSequenceKeypoint.new(1, 1) })
		end
	end, function()
		for _, b in a.b do b.Enabled = false end
		if a.part.Parent then table.insert(freeArcs, a) end
	end)
end

-- Vfx shortcuts that respect ctx.quiet ---------------------------------------------
local function impact(ctx, ...) if not ctx.quiet then Vfx.impact(...) end end
local function burst(ctx, ...) if not ctx.quiet then Vfx.burst(...) end end
local function ring(ctx, ...) if not ctx.quiet then Vfx.ring(...) end end
local function glow(ctx, ...) if not ctx.quiet then Vfx.light(...) end end
FightFx.Impact = impact

-- soft copy of the actor's big parts, fading out (afterimage)
function FightFx.Ghost(ctx, offset: CFrame?, color: Color3?, dur: number?)
	if ctx.quiet then return end
	local base = ctx.actor.cap.base
	local parts = {}
	for _, src in ipairs(ctx.actor:ghostParts()) do
		local cf = offset and (base * offset) * base:ToObjectSpace(src.CFrame) or src.CFrame
		table.insert(parts, part(ctx, "Block", color or ctx.color, src.Size * 0.96, cf, 0.74))
	end
	run(ctx, dur or 0.3, function(_, k)
		for _, p in parts do p.Transparency = 0.74 + 0.26 * k end
	end, function()
		for _, p in parts do drop(p) end
	end)
end

local function flat(v: Vector3): Vector3
	local f = V(v.X, 0, v.Z)
	return f.Magnitude > 1e-3 and f.Unit or V(0, 0, -1)
end
-- cylinder from a to b
local function stick(p: Part, a: Vector3, b: Vector3, w: number)
	local d = b - a
	local len = math.max(d.Magnitude, 0.05)
	p.Size = V(len, w, w)
	p.CFrame = CFrame.lookAlong((a + b) / 2, d.Magnitude > 1e-3 and d.Unit or V(0, 0, -1), math.abs(d.Unit.Y) > 0.98 and Vector3.xAxis or Vector3.yAxis) * CFrame.Angles(0, math.pi / 2, 0)
end
-- frame whose Y axis points along dir (what Vfx.ring wants)
local function facing(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAlong(pos, dir, math.abs(dir.Unit.Y) > 0.98 and Vector3.xAxis or Vector3.yAxis) * CFrame.Angles(math.pi / 2, 0, 0)
end
local function count(n: number): number
	return Vfx.low() and math.max(1, math.ceil(n * 0.5)) or n
end

-- blocks ------------------------------------------------------------------------------
local B = {}

-- from: "hands" "hand" "eyes" "finger" "ground" "sky"; pull = energy drawn out of the foe; sweep = side swing in studs
function B.beam(ctx, d, hit)
	local col = d.color or ctx.color
	local w = (d.w or 1.2) * ctx.scale
	local eyes = d.from == "eyes"
	local n = eyes and 2 or 1
	local outer, inner = {}, {}
	for i = 1, n do
		outer[i] = part(ctx, "Cylinder", col, V(0.1, 0.1, 0.1), HIDE, 0.2)
		inner[i] = part(ctx, "Cylinder", WHITE, V(0.1, 0.1, 0.1), HIDE, 0.05)
	end
	local head = part(ctx, "Ball", col, V(0.1, 0.1, 0.1), HIDE, 0.15)
	local landed, nextTick, nextRing = false, 0.16, 0.05
	run(ctx, d.dur or 0.7, function(u, k)
		local grow = math.clamp(u / 0.1, 0, 1)
		local fade = math.clamp((k - 0.72) / 0.28, 0, 1)
		local t = ctx.target
		local a = ctx.actor:muzzle(d.from or "hands")
		local side = flat(t - a):Cross(Vector3.yAxis)
		if d.sweep then t += side * math.sin((k - 0.5) * math.pi) * d.sweep end
		local tip = t + (t - a).Unit * 1.2 * ctx.scale
		if d.from == "ground" then a, tip = V(t.X, ctx.ground, t.Z), V(t.X, ctx.ground + 12 * ctx.scale, t.Z) end
		if d.from == "sky" then a, tip = t + V(0, 22, 0), V(t.X, ctx.ground, t.Z) end
		local b = a:Lerp(tip, math.max(grow, 0.02))
		if d.pull then
			local h = a
			a, b = t, t:Lerp(h, math.max(grow, 0.02))
		end
		local ww = w * (1 - fade) * (1 + 0.08 * math.sin(u * 60)) + 0.05
		for i = 1, n do
			local o = eyes and side * (i == 1 and 0.22 or -0.22) * ctx.scale or Vector3.zero
			stick(outer[i], a + o, b + o, ww)
			stick(inner[i], a + o, b + o, ww * 0.55)
			outer[i].Transparency, inner[i].Transparency = 0.42 + 0.58 * fade, 0.05 + 0.95 * fade
		end
		local hd = eyes and 0.5 or ww * 1.12
		head.Size, head.CFrame, head.Transparency = V(hd, hd, hd), CFrame.new(d.pull and b or a), 0.4 + 0.6 * fade
		if d.spiral and u > nextRing and fade == 0 then
			nextRing = u + 0.07
			ring(ctx, facing(a:Lerp(b, (u * 3) % 1), b - a), d.spiral, w * 1.5, 0.25, 0.3)
		end
		if not landed and grow >= 1 then
			landed = true
			glow(ctx, ctx.target, col, 20, 4, 0.6)
			hit(ctx.target, d.k or 0.8)
		elseif landed and u > nextTick and fade == 0 then
			nextTick = u + 0.14
			burst(ctx, "streak", ctx.target, col, 4, 1)
			hit(ctx.target, 0.15)
		end
	end, function()
		for i = 1, n do
			drop(outer[i])
			drop(inner[i])
		end
		drop(head)
	end)
end

-- from: "over" (above own head) | "hand" | "above" (above the foe); charge and travel in seconds
function B.orb(ctx, d, hit)
	local col = d.color or ctx.color
	local size = (d.size or 2.4) * ctx.scale
	local charge, travel = d.charge or 0.35, d.travel or 0.2
	local ball = part(ctx, "Ball", col, V(0.1, 0.1, 0.1), HIDE, 0.35)
	local core = part(ctx, "Ball", d.dark and Color3.new(0, 0, 0) or WHITE, V(0.1, 0.1, 0.1), HIDE, 0)
	local start
	run(ctx, charge + travel, function(u)
		local at
		if d.from == "above" then at = ctx.target + V(0, 8 * ctx.scale, 0)
		elseif d.from == "hand" then at = ctx.actor:muzzle("hand")
		else at = ctx.actor:muzzle("over") + V(0, size * 0.5, 0) end
		local s = size * math.clamp(u / charge, 0.05, 1) * (1 + 0.06 * math.sin(u * 45))
		if u > charge then
			start = start or at
			local k = (u - charge) / travel
			at = start:Lerp(ctx.target, k * k)
		end
		ball.Size, ball.CFrame = V(s, s, s), CFrame.new(at)
		core.Size, core.CFrame = V(s, s, s) * 0.6, CFrame.new(at)
	end, function()
		drop(ball)
		drop(core)
		if ctx.dead then return end
		impact(ctx, ctx.target, col, 1)
		ring(ctx, CFrame.new(ctx.target.X, ctx.ground + 0.2, ctx.target.Z), col, size * 2.2, 0.5)
		burst(ctx, "ember", ctx.target, col, count(14), 1.2)
		hit(ctx.target, d.k or 1)
	end)
end

-- from: "hand" | "sky" | "halo" (behind own back); curve = side bend in studs; blade = long thin shots
function B.volley(ctx, d, hit)
	local n, gap = count(d.n or 6), d.gap or 0.07
	local span = (d.n or 6) - 1
	if n > 1 then gap = gap * span / (n - 1) end -- fewer shots on weak devices, same length
	local col, col2 = d.color or ctx.color, d.color2 or d.color or ctx.color
	for i = 1, n do
		after(ctx, (i - 1) * gap, function()
			local c = i % 2 == 0 and col2 or col
			local r1, r2 = math.sin(i * 12.9), math.cos(i * 7.3)
			local a
			if d.from == "sky" then a = ctx.target + V(r1 * 5, 13, r2 * 5)
			elseif d.from == "halo" then a = ctx.actor:muzzle("over") + V(r1 * 3.5, r2 * 1.5 + 1, 0) * ctx.scale
			else a = ctx.actor:muzzle(i % 2 == 0 and "handL" or "hand") end
			local to = ctx.target + V(r1, r2, r1 * r2) * (d.spread or 0.7) * ctx.scale
			local curve = d.curve or 0
			local bend = flat(to - a):Cross(Vector3.yAxis) * curve * r1 + V(0, curve * 0.5 * r2, 0)
			local s = (d.size or 0.7) * ctx.scale
			local p = part(ctx, d.blade and "Block" or "Ball", c, V(s, s, s), HIDE, 0.05)
			local prev = a
			run(ctx, d.travel or 0.2, function(_, k)
				local pos = a:Lerp(to, k) + bend * math.sin(k * math.pi)
				if d.blade then p.Size = V(s * 0.35, s * 0.35, s * 4) end
				local dir = pos - prev
				p.CFrame = dir.Magnitude > 1e-3 and CFrame.lookAt(pos, pos + dir) or CFrame.new(pos)
				prev = pos
			end, function()
				drop(p)
				if ctx.dead then return end
				local last = i == n
				impact(ctx, to, c, last and 0.8 or 0.25)
				hit(to, last and (d.k or 0.8) or 0.25)
			end)
		end)
	end
end

function B.ball(ctx, d, hit)
	B.volley(ctx, { n = 1, size = d.size or 1.1, color = d.color, travel = d.travel or 0.16, spread = 0, k = d.k }, hit)
end

function B.disc(ctx, d, hit)
	local n = d.n or 1
	local col = d.color or ctx.color
	local s = (d.size or 2.2) * ctx.scale
	for i = 1, n do
		local p = part(ctx, "Cylinder", col, V(0.08, s, s), HIDE, 0.1)
		local side = n == 1 and 0 or (i == 1 and 1 or -1)
		local landed, a = false, nil
		run(ctx, d.dur or 0.42, function(u, k)
			a = a or ctx.actor:muzzle("hand")
			local dir = flat(ctx.target - a)
			local out = ctx.target + dir * 4 * ctx.scale
			-- two discs swing out to both sides and cross inside the foe (k = 0.62)
			local swing = side * math.sin((k / 0.62) * math.pi) * 2.6 * ctx.scale
			p.CFrame = CFrame.new(a:Lerp(out, k) + dir:Cross(Vector3.yAxis) * swing) * CFrame.Angles(0, u * 40, math.pi / 2 + side * 0.35)
			if not landed and k >= 0.62 then
				landed = true
				impact(ctx, ctx.target, col, 0.8)
				arc(ctx, CFrame.lookAlong(ctx.target, dir) * CFrame.Angles(0, 0, side * 0.35), col, s, 0.25)
				hit(ctx.target, i == n and (d.k or 0.8) or 0.4)
			end
		end, function() drop(p) end)
	end
end

-- fan: the cuts turn around the foe; cross: two tilted cuts; else left and right
function B.slash(ctx, d, hit)
	local n, gap = d.n or 1, d.gap or 0.08
	local col = d.color or ctx.color
	for i = 1, n do
		after(ctx, (i - 1) * gap, function()
			local dir = flat(ctx.target - ctx.actor.cap.base.Position)
			local roll = i % 2 == 0 and 0.6 or -0.5
			if d.fan then roll = (i - 1) / n * math.pi elseif d.cross then roll = i % 2 == 0 and 0.8 or -0.8 end
			arc(ctx, CFrame.lookAlong(ctx.target - dir * 0.6, dir) * CFrame.Angles(0, 0, roll), col, (d.size or 2.6) * ctx.scale, 0.24)
			local last = i == n
			impact(ctx, ctx.target, col, last and 0.8 or 0.3)
			hit(ctx.target, last and (d.k or 0.8) or 0.3)
		end)
	end
end

-- circle the foe with afterimages, one hit per stop
function B.rush(ctx, d, hit)
	local n, gap = d.n or 4, d.gap or 0.1
	for i = 1, n do
		after(ctx, (i - 1) * gap, function()
			FightFx.Ghost(ctx, nil, d.color, 0.28)
			local last = i == n
			ctx.actor:warp(last and 0 or (i % 2 == 0 and -1 or 1) * (0.6 + 0.5 * i))
			impact(ctx, ctx.target, d.color or ctx.color, last and 0.8 or 0.4)
			hit(ctx.target, last and (d.k or 0.8) or 0.35)
		end)
	end
end

-- to: "behind" | "front" | "home"
function B.blink(ctx, d, _hit)
	local col = d.color or ctx.color
	FightFx.Ghost(ctx, nil, col, 0.25)
	burst(ctx, "streak", ctx.actor:muzzle("chest"), col, 8, 1)
	ctx.actor:warp(d.to == "behind" and math.pi or 0, d.to == "home")
	burst(ctx, "streak", ctx.actor:muzzle("chest"), col, 8, 1)
end

function B.quake(ctx, d, hit)
	local col = d.color or ctx.color
	local r = (d.r or 6) * ctx.scale
	local c = d.on == "self" and ctx.actor.cap.base.Position or ctx.target
	local g = V(c.X, ctx.ground + 0.15, c.Z)
	if not ctx.quiet then Vfx.blast(g, col, r) end
	local rocks = {}
	local n = count(d.rocks or 6)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local p = part(ctx, "Block", Color3.fromRGB(120, 108, 98), V(0.8, 0.8, 0.8) * ctx.scale * (0.7 + 0.3 * math.sin(i * 5)), HIDE, 0)
		p.Material = Enum.Material.Slate
		rocks[i] = { p, V(math.cos(a), 0, math.sin(a)) * r * 0.55, a }
	end
	run(ctx, 0.65, function(_, k)
		for _, q in rocks do
			q[1].CFrame = CFrame.new(g + q[2] * (0.5 + 0.6 * k) + V(0, math.sin(k * math.pi) * r * 0.45, 0)) * CFrame.Angles(k * 5, q[3], k * 4)
			q[1].Transparency = math.max(0, (k - 0.7) / 0.3)
		end
	end, function()
		for _, q in rocks do drop(q[1]) end
	end)
	hit(ctx.target, d.k or 0.9)
end

-- mode: "burst" (grows and pops) | "close" (shrinks on the foe) | "shield" (stands); on = "self" or the foe; silent = no hit
function B.dome(ctx, d, hit)
	local col = d.color or ctx.color
	local r, dur, mode = (d.r or 5) * ctx.scale, d.dur or 0.5, d.mode or "burst"
	local p = part(ctx, "Ball", col, V(0.1, 0.1, 0.1), HIDE, 0.45)
	p.Material = Enum.Material.ForceField
	local core = part(ctx, "Ball", col, V(0.1, 0.1, 0.1), HIDE, 0.8)
	local function center(): Vector3
		return d.on == "self" and ctx.actor:muzzle("chest") or ctx.target
	end
	run(ctx, dur, function(u, k)
		local s, tr
		if mode == "close" then s, tr = r * 2 * (1 - 0.75 * k * k), 0.2
		elseif mode == "shield" then s, tr = r * 2 * math.clamp(u / 0.12, 0, 1), 0.2 + 0.1 * math.sin(u * 30)
		else s, tr = r * 2 * (1 - (1 - k) ^ 3), 0.1 + 0.8 * k end
		s = math.max(s, 0.1)
		local cf = CFrame.new(center()) * CFrame.Angles(0, u * 3, 0)
		p.Size, p.CFrame, p.Transparency = V(s, s, s), cf, tr
		core.Size, core.CFrame, core.Transparency = V(s, s, s) * 0.96, cf, 0.75 + 0.25 * k
	end, function()
		drop(p)
		drop(core)
		if ctx.dead then return end
		local c = center()
		ring(ctx, CFrame.new(c), col, r * 1.6, 0.4)
		if d.silent then return end
		burst(ctx, "spark", c, col, count(16), 1.3)
		glow(ctx, c, col, 22, 5, 0.35)
		hit(ctx.target, d.k or 1)
	end)
end

-- small ghosts fly off, circle the foe and pop on it
function B.clones(ctx, d, hit)
	local n, dur = d.n or 3, d.dur or 0.7
	local col = d.color or WHITE
	for i = 1, n do
		after(ctx, (i - 1) * 0.12, function()
			local ball = part(ctx, "Ball", col, V(1.5, 1.5, 1.5) * ctx.scale, HIDE, 0.15)
			local tail = part(ctx, "Ball", col, V(0.9, 0.9, 0.9) * ctx.scale, HIDE, 0.35)
			FightFx.Ghost(ctx, CFrame.new((i - (n + 1) / 2) * 2.2 + (n == 1 and 2 or 0), 0, 0.6), col, 0.5)
			local a0 = i / n * math.pi * 2
			local from = ctx.actor:muzzle("chest")
			local prev
			run(ctx, dur, function(_, k)
				local a = a0 + k * 7
				local rr = 3.6 * ctx.scale * (1 - k * k)
				local pos = ctx.target + V(math.cos(a) * rr, math.sin(a * 1.7) * 0.8 + (1 - k) * 1.4, math.sin(a) * rr)
				pos = from:Lerp(pos, math.clamp(k / 0.25, 0, 1))
				ball.CFrame = CFrame.new(pos)
				tail.CFrame = CFrame.new(prev or pos)
				prev = pos
			end, function()
				drop(ball)
				drop(tail)
				if ctx.dead then return end
				impact(ctx, ctx.target, col, i == n and 0.9 or 0.5)
				hit(ctx.target, i == n and (d.k or 0.9) or 0.4)
			end)
		end)
	end
end

-- the air around both fighters turns grey, then every hit lands at once
function B.timestop(ctx, d, hit)
	local mid = ctx.target:Lerp(ctx.actor:muzzle("chest"), 0.5)
	local p = part(ctx, "Ball", Color3.fromRGB(150, 155, 165), V(0.1, 0.1, 0.1), CFrame.new(mid), 0.4)
	p.Material = Enum.Material.ForceField
	ring(ctx, CFrame.new(mid), WHITE, 9 * ctx.scale, 0.3)
	run(ctx, d.dur or 0.4, function(u)
		local s = math.max(18 * ctx.scale * math.clamp(u / 0.08, 0, 1), 0.1)
		p.Size = V(s, s, s)
	end, function()
		drop(p)
		if ctx.dead then return end
		for i = 1, d.hits or 5 do
			local o = V(math.sin(i * 9), math.cos(i * 5), math.sin(i * 4)) * 1.1 * ctx.scale
			impact(ctx, ctx.target + o, d.color or ctx.color, i == 1 and 0.9 or 0.35)
		end
		hit(ctx.target, d.k or 1)
	end)
end

-- the fist goes into one rift and comes out of another behind the foe
function B.rift(ctx, d, hit)
	local col = d.color or ctx.color
	local dir = flat(ctx.target - ctx.actor.cap.base.Position)
	local near = ctx.actor:muzzle("chest") + dir * 1.8 * ctx.scale -- where the straight arm ends
	local far = ctx.target + dir * 2.6 * ctx.scale
	local s = 2.6 * ctx.scale
	local discs = {}
	for i, at in { near + dir * 0.8 * ctx.scale, far } do
		local face = CFrame.lookAlong(at, dir) * CFrame.Angles(0, math.pi / 2, 0)
		discs[i] = { part(ctx, "Cylinder", col, V(0.06, 0.1, 0.1), face, 0.1), part(ctx, "Cylinder", Color3.new(0, 0, 0), V(0.1, 0.1, 0.1), face, 0) }
	end
	local fist = part(ctx, "Ball", d.fist or WHITE, V(1.1, 1.1, 1.1) * ctx.scale, HIDE, 0)
	local landed = false
	run(ctx, d.dur or 0.6, function(u, k)
		local o = math.clamp(u / 0.12, 0, 1) * (1 - math.clamp((k - 0.8) / 0.2, 0, 1))
		for _, q in discs do
			q[1].Size = V(0.06, s * o + 0.05, s * o + 0.05)
			q[2].Size = V(0.1, s * 0.8 * o + 0.05, s * 0.8 * o + 0.05)
		end
		local f = math.clamp((u - 0.16) / 0.1, 0, 1) * (1 - math.clamp((u - 0.36) / 0.12, 0, 1))
		fist.CFrame = f > 0 and CFrame.new(far:Lerp(ctx.target, f)) or HIDE
		if not landed and u >= 0.26 then
			landed = true
			impact(ctx, ctx.target, col, 1)
			hit(ctx.target, d.k or 1)
		end
	end, function()
		for _, q in discs do
			drop(q[1])
			drop(q[2])
		end
		drop(fist)
	end)
end

-- three growing rings from the fighter to the foe
function B.pulse(ctx, d, hit)
	local col = d.color or ctx.color
	for i = 0, 2 do
		after(ctx, i * 0.05, function()
			local a = ctx.actor:muzzle(d.from or "hand")
			ring(ctx, facing(a:Lerp(ctx.target, (i + 1) / 3), ctx.target - a), col, (1.2 + i * 0.7) * ctx.scale, 0.28, 0.35)
			if i == 2 then
				impact(ctx, ctx.target, col, d.k or 0.8)
				hit(ctx.target, d.k or 0.8)
			end
		end)
	end
end

FightFx.Kinds = B
function FightFx.Play(ctx, block, hit: (Vector3, number) -> ())
	local fn = B[block.kind]
	if not fn then
		warn("[FightFx] unknown block " .. tostring(block.kind))
		return
	end
	local name = SOUND[block.kind]
	if name and typeof(ctx.target) == "Vector3" and not block.silent and not ctx.quiet then
		GameAudio.sfx(name, { pos = ctx.target, vol = 0.5, world = true })
	end
	local ok, err = pcall(fn, ctx, block, hit)
	if not ok then warn("[FightFx] " .. block.kind, err) end
end

-- effects still running (for leak checks)
function FightFx.Active(): number
	return #runs
end

return FightFx
