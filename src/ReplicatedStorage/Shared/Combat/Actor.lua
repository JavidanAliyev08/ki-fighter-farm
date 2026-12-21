-- ModuleScript: ReplicatedStorage/Shared/Combat/Actor (client only)
-- Moves one fighter or foe model (FighterRig v2): living stance, attacks, signature moves, hit reaction, fall, entrance.
--   Actor.adopt(model, fighterId, uid?)  a pad model built by the server; Actor:release() gives it back to FighterIdle
--   Actor.new(model, styleId)            a local model (foe, stage, squad); Actor:destroy() also destroys the model
--   actor:attack(target, onHit?, onContact?) -> seconds until the main hit       style combo
--   actor:ability(target, onHit?, onContact?) -> boolean                          signature move (false = has none)
--   actor:play(moveName, { target, approach, rate, onContact, cut })               one move
--   actor:hurt(dir, strength)  actor:fall(dir, onDone)  actor:enter("drop"|"warp"|"walk", onDone)  actor:leave(onDone)
-- target = world position of the foe's chest. onHit(pos, strength 0..1) runs at every landing, onContact once at the main hit.
local Shared = script.Parent.Parent
local Rig = require(Shared:WaitForChild("FighterRig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx")) :: any
local Loop = require(script.Parent:WaitForChild("ActorLoop"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local Styles = require(script.Parent:WaitForChild("Styles"))
local Abilities = require(script.Parent:WaitForChild("Abilities"))
local FightFx = require(script.Parent:WaitForChild("FightFx"))

local V = Vector3.new
local FIELDS = Rig.Fields
local HAND_R, HAND_L = V(1.33, 2.3, -0.1), V(-1.33, 2.3, -0.1)
local CHAIN = 0.07 -- light hit cancels into the next move this long after its contact
local GAP = 2.6 -- distance kept when a block warps the fighter around the foe
local rng = Random.new()

local Actor = {}
Actor.__index = Actor

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function flat(v: Vector3, fallback: Vector3): Vector3
	local f = V(v.X, 0, v.Z)
	return f.Magnitude > 1e-3 and f.Unit or fallback
end
local function copy(p)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = p[f] end
	return out
end

-- take in every part of the model that is not known yet; new parts still stand in the rest pose at the origin
function Actor:collect()
	local cap = self.cap
	local base = cap.base
	cap.base = self.origin
	Rig.AddParts(cap, self.model)
	cap.base = base
	-- aura, floor rings and other parts without a bone: they follow when the fighter leaves its place
	for _, d in ipairs(self.model:GetDescendants()) do
		if d:IsA("BasePart") and not cap.known[d] and not self.extraKnown[d] and d ~= self.model.PrimaryPart
			and d.Name ~= "LimbTrail" and d.Name ~= "HumanoidRootPart" and d.Anchored then
			self.extraKnown[d] = true
			table.insert(self.extras, d)
			table.insert(self.extraRel, self.origin:ToObjectSpace(d.CFrame))
		end
	end
	self.ghosts, self.armed = nil, nil
	if self.fade > 0 then
		for _, d in ipairs(self.model:GetDescendants()) do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = self.fade end
		end
	end
end

local function build(model: Model, style, fighterId: string?, own: boolean)
	local shared = Loop.Rigs[model]
	local cap = shared and shared.cap or Rig.Capture(model)
	if not cap then return nil end
	local now = os.clock()
	local self = setmetatable({
		model = model, fighterId = fighterId, style = style, cap = cap, scale = cap.scale, own = own,
		origin = cap.base, home = cap.base, root = cap.base, color = model:GetAttribute("KiColor") or Color3.fromRGB(120, 200, 255),
		ph = rng:NextNumber(0, math.pi * 2), hop = rng:NextNumber() < style.bounce, hopOff = false,
		shared = shared, pose = shared and copy(shared.cur) or copy(Rig.GuardPose()), solved = {}, frames = {},
		queue = {}, drawn = 0, born = now, restT = now, fade = 0, ctxs = {},
	}, Actor)
	self.rest = copy(self.pose)
	Rig.Solve(self.pose, self.solved)
	self.extras, self.extraCF, self.extraRel, self.extraKnown = {}, {}, {}, {}
	self:collect()
	-- a model from the server can arrive in pieces: parts that come later join on the next frame
	self.addConn = model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and d.Name ~= "LimbTrail" then self.more = true end
	end)
	Loop.Add(self)
	return self
end

function Actor.adopt(model: Model, fighterId: string, uid: string?)
	local a = build(model, Styles.Of(fighterId), fighterId, false)
	if a then a.uid = uid end
	return a
end

function Actor.new(model: Model, styleId: string)
	return build(model, Styles.List[styleId] or Styles.Of(styleId), model:GetAttribute("FighterId"), true)
end

-- points on the body, world space ----------------------------------------------------
function Actor:muzzle(kind: string): Vector3
	local cap, s = self.cap, self.solved
	local function at(bone: string, p: Vector3): Vector3
		return cap.base * ((s[bone] * p) * cap.scale)
	end
	if kind == "hand" or kind == "finger" then return at("LArmR", HAND_R + V(0, -0.5, 0)) end
	if kind == "handL" then return at("LArmL", HAND_L + V(0, -0.5, 0)) end
	if kind == "hands" then return (at("LArmR", HAND_R) + at("LArmL", HAND_L)) / 2 end
	if kind == "eyes" then return at("Head", V(0, 5.95, -0.75)) end
	if kind == "over" then return at("Head", V(0, 8, 0)) end
	return at("Chest", V(0, 4.4, 0))
end

-- the 9 biggest solid body parts, for afterimages
function Actor:ghostParts(): { BasePart }
	if self.ghosts and self.ghosts[1] and self.ghosts[1].Parent then return self.ghosts end
	local list = {}
	for _, p in ipairs(self.cap.parts) do
		if p.Transparency < 0.5 and p.Size.Magnitude < 5 * self.scale then table.insert(list, p) end
	end
	table.sort(list, function(a, b) return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z end)
	self.ghosts = table.move(list, 1, math.min(9, #list), 1, {})
	return self.ghosts
end

function Actor:setFade(k: number) -- 0 = solid, 1 = gone
	if math.abs(self.fade - k) < 0.02 and not (k == 0 or k == 1) or self.fade == k then return end
	self.fade = k
	for _, d in ipairs(self.model:GetDescendants()) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = k end
	end
end

-- fully out of sight: parts, particles, lights and labels (a hatched fighter waits for its reveal)
function Actor:hide(on: boolean)
	self.hidden = on
	self:setFade(on and 1 or 0)
	self.muted = self.muted or {}
	if on then
		for _, d in ipairs(self.model:GetDescendants()) do
			if (d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BillboardGui") or d:IsA("Highlight") or d:IsA("Beam") or d:IsA("Sparkles") or d:IsA("Trail")) and d.Enabled then
				d.Enabled = false
				self.muted[d] = true
			end
		end
	else
		for d in pairs(self.muted) do
			if d.Parent then d.Enabled = true end
		end
		self.muted = {}
	end
end

-- limb trails and the ki blade (made on first use) -------------------------------------
function Actor:trail(kind: string, on: boolean)
	self.trails = self.trails or {}
	local t = self.trails[kind]
	if not t then
		if not on then return end
		local p = Instance.new("Part")
		p.Name = "LimbTrail"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		local blade = kind == "B"
		p.Material, p.Color = Enum.Material.Neon, self.color:Lerp(Color3.new(1, 1, 1), 0.45)
		local len = (blade and 3.2 or 0.2) * self.scale
		p.Size = V(0.13 * self.scale, len, 0.13 * self.scale)
		p.Transparency = 1
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		local w = blade and 1.5 * self.scale or self.style.trail * 0.5 * self.scale
		a0.Position, a1.Position = V(0, w, 0), V(0, -w, 0)
		a0.Parent, a1.Parent = p, p
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(self.color:Lerp(Color3.new(1, 1, 1), 0.5), self.color)
		tr.Transparency = NumberSequence.new(0.25, 1)
		tr.WidthScale = NumberSequence.new(1, 0.3)
		tr.Lifetime, tr.LightEmission, tr.LightInfluence, tr.FaceCamera = 0.18, 0.9, 0, not blade
		tr.Enabled = false
		tr.Parent = p
		p.Parent = self.model
		t = { part = p, trail = tr, kind = kind }
		self.trails[kind] = t
	end
	t.trail.Enabled = on
	t.on = on
	if kind == "B" then t.part.Transparency = (on and not self:hasWeapon()) and 0.05 or 1 end
end

function Actor:hasWeapon(): boolean
	if self.armed == nil then
		self.armed = false
		for i, b in ipairs(self.cap.bones) do
			if b == "LArmR" and self.cap.parts[i].Parent ~= self.model then self.armed = true break end
		end
	end
	return self.armed
end

-- a new place to stand (farm battles stand beside the middle of the pad); release() still goes back to the origin
function Actor:setHome(cf: CFrame)
	self.home = cf
	self:glide(cf, 0.35)
end

-- take over place and pose from the actor of the old model (server rebuilt the same fighter)
function Actor:inherit(old)
	self.root, self.mv, self.ph, self.hop = old.root, nil, old.ph, old.hop
	for _, f in ipairs(FIELDS) do self.pose[f] = old.pose[f] end
	self.rest, self.restT = copy(old.pose), os.clock()
	if (self.root.Position - self.home.Position).Magnitude > 0.05 then self:glide(self.home, 0.25) end
	self:step(os.clock(), true)
end

-- root movement -------------------------------------------------------------------------
function Actor:glide(to: CFrame, dur: number, delay: number?)
	self.mv = { from = self.root, to = to, t0 = os.clock() + (delay or 0), dur = math.max(dur, 0.01) }
end

-- jump next to the current foe, turned by angle around it (0 = the side it came from); toHome = back to its own place
function Actor:warp(angle: number, toHome: boolean?)
	self.mv = nil
	if toHome or not self.target then
		self.root = self:faced(self.home.Position)
		return
	end
	local dir = flat(self.home.Position - self.target, V(0, 0, 1))
	local d = CFrame.Angles(0, angle, 0):VectorToWorldSpace(dir)
	local at = V(self.target.X, self.home.Y, self.target.Z) + d * GAP * self.scale
	self.root = CFrame.lookAlong(at, -d)
end

function Actor:faced(pos: Vector3): CFrame
	local look = self.target and flat(self.target - pos, self.home.LookVector) or self.home.LookVector
	return CFrame.lookAlong(pos, look)
end

-- moves ---------------------------------------------------------------------------------
local probe, probeSolved = {}, {}
function Actor:play(name: string, o)
	o = o or {}
	local m = Moves.Get(name)
	if not m or self.gone then return end
	if self.act then self:trail(self.act.trailKind, false) end
	local now = os.clock()
	local rate = o.rate or self.style.rate
	if o.target then self.target = o.target end
	local act = { m = m, t0 = now, rate = rate, from = copy(self.pose), onContact = o.onContact, cut = o.cut, fired = false }
	act.trailKind = m.trail == "blade" and "B" or m.limb
	local approach = o.approach or "stay"
	if self.target then
		if m.limb and approach ~= "stay" then
			-- where must the feet be so that the striking limb is on the target at the contact moment
			local stance = Styles.Pose(self.style, now + m.contact / rate, self.ph, false)
			Moves.Pose(m, m.contact, stance, act.from, probe)
			local limb = Moves.LimbPoint(m.limb, Rig.Solve(probe, probeSolved)) * self.scale
			local dir = flat(self.target - self.root.Position, self.root.LookVector)
			local rot = CFrame.lookAlong(Vector3.zero, dir)
			local off = rot * V(limb.X, 0, limb.Z)
			local dest = rot + V(self.target.X - off.X, self.home.Y, self.target.Z - off.Z)
			local tc = m.contact / rate
			act.dest = dest
			if approach == "blink" then
				act.blinkAt = tc * 0.45
				self.blinked = true
			elseif approach == "dash" then
				self:glide(dest, tc * 0.5, tc * 0.45)
				act.ghosts = now + tc * 0.5
			else
				self:glide(dest, tc * 0.9)
			end
		else
			self:glide(self:faced(self.root.Position), 0.12)
		end
	end
	self.act = act
end

function Actor:context()
	local ctx = { actor = self, target = self.target, ground = self.home.Y, color = self.color, scale = self.scale,
		quiet = not VisualSettings.FxAllowed(self.model), dead = false }
	table.insert(self.ctxs, ctx)
	if #self.ctxs > 6 then table.remove(self.ctxs, 1) end
	return ctx
end

-- style combo: light hits, then the main one
function Actor:attack(target: Vector3, onHit, onContact): number
	if self.gone then return 0 end
	local s = self.style
	self.target = target
	self.queue, self.ab = {}, nil
	local ctx = self:context()
	local strike = onHit or function() end
	local eta, rate = 0, s.rate
	local function add(name: string, main: boolean, first: boolean)
		local m = Moves.Get(name)
		local shot = s.shots and s.shots[name]
		local approach = shot and "stay" or (first and (s.approach == "stay" and "dash" or s.approach) or "step")
		local e = { name = name, o = { target = target, approach = approach, rate = rate } }
		local done = false
		local function final()
			if main and not done then
				done = true
				if onContact then onContact() end
			end
		end
		if shot then
			local travel = shot == "volley" and 0.63 or shot == "beam" and 0.1 or shot == "pulse" and 0.1 or 0.16
			e.o.onContact = function()
				ctx.target = self.target or target
				FightFx.Play(ctx, { kind = shot, n = shot == "volley" and 6 or nil, w = 1.1, size = main and 1.2 or 0.7, gap = 0.085, k = main and 1 or 0.3 }, function(pos, k)
					strike(pos, main and k or 0.3)
					if k >= 1 then final() end
				end)
			end
			eta += m.contact / rate + (main and travel or CHAIN)
		else
			e.o.onContact = function()
				local pos = self.target or target
				FightFx.Impact(ctx, pos, self.color, main and 0.75 or 0.3)
				strike(pos, main and m.push or 0.3)
				final()
			end
			eta += m.contact / rate + (main and 0 or m.stop + CHAIN)
		end
		if not main then e.o.cut = m.contact + CHAIN * rate end
		table.insert(self.queue, e)
	end
	for i = 1, s.hits do add(s.light[(i - 1) % #s.light + 1], false, i == 1) end
	add(s.main[rng:NextInteger(1, #s.main)], true, s.hits == 0)
	self:next()
	return eta
end

function Actor:next()
	local e = table.remove(self.queue, 1)
	if e then
		self:play(e.name, e.o)
		return
	end
	self.act, self.rest, self.restT = nil, copy(self.pose), os.clock()
	if self.ab then return end
	if self.blinked and (self.root.Position - self.home.Position).Magnitude > 2 then
		FightFx.Ghost(self:context(), nil, nil, 0.22)
		self.root, self.mv = self.home, nil
	else
		self:glide(self.home, 0.28)
	end
	self.blinked = false
end

function Actor:ability(target: Vector3, onHit, onContact): boolean
	local def = Abilities.Of(self.fighterId)
	if not def or self.gone then return false end
	self.target, self.queue = target, {}
	local done = false
	local ab = { def = def, t0 = os.clock(), mi = 1, bi = 1, ctx = self:context() }
	ab.hit = function(pos: Vector3, k: number)
		if onHit then onHit(pos, k) end
		if k >= 1 then ab.finish() end
	end
	ab.finish = function()
		if done then return end
		done = true
		if onContact then onContact() end
	end
	-- blocks run in time order
	ab.blocks = table.clone(def.blocks)
	table.sort(ab.blocks, function(x, y) return x.at < y.at end)
	self.ab = ab
	return true
end

-- reactions --------------------------------------------------------------------------------
function Actor:hurt(dir: Vector3, strength: number)
	self.hit = { t0 = os.clock(), dir = flat(dir, -self.root.LookVector), k = math.clamp(strength, 0, 1) }
end

function Actor:fall(dir: Vector3, onDone)
	if self.gone then return end
	self:stop()
	self.gone = { t0 = os.clock(), dir = flat(dir, -self.root.LookVector), from = self.root, onDone = onDone, dur = 0.45 }
end

function Actor:enter(kind: string, onDone)
	self.intro = { kind = kind, t0 = os.clock(), dur = kind == "drop" and 0.5 or kind == "walk" and 0.6 or 0.35, onDone = onDone }
	if kind ~= "walk" then self:setFade(1) end
	if kind == "warp" and VisualSettings.FxAllowed(self.model) then Vfx.burst("streak", self.home.Position + V(0, 3 * self.scale, 0), self.color, 10, 1.2) end
end

function Actor:leave(onDone)
	if self.gone then return end
	self:stop()
	self.gone = { t0 = os.clock(), up = true, from = self.root, onDone = onDone, dur = 0.35 }
	if VisualSettings.FxAllowed(self.model) then Vfx.burst("streak", self.home.Position + V(0, 3 * self.scale, 0), self.color, 10, 1.2) end
end

-- cancel everything that is running (effects too)
function Actor:stop()
	for _, c in self.ctxs do c.dead = true end
	self.ctxs, self.queue, self.ab, self.mv = {}, {}, nil, nil
	if self.act then self:trail(self.act.trailKind, false) end
	self.act, self.rest, self.restT = nil, copy(self.pose), os.clock()
end

local function clearTrails(self)
	for _, t in pairs(self.trails or {}) do t.part:Destroy() end
	self.trails = nil
end

-- give a pad model back to FighterIdle, at home and without a jump in the pose
function Actor:release()
	self:stop()
	self.addConn:Disconnect()
	if self.more then self:collect() end
	clearTrails(self)
	self:setFade(0)
	self.cap.base = self.origin
	for i, p in ipairs(self.extras) do
		if p.Parent then p.CFrame = self.origin * self.extraRel[i] end
	end
	if self.shared then
		for _, f in ipairs(FIELDS) do
			self.shared.cur[f] = self.pose[f]
			self.shared.vel[f] = Vector3.zero
		end
	end
	Loop.Remove(self)
end

function Actor:destroy()
	self:stop()
	self.addConn:Disconnect()
	clearTrails(self)
	Loop.Remove(self)
	self.cap.base = self.origin
	if self.own then self.model:Destroy() end
end

-- one frame --------------------------------------------------------------------------------
function Actor:step(now: number, draw: boolean)
	if not self.model.Parent then
		self:stop()
		Loop.Remove(self)
		return
	end
	if self.more then
		self.more = false
		self:collect()
		self.wasAway = true
		if self.hidden then self:hide(true) end
	elseif self.freeze and now < self.freeze then
		return
	end
	local pose, style = self.pose, self.style
	local stance = Styles.Pose(style, now, self.ph, self.hop and not self.act)

	local ab = self.ab
	if ab then
		local u = now - ab.t0
		local mv = ab.def.moves[ab.mi]
		if mv and u >= mv[1] then
			ab.mi += 1
			self:play(mv[2], { approach = mv[3], rate = 1 })
		end
		while ab.blocks[ab.bi] and u >= ab.blocks[ab.bi].at do
			local bl = ab.blocks[ab.bi]
			ab.bi += 1
			FightFx.Play(ab.ctx, bl, ab.hit)
		end
		if u >= ab.def.dur then
			self.ab = nil
			ab.finish()
			self.blinked = true
			self.queue = {}
			self:next()
		end
	end

	local act = self.act
	local spin = 0
	if act then
		local m = act.m
		local u = (now - act.t0) * act.rate
		if act.blinkAt and now - act.t0 >= act.blinkAt then
			act.blinkAt = nil
			FightFx.Ghost(self:context(), nil, nil, 0.22)
			self.root, self.mv = act.dest, nil
		end
		if act.ghosts and now >= act.ghosts then
			act.ghosts = not act.fired and now + 0.05 or nil
			if act.ghosts then FightFx.Ghost(self:context(), nil, nil, 0.16) end
		end
		local hitNow = not act.fired and u >= m.contact
		if hitNow then u = m.contact end
		if act.trailKind then self:trail(act.trailKind, u > m.contact - 0.1 and u < m.contact + 0.1) end
		if m.spin and u < m.contact then spin = m.spin * math.pi * 2 * ease(u / m.contact) end
		Moves.Pose(m, math.min(u, m.dur), stance, act.from, pose)
		if hitNow then
			act.fired = true
			if act.dest then self.root, self.mv = act.dest, nil end
			if m.stop > 0 then
				self.freeze = now + m.stop
				act.t0 = now - m.contact / act.rate + m.stop
			end
		end
		self.contactNow = hitNow and act or nil
		if u >= (act.cut or m.dur) and not hitNow then
			self:trail(act.trailKind, false)
			self:next()
		end
	else
		local k = ease((now - self.restT) / 0.2)
		for _, f in ipairs(FIELDS) do pose[f] = self.rest[f]:Lerp(stance[f], k) end
	end

	local mv = self.mv
	if mv and now >= mv.t0 then
		local k = (now - mv.t0) / mv.dur
		self.root = mv.from:Lerp(mv.to, ease(k))
		if k >= 1 then self.mv = nil end
	end
	local base = self.root * CFrame.Angles(0, spin, 0)

	local hit = self.hit
	if hit then
		local u = now - hit.t0
		if u > 0.45 then
			self.hit = nil
		else
			local e = math.exp(-u * 7) * math.sin(math.min(u * 22, math.pi * 0.5 + u * 4)) * hit.k
			local front = self.root.LookVector:Dot(hit.dir) < 0 and 1 or -1
			pose.chest += V(0.55 * e * front, 0.2 * e, 0)
			pose.head += V(0.5 * e * front, 0, 0.15 * e)
			pose.uaR += V(0, 0, 0.6 * e)
			pose.uaL -= V(0, 0, 0.6 * e)
			base += hit.dir * 1.5 * e * self.scale
		end
	end

	local intro = self.intro
	if intro then
		local u = now - intro.t0
		if intro.kind == "drop" then
			local k = math.clamp(u / 0.26, 0, 1)
			base += V(0, 18 * (1 - k * k), 0)
			self:setFade(u < 0.04 and 1 or 0)
			if k >= 1 then
				if not intro.landed then
					intro.landed = true
					if VisualSettings.FxAllowed(self.model) then Vfx.blast(self.home.Position + V(0, 0.15, 0), self.color, 4 * self.scale) end
				end
				local c = math.sin(math.clamp((u - 0.26) / 0.24, 0, 1) * math.pi)
				pose.pel += V(0, -0.9 * c, 0)
				pose.chest += V(-0.45 * c, 0, 0)
			end
		elseif intro.kind == "walk" then
			local k = math.clamp(u / intro.dur, 0, 1)
			base += -self.home.LookVector * 7 * self.scale * (1 - k)
			local w = math.sin(u * 14) * (1 - k * k)
			pose.fR += V(0, math.max(0, w) * 0.5, -w * 0.8)
			pose.fL += V(0, math.max(0, -w) * 0.5, w * 0.8)
			pose.pel += V(0, math.abs(w) * 0.1, 0)
		else
			self:setFade(1 - math.clamp(u / 0.2, 0, 1))
		end
		if u >= intro.dur then
			self.intro = nil
			self:setFade(0)
			if intro.onDone then task.spawn(intro.onDone) end
		end
	end

	local gone = self.gone
	if gone then
		local k = math.clamp((now - gone.t0) / gone.dur, 0, 1)
		if gone.up then
			base = gone.from + V(0, 3 * k * k * self.scale, 0)
			self:setFade(k)
		else
			local s = self.scale
			local front = gone.from.LookVector:Dot(gone.dir) < 0 and 1 or -1
			base = (gone.from + gone.dir * 6 * k * s + V(0, math.sin(k * math.pi) * 2.2 * s, 0)) * CFrame.Angles(1.45 * ease(k * 1.2) * front, 0, 0)
			pose.uaR, pose.uaL = V(1.9, 0, 0.9), V(1.9, 0, -0.9)
			pose.laR, pose.laL = V(0.3, 0, 0), V(0.3, 0, 0)
			self:setFade(math.clamp((k - 0.6) / 0.4, 0, 1))
		end
		if k >= 1 then
			self:setFade(1)
			Loop.Remove(self)
			if gone.onDone then task.spawn(gone.onDone) end
		end
	end

	local cap = self.cap
	cap.base = base
	Rig.Solve(pose, self.solved)
	if draw then
		self.drawn = now
		if #cap.parts > 0 then
			if now - (self.pruned or 0) > 0.25 then
				self.pruned = now
				for _, p in ipairs(cap.parts) do
					if not p.Parent then
						Rig.Prune(cap)
						self.ghosts = nil
						break
					end
				end
			end
			Rig.Frames(cap, self.solved, self.frames)
			workspace:BulkMoveTo(cap.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local away = (base.Position - self.origin.Position).Magnitude > 0.05
		if (away or self.wasAway) and #self.extras > 0 then
			self.wasAway = away
			local at = away and CFrame.lookAlong(base.Position, flat(self.root.LookVector, V(0, 0, -1))) or self.origin
			for i, rel in ipairs(self.extraRel) do self.extraCF[i] = at * rel end
			workspace:BulkMoveTo(self.extras, self.extraCF, Enum.BulkMoveMode.FireCFrameChanged)
		end
		for _, t in pairs(self.trails or {}) do
			if t.on then
				local bone = (t.kind == "L" and "LArmL") or (t.kind == "FR" and "FootR") or (t.kind == "FL" and "FootL") or (t.kind == "C" and "Chest") or "LArmR"
				local cf = Rig.BoneWorld(cap, self.solved[bone])
				local lp = t.kind == "L" and HAND_L or t.kind == "FR" and Rig.Joints.FootR or t.kind == "FL" and Rig.Joints.FootL
					or t.kind == "C" and V(0, 4.6, -0.6) or t.kind == "B" and HAND_R + V(0, -1.7, 0) or HAND_R
				t.part.CFrame = cf * CFrame.new(lp * cap.scale)
			end
		end
	end

	-- callbacks last, when the body already stands in the contact pose
	local c = self.contactNow
	if c then
		self.contactNow = nil
		local limb = c.m.limb
		if limb then self.lastLimb = cap.base * (Moves.LimbPoint(limb, self.solved) * cap.scale) end
		if c.onContact then c.onContact() end
	end
end

return Actor
