-- ModuleScript: ReplicatedStorage/Shared/Cutscene/EvolutionThemes (yalnız client)
-- EvolutionCutscene üçün 7 özəl səhnə. Hansı evolution hansı səhnədir: EvolutionConfig.List[*].theme / .color.
--   Rage (qızıl qəzəb), Ritual (tanrı ritualı), Silver (gümüş sükut), Dark (qaranlıq güc), Unleash (açılan güc),
--   Candy (Majin əriməsi), Cocoon (kristal barama)
-- Sahələr (hamısı istəyə bağlı; DEFAULT = köhnə səhnə, Fusion onu işlədir):
--   charge / peak   başlıq yazıları            flames, bolts, shake, boom, flash, aura   çarpanlar (1 = köhnə)
--   rocks, flicker  true/false                 fade(t) -> 0..1  köhnə bədənin görünməsi  glow  bədənin parıltı rəngi
--   cc = { b, c, s, tint }  ColorCorrection    time = { {real, hekayə}, ... }  ağır çəkiliş (axırı eyni qalmalıdır)
--   pose(t, K) -> poza, spin                   cam(t, K) -> pos, look (partlayışa qədər)
--   build(ctx) / update(ctx, t, dt) / burst(ctx)
-- ctx: S (səhnə CFrame), sc (ölçü), color, lift (stud), st (səhnənin öz vəziyyəti), part, tween, sound, bolt, ui
local M = {}

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local TAU = math.pi * 2

-- EvolutionCutscene zaman cədvəli ilə eyni
local CHARGE, PEAK, OVER, BURST = 1.4, 3.6, 4.6, 5.6

local function seg(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function rnd(a: number, b: number): number
	return a + math.random() * (b - a)
end

local POSE = {
	-- baş aşağı, qollar sallanır
	calm = { pel = V(0, -0.06, 0), pelR = V(0, 0, 0), chest = V(-0.08, 0, 0), head = V(-0.35, 0, 0),
		uaR = V(0.05, 0, 0.2), laR = V(0.25, 0, 0), uaL = V(0.05, 0, -0.2), laL = V(0.25, 0, 0),
		fR = V(0.6, 0.65, 0), fL = V(-0.6, 0.65, 0), frR = V(0, -0.2, 0), frL = V(0, 0.2, 0) },
	-- havada, qollar açıq, üz göyə
	ascend = { pel = V(0, 0.05, 0), pelR = V(0.05, 0, 0), chest = V(0.18, 0, 0), head = V(0.32, 0, 0),
		uaR = V(0.2, 0, 0.95), laR = V(0.3, 0, 0), uaL = V(0.2, 0, -0.95), laL = V(0.3, 0, 0),
		fR = V(0.42, 0.72, 0.12), fL = V(-0.42, 0.95, -0.15), frR = V(-0.6, 0, 0), frL = V(-0.6, 0, 0) },
	-- əllər başda, əyilib
	clutch = { pel = V(0, -0.6, 0), pelR = V(0, 0, 0), chest = V(-0.45, 0, 0), head = V(-0.4, 0, 0),
		uaR = V(2.2, 0, -0.15), laR = V(1.9, 0, -0.5), uaL = V(2.2, 0, 0.15), laL = V(1.9, 0, 0.5),
		fR = V(1.1, 0.65, 0), fL = V(-1.1, 0.65, 0), frR = V(0, -0.3, 0), frL = V(0, 0.3, 0) },
	-- əriyir: gövdə çökür
	sag = { pel = V(0, -1.2, 0), pelR = V(0, 0, 0), chest = V(-0.75, 0, 0.1), head = V(-0.6, 0, 0.15),
		uaR = V(0.75, 0, 0.1), laR = V(0.15, 0, 0), uaL = V(0.75, 0, -0.1), laL = V(0.15, 0, 0),
		fR = V(0.7, 0.65, -0.3), fL = V(-0.7, 0.65, 0.3), frR = V(0, -0.2, 0), frL = V(0, 0.2, 0) },
}

local function emitter(ctx, size: Vector3, props)
	local p = ctx.part({ Size = size, CFrame = ctx.S * CFrame.new(0, 3.2 * ctx.sc, 0), Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.LightEmission = 1
	e.Rate = 0
	e.Shape = Enum.ParticleEmitterShape.Sphere
	for k, v in pairs(props) do (e :: any)[k] = v end
	e.Parent = p
	return e, p
end

local function groundDisc(ctx, color: Color3, d: number, tr: number): BasePart
	return ctx.part({ Shape = Enum.PartType.Cylinder, Size = V(0.12, d, d), Color = color, Transparency = tr,
		CFrame = ctx.S * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2) })
end

M.DEFAULT = { flames = 1, bolts = 1, shake = 1, boom = 1, flash = 1, aura = 1, rocks = true, flicker = true, glow = WHITE }

---------------------------------------------------------------- 1. Qızıl qəzəb: göy qaralır, göydən ildırım vurur
M.Rage = {
	charge = "RAGE IS RISING...", peak = "AAAAAAHHHHH!!",
	flames = 1.4, bolts = 1.3, shake = 1.25,
	cc = { b = -0.16, c = 0.28, s = -0.1, tint = RGB(255, 236, 200) },
}
local function strike(ctx, r0: number, r1: number)
	local a, r = rnd(0, TAU), rnd(r0, r1) * ctx.sc
	local foot = ctx.S * V(math.cos(a) * r, 0, math.sin(a) * r)
	local sky = foot + V(rnd(-10, 10), 46, rnd(-10, 10))
	local mid = sky:Lerp(foot, 0.5) + V(rnd(-5, 5), 0, rnd(-5, 5))
	ctx.bolt(sky, mid, ctx.color, 0.35)
	ctx.bolt(mid, foot, WHITE, 0.3)
	local spot = ctx.part({ Shape = Enum.PartType.Ball, Size = V(1, 1, 1), Position = foot, Color = ctx.color, Transparency = 0.2 })
	ctx.tween(spot, 0.3, { Size = V(6, 1, 6) * ctx.sc, Transparency = 1 })
	task.delay(0.35, spot.Destroy, spot)
end
function M.Rage.update(ctx, t: number, dt: number)
	if t < CHARGE + 0.3 or t > BURST then return end
	local k = seg(t, CHARGE, BURST)
	if math.random() < (1 + 6 * k * k) * dt then
		strike(ctx, 5, 13)
		ctx.sound("boom", 0.35, rnd(1.1, 1.5))
		ctx.ui.tint.BackgroundColor3 = ctx.color
		ctx.ui.tint.BackgroundTransparency = 0.72
		ctx.tween(ctx.ui.tint, 0.25, { BackgroundTransparency = 0.94 })
	end
end
function M.Rage.burst(ctx)
	for _ = 1, 7 do strike(ctx, 4, 16) end
end

---------------------------------------------------------------- 2. Tanrı ritualı: 5 işıq dövrə vurur, enerjisini verir
M.Ritual = {
	charge = "FIVE HEARTS, ONE LIGHT", peak = "GOD KI AWAKENS",
	flames = 0.5, bolts = 0, shake = 0.15, boom = 0.6, flash = 0.75, rocks = false, flicker = false,
	cc = { b = -0.08, c = 0.12, s = 0.15, tint = RGB(255, 214, 205) },
}
function M.Ritual.pose(t: number, K)
	local p = K.lerp(K.GUARD, POSE.calm, smooth(seg(t, 0.6, CHARGE)))
	return K.lerp(p, POSE.ascend, smooth(seg(t, PEAK - 0.4, OVER))), 0
end
function M.Ritual.cam(t: number)
	local a = -0.75 + 0.75 * smooth(seg(t, 0, BURST))
	local r = 19 - 5 * smooth(seg(t, CHARGE, BURST))
	return V(math.sin(a) * r, 6.5 - 2.5 * smooth(seg(t, CHARGE, BURST)), -math.cos(a) * r), V(0, 3.6, 0)
end
function M.Ritual.build(ctx)
	ctx.st.orbs = {}
	for i = 1, 5 do
		local orb = ctx.part({ Shape = Enum.PartType.Ball, Size = V(1, 1, 1) * 0.9 * ctx.sc, Color = ctx.color:Lerp(WHITE, 0.45), Transparency = 1,
			CFrame = ctx.S })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = orb, ctx.aura -- aura topu bədənin mərkəzindədir
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(ctx.color, WHITE)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Width0, beam.Width1 = 0, 0
		beam.Transparency = NumberSequence.new(0.25)
		beam.Parent = orb
		ctx.st.orbs[i] = { part = orb, beam = beam, a = (i - 1) / 5 * TAU }
	end
	ctx.st.disc = groundDisc(ctx, ctx.color, 1, 1)
end
function M.Ritual.update(ctx, t: number, dt: number)
	if not ctx.st.orbs then return end
	local show, give = smooth(seg(t, 0.7, CHARGE + 0.4)), smooth(seg(t, PEAK, OVER))
	local r = (6.2 - 4.8 * smooth(seg(t, OVER, BURST))) * ctx.sc
	for i, o in ipairs(ctx.st.orbs) do
		o.a += dt * (0.7 + 3.2 * give)
		local h = (3.1 + math.sin(t * 2 + i) * 0.35) * ctx.sc + ctx.lift * give
		o.part.CFrame = ctx.S * CFrame.new(math.cos(o.a) * r, h, math.sin(o.a) * r)
		o.part.Transparency = 1 - show * 0.95
		local w = 0.55 * give * ctx.sc
		o.beam.Width0, o.beam.Width1 = w * 0.6, w
	end
	local d = 13 * show * ctx.sc
	ctx.st.disc.Size = V(0.12, math.max(d, 0.1), math.max(d, 0.1))
	ctx.st.disc.Transparency = 1 - 0.3 * show
end
function M.Ritual.burst(ctx)
	for _, o in ipairs(ctx.st.orbs) do o.part:Destroy() end
	ctx.tween(ctx.st.disc, 0.8, { Transparency = 1 })
	ctx.st.orbs = nil
end

---------------------------------------------------------------- 3. Gümüş sükut: səs yox, rəng yox, ağır çəkiliş
M.Silver = {
	charge = ". . .", peak = "THE BODY MOVES ON ITS OWN",
	flames = 0.15, bolts = 0.1, shake = 0, boom = 0.3, flash = 0.85, aura = 0.8, rocks = true, flicker = false, silent = true,
	cc = { b = -0.05, c = 0.18, s = -0.9, tint = RGB(222, 232, 255) },
	time = { { 0, 0 }, { 1.2, 1.4 }, { 2.7, 3.6 }, { 5.6, 5.6 }, { 10.6, 10.6 } },
}
function M.Silver.pose(t: number, K)
	local p = K.lerp(K.GUARD, POSE.calm, smooth(seg(t, 0.6, CHARGE + 0.3)))
	return K.lerp(p, POSE.ascend, smooth(seg(t, OVER - 0.2, BURST))), 0
end
function M.Silver.cam(t: number)
	if t < PEAK then -- üzə yavaş yaxınlaşma
		return V(1.6, 4.6, -12):Lerp(V(0.7, 4.9, -5.2), smooth(seg(t, 0.4, PEAK))), V(0, 4.7, 0)
	end
	return V(-3, 1.4, -10):Lerp(V(-1, 2.2, -13), smooth(seg(t, PEAK, BURST))), V(0, 4.2, 0)
end
function M.Silver.build(ctx)
	local steam = emitter(ctx, V(3, 5, 3) * ctx.sc, {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(RGB(235, 242, 255)), LightEmission = 0.6, Shape = Enum.ParticleEmitterShape.Box,
		Size = NumberSequence.new(0.8 * ctx.sc, 2.6 * ctx.sc), Lifetime = NumberRange.new(1.2, 2),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.75), NumberSequenceKeypoint.new(1, 1) }),
		Speed = NumberRange.new(1, 2.5), SpreadAngle = Vector2.new(15, 15), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25) })
	ctx.st.steam, ctx.st.beat = steam, 0
end
function M.Silver.update(ctx, t: number)
	ctx.st.steam.Rate = t < BURST and 16 * smooth(seg(t, CHARGE, PEAK)) or 8
	-- ürək döyüntüsü: tək səs və yerdə nazik halqa
	if t > CHARGE and t < BURST and t - ctx.st.beat > 0.75 then
		ctx.st.beat = t
		ctx.sound("ping", 0.25, 0.35)
		local d = groundDisc(ctx, ctx.color, 2, 0.6)
		ctx.tween(d, 1.1, { Size = V(0.05, 22 * ctx.sc, 22 * ctx.sc), Transparency = 1 })
		task.delay(1.2, d.Destroy, d)
	end
end

---------------------------------------------------------------- 4. Qaranlıq güc: başını tutur, yer işıqlı çatlarla yarılır
M.Dark = {
	charge = "DARK POWER TAKES HOLD", peak = "NO TURNING BACK!!",
	flames = 1.2, bolts = 1.1, shake = 1.3,
	cc = { b = -0.2, c = 0.3, s = -0.25, tint = RGB(236, 205, 255) },
}
function M.Dark.pose(t: number, K)
	local p = K.lerp(K.GUARD, POSE.clutch, smooth(seg(t, 0.8, CHARGE + 0.4)))
	if t > CHARGE + 0.4 and t < PEAK then -- əzab: gövdə yellənir
		p.chest += V(0, math.sin(t * 5) * 0.18, math.sin(t * 7) * 0.1)
	end
	p = K.lerp(p, K.SCREAM, smooth(seg(t, PEAK, PEAK + 0.2)))
	return K.lerp(p, K.EVO.curl, smooth(seg(t, OVER + 0.2, OVER + 0.7))), math.pi * 2 * seg(t, OVER, BURST) ^ 2
end
function M.Dark.build(ctx)
	ctx.st.cracks = {}
	for i = 1, 9 do
		local a = i / 9 * TAU + rnd(-0.25, 0.25)
		local at, len = 1.2, 0
		for j = 1, 4 do -- hər çat 4 əyri hissədir
			len = rnd(2, 3.2)
			local p0 = V(math.cos(a) * at, 0.07, math.sin(a) * at)
			a += rnd(-0.28, 0.28)
			at += len
			local p1 = V(math.cos(a) * at, 0.07, math.sin(a) * at)
			local w0, w1 = ctx.S * (p0 * ctx.sc), ctx.S * (p1 * ctx.sc)
			local seg0 = ctx.part({ Size = V(0.1, 0.06, 0.1), Color = ctx.color, Transparency = 1, CFrame = CFrame.lookAt(w0, w1) })
			table.insert(ctx.st.cracks, { part = seg0, a = w0, b = w1, w = (0.62 - j * 0.12) * ctx.sc, at = CHARGE + 0.5 + (j - 1) * 0.65 + rnd(0, 0.3) })
		end
	end
	ctx.st.smoke = emitter(ctx, V(9, 1, 9) * ctx.sc, {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(RGB(45, 14, 60), RGB(12, 6, 20)), LightEmission = 0,
		Shape = Enum.ParticleEmitterShape.Box, Size = NumberSequence.new(1.2 * ctx.sc, 3.4 * ctx.sc), Lifetime = NumberRange.new(0.9, 1.6),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(10, 10), Rotation = NumberRange.new(0, 360) })
	ctx.st.smoke.Parent.CFrame = ctx.S * CFrame.new(0, 0.5, 0)
end
function M.Dark.update(ctx, t: number)
	local fade = smooth(seg(t, BURST + 0.6, BURST + 2.6))
	for _, c in ipairs(ctx.st.cracks) do
		local k = smooth(seg(t, c.at, c.at + 0.35))
		if k > 0 then
			local tip = c.a:Lerp(c.b, k)
			local d = (tip - c.a).Magnitude
			c.part.Size = V(c.w * (1 - 0.7 * fade), 0.06, math.max(d, 0.05))
			c.part.CFrame = CFrame.lookAt((c.a + tip) / 2, c.b)
			c.part.Transparency = math.min(1, 0.12 + 0.12 * math.sin(t * 9 + c.at * 5) + fade)
		end
	end
	ctx.st.smoke.Rate = t < BURST and 26 * smooth(seg(t, CHARGE, PEAK)) or 0
end

---------------------------------------------------------------- 5. Açılan güc: hər şey içəri çəkilir, bir an sükut, sonra partlayış
M.Unleash = {
	charge = "HIDDEN POWER IS GATHERING", peak = "HOLD IT... HOLD IT...",
	flames = 0.1, bolts = 0.25, shake = 0.5, boom = 1.4, aura = 0.35, rocks = false, flicker = false,
	cc = { b = -0.1, c = 0.2, s = 0, tint = RGB(235, 240, 255) },
}
function M.Unleash.pose(t: number, K)
	local p = K.lerp(K.GUARD, K.EVO.cross, smooth(seg(t, 0.7, CHARGE + 0.2)))
	return K.lerp(p, K.EVO.curl, smooth(seg(t, OVER, OVER + 0.45))), 0
end
function M.Unleash.build(ctx)
	ctx.st.pull = emitter(ctx, V(22, 22, 22) * ctx.sc, {
		Color = ColorSequence.new(ctx.color, WHITE), ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Size = NumberSequence.new(0.7 * ctx.sc, 0.15),
		Lifetime = NumberRange.new(0.6, 0.75), Speed = NumberRange.new(15 * ctx.sc, 17 * ctx.sc), SpreadAngle = Vector2.new(0, 0) })
	ctx.st.core = ctx.part({ Shape = Enum.PartType.Ball, Size = V(0.2, 0.2, 0.2), Color = WHITE, Transparency = 1, CFrame = ctx.S })
	ctx.st.ringAt = 0
end
function M.Unleash.update(ctx, t: number)
	if t >= BURST then return end
	local hush = t > BURST - 0.45 -- partlayışdan əvvəl tam sükut
	ctx.st.pull.Rate = hush and 0 or 140 * smooth(seg(t, CHARGE, PEAK))
	local at = ctx.S * CFrame.new(0, 4 * ctx.sc + ctx.lift, 0)
	ctx.st.pull.Parent.CFrame = at
	local s = (0.4 + 2 * smooth(seg(t, CHARGE, OVER)) - 1.5 * smooth(seg(t, OVER + 0.2, BURST - 0.1))) * ctx.sc * (1 + 0.12 * math.sin(t * 26))
	ctx.st.core.Size = V(s, s, s)
	ctx.st.core.CFrame = at * CFrame.new(0, 0, -0.9 * ctx.sc)
	ctx.st.core.Transparency = 1 - 0.7 * smooth(seg(t, CHARGE, PEAK))
	-- yığılan halqalar
	if t > CHARGE and not hush and t - ctx.st.ringAt > 0.5 - 0.3 * seg(t, CHARGE, OVER) then
		ctx.st.ringAt = t
		local d = groundDisc(ctx, ctx.color, 24 * ctx.sc, 1)
		ctx.tween(d, 0.55, { Size = V(0.12, 1, 1), Transparency = 0.55 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.56, d.Destroy, d)
	end
end
function M.Unleash.burst(ctx)
	ctx.st.pull.Rate = 0
	ctx.st.core:Destroy()
	for i = 1, 3 do
		local shell = ctx.part({ Shape = Enum.PartType.Ball, Size = V(3, 3, 3), Color = ctx.color, Material = Enum.Material.ForceField, Transparency = 0,
			CFrame = ctx.S * CFrame.new(0, 4 * ctx.sc, 0) })
		ctx.tween(shell, 0.6 + i * 0.35, { Size = V(1, 1, 1) * (20 + i * 18) * ctx.sc, Transparency = 1 })
	end
end

---------------------------------------------------------------- 6. Majin: bədən əriyir, çəhrayı kütlədən yeni forma çıxır
M.Candy = {
	charge = "THE BODY IS MELTING...", peak = "ONLY PURE EVIL REMAINS",
	flames = 0, bolts = 0.2, shake = 0.4, boom = 0.8, flash = 0.6, aura = 0, rocks = false, flicker = false,
	cc = { b = -0.05, c = 0.15, s = 0.2, tint = RGB(255, 222, 240) },
}
function M.Candy.pose(t: number, K)
	local p = K.lerp(K.GUARD, POSE.sag, smooth(seg(t, CHARGE, PEAK)))
	return p, 0
end
function M.Candy.fade(t: number): number
	return 1 - smooth(seg(t, PEAK - 0.5, PEAK + 0.35))
end
function M.Candy.build(ctx)
	ctx.st.blobs = {}
	for i = 1, 22 do
		ctx.st.blobs[i] = { part = ctx.part({ Shape = Enum.PartType.Ball, Size = V(0.1, 0.1, 0.1), Color = ctx.color:Lerp(WHITE, rnd(0, 0.18)),
			Material = Enum.Material.SmoothPlastic, Reflectance = 0.06, Transparency = 1, CFrame = ctx.S }),
			a = rnd(0, TAU), body = rnd(1, 5.6), r = rnd(0.2, 1), s = rnd(1, 1.9), at = CHARGE + rnd(0.1, 1.6), ph = rnd(0, TAU), up = rnd(-1, 1) }
	end
end
function M.Candy.update(ctx, t: number)
	if not ctx.st.blobs then return end
	local gather = smooth(seg(t, PEAK + 0.1, OVER))
	for _, b in ipairs(ctx.st.blobs) do
		local k = smooth(seg(t, b.at, b.at + 0.7))
		-- 1) bədəndən yerə axır 2) ortada bir kürəyə yığılır və qaynayır
		local drip = V(math.cos(b.a) * (b.r + 1.7 * k), b.body * (1 - k) + 0.35, math.sin(b.a) * (b.r + 1.7 * k))
		local wob = 1 + 0.35 * seg(t, OVER, BURST)
		local sa = b.a + t * 1.6
		local ball = V(math.cos(sa) * (1 - math.abs(b.up) * 0.6), b.up * 1.25, math.sin(sa) * (1 - math.abs(b.up) * 0.6)) * wob
			* (1 + 0.16 * math.sin(t * 9 + b.ph))
		local pos = drip:Lerp(ball + V(0, 3.2, 0), gather) * ctx.sc + V(0, ctx.lift * gather, 0)
		local s = b.s * (0.35 + 0.65 * k) * (1 + 0.45 * gather) * ctx.sc
		b.part.Size = V(s, s, s)
		b.part.CFrame = ctx.S * CFrame.new(pos)
		b.part.Transparency = 1 - smooth(seg(t, b.at, b.at + 0.2))
	end
end
function M.Candy.burst(ctx)
	for _, b in ipairs(ctx.st.blobs) do
		local p = b.part
		local dir = V(math.cos(b.a), rnd(0.1, 0.9), math.sin(b.a))
		ctx.tween(p, 0.8, { CFrame = p.CFrame + dir * rnd(9, 18) * ctx.sc, Size = V(0.2, 0.2, 0.2), Transparency = 1 })
	end
	ctx.st.blobs = nil
end

---------------------------------------------------------------- 7. Barama: kristal lövhələr bədəni örtür, çatlayır, qırılır
M.Cocoon = {
	charge = "A COCOON IS FORMING", peak = "IT'S CRACKING...",
	flames = 0.3, bolts = 0.5, shake = 0.7, boom = 1.1, aura = 0.5, rocks = false, flicker = false,
	cc = { b = -0.1, c = 0.22, s = 0.05, tint = RGB(255, 244, 222) },
}
function M.Cocoon.pose(t: number, K)
	return K.lerp(K.GUARD, K.EVO.kneel, smooth(seg(t, 0.75, CHARGE + 0.3))), 0
end
function M.Cocoon.fade(t: number): number
	return 1 - smooth(seg(t, PEAK - 0.2, PEAK + 0.1)) -- barama bağlananda içəridəki görünmür
end
function M.Cocoon.build(ctx)
	ctx.st.plates = {}
	local rows, cols = 7, 9
	local RX, RY = 2.7, 4.1 -- yumurta radiusu (sc vahidində)
	for i = 1, rows do
		local phi = -math.pi / 2 + (i - 0.5) / rows * math.pi
		local y, r = math.sin(phi) * RY, math.cos(phi) * RX
		for j = 1, cols do
			local a = (j + (i % 2) * 0.5) / cols * TAU
			local n = V(math.cos(a) * math.cos(phi) / RX, math.sin(phi) / RY, math.sin(a) * math.cos(phi) / RX).Unit
			local pos = V(math.cos(a) * r, y + 3.7, math.sin(a) * r)
			local rel = CFrame.lookAt(pos * ctx.sc, (pos + n) * ctx.sc) * CFrame.Angles(0, 0, rnd(-0.12, 0.12))
			local size = V(r * TAU / cols * 1.16 + 0.1, RY * math.pi / rows * 1.05, 0.4) * ctx.sc
			local p = ctx.part({ Size = size, Material = Enum.Material.Glass, Color = ctx.color:Lerp(i % 2 == 0 and WHITE or Color3.new(), rnd(0, 0.16)),
				Reflectance = 0.12, Transparency = 1, CFrame = ctx.S * rel })
			table.insert(ctx.st.plates, { part = p, rel = rel, n = n, color = p.Color, at = CHARGE + 0.2 + (i - 1) * 0.24 + rnd(0, 0.18), crack = rnd(PEAK + 0.3, BURST) })
		end
	end
end
function M.Cocoon.update(ctx, t: number)
	if not ctx.st.plates then return end
	local swell = 0.10 * smooth(seg(t, OVER, BURST)) * (1 + math.sin(t * 30) * 0.4)
	for _, p in ipairs(ctx.st.plates) do
		local k = smooth(seg(t, p.at, p.at + 0.3))
		local out = ((1 - k) * 5 + swell * 6) * ctx.sc
		p.part.CFrame = ctx.S * CFrame.new(0, ctx.lift, 0) * (p.rel + p.n * out)
		p.part.Transparency = 1 - k * 0.94
		if t > p.crack and not p.lit then -- çat: lövhə içəridən işıqlanır
			p.lit = true
			p.part.Material = Enum.Material.Neon
			p.part.Color = p.color:Lerp(WHITE, 0.55)
		end
	end
	if t > PEAK and t - (ctx.st.tick or 0) > 0.28 then
		ctx.st.tick = t
		ctx.sound("ping", 0.35, rnd(1.6, 2.4))
	end
end
function M.Cocoon.burst(ctx)
	for _, p in ipairs(ctx.st.plates) do
		local w = ctx.S:VectorToWorldSpace(p.n)
		ctx.tween(p.part, rnd(0.7, 1.1), { CFrame = (p.part.CFrame + w * rnd(12, 24) * ctx.sc) * CFrame.Angles(rnd(-3, 3), rnd(-3, 3), rnd(-3, 3)), Transparency = 1 })
	end
	ctx.st.plates = nil
end

-- DEFAULT dəyərləri doldurulur
for name, th in pairs(M) do
	if type(th) == "table" and name ~= "DEFAULT" then
		for k, v in pairs(M.DEFAULT) do
			if th[k] == nil then th[k] = v end
		end
	end
end

function M.Get(name: string?)
	local th = name and M[name]
	return type(th) == "table" and th or M.DEFAULT
end

-- real saniyə -> hekayə saniyəsi (ağır çəkiliş)
function M.Story(theme, real: number): number
	local pts = theme.time
	if not pts then return real end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		if real <= b[1] then return a[2] + (real - a[1]) / (b[1] - a[1]) * (b[2] - a[2]) end
	end
	return real
end

return M
