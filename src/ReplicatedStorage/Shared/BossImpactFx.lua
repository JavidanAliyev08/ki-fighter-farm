-- ModuleScript: ReplicatedStorage/Shared/BossImpactFx (client only)
-- Shared anime impact frames, FOV punch, easing/timeline helpers, and upgraded boss skill VFX
-- for Legendary Boss (Broly) and Goku Black / Super Saiyan Rose.
-- Keeps its own ColorCorrection / Bloom / ScreenGui and restores them cleanly so it never
-- fights SkyEvents, TimeChamber, or cutscenes. Respects VisualSettings & Vfx.low().
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = script.Parent
local Vfx = require(Shared:WaitForChild("Vfx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))

local M = {}

local V = Vector3.new
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local AXIS_Y = CFrame.Angles(0, 0, math.pi / 2)
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
-- dark outer shell of Ki effects. Never Glass: Glass hides every transparent part inside / behind it (Ki turns into a black ball)
local SHELL = Enum.Material.SmoothPlastic

local player = Players.LocalPlayer

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

---------------------------------------------------------------- easing curves (smooth anime motion)
M.Ease = {
	linear = function(t: number): number return clamp01(t) end,
	smooth = function(t: number): number t = clamp01(t); return t * t * (3 - 2 * t) end,
	inQuad = function(t: number): number t = clamp01(t); return t * t end,
	outQuad = function(t: number): number t = clamp01(t); return 1 - (1 - t) * (1 - t) end,
	inOutQuad = function(t: number): number
		t = clamp01(t)
		return t < 0.5 and 2 * t * t or 1 - (-2 * t + 2) ^ 2 / 2
	end,
	inCubic = function(t: number): number t = clamp01(t); return t * t * t end,
	outCubic = function(t: number): number t = clamp01(t); return 1 - (1 - t) ^ 3 end,
	inOutCubic = function(t: number): number
		t = clamp01(t)
		return t < 0.5 and 4 * t * t * t or 1 - (-2 * t + 2) ^ 3 / 2
	end,
	inExpo = function(t: number): number
		t = clamp01(t)
		return t <= 0 and 0 or 2 ^ (10 * t - 10)
	end,
	-- explosive anime snap (fast start, crisp settle)
	outExpo = function(t: number): number
		t = clamp01(t)
		return t >= 1 and 1 or 1 - 2 ^ (-10 * t)
	end,
	-- anticipation pullback before moving forward
	inBack = function(t: number): number
		t = clamp01(t)
		local c1, c3 = 1.70158, 2.70158
		return c3 * t * t * t - c1 * t * t
	end,
	-- punchy overshoot then settle
	outBack = function(t: number): number
		t = clamp01(t)
		local c1, c3 = 1.70158, 2.70158
		return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
	end,
	-- snappy punch with subtle overshoot
	snap = function(t: number): number
		t = clamp01(t)
		if t >= 1 then return 1 end
		local e = 1 - 2 ^ (-11 * t)
		local over = math.sin(t * math.pi) * (1 - t) * 0.22
		return e + over
	end,
}

-- Generic keyframe timeline evaluator:
-- keys = { { time = number, pose = T, ease = string?, mouth = number? }, ... }
-- lerpFn(poseA, poseB, k) -> T
function M.evalKeys(keys: { any }, u: number, lerpFn: (any, any, number) -> any)
	local n = #keys
	if n == 0 then return nil, nil end
	if u <= keys[1].time then
		return keys[1].pose, keys[1].mouth
	end
	if u >= keys[n].time then
		return keys[n].pose, keys[n].mouth
	end
	for i = 1, n - 1 do
		local a, b = keys[i], keys[i + 1]
		if u <= b.time then
			local span = math.max(1e-4, b.time - a.time)
			local raw = clamp01((u - a.time) / span)
			local easeFn = M.Ease[b.ease or "smooth"] or M.Ease.smooth
			local k = easeFn(raw)
			local pose = lerpFn(a.pose, b.pose, k)
			local mA, mB = a.mouth, b.mouth
			local mouth = nil
			if mA ~= nil and mB ~= nil then
				mouth = mA + (mB - mA) * clamp01(k)
			else
				mouth = mB or mA
			end
			return pose, mouth
		end
	end
	return keys[n].pose, keys[n].mouth
end

---------------------------------------------------------------- local VFX folder & part helper
local folder: Folder? = nil
local function fxRoot(): Folder
	if folder and folder.Parent then return folder end
	local f = Instance.new("Folder")
	f.Name = "_BossImpactFx"
	f.Parent = workspace
	folder = f
	return f
end

local function part(color: Color3, size: Vector3, cf: CFrame, props: { [string]: any }?): BasePart
	local p = Instance.new((props and props.Class) or "Part") :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	for k, v in pairs(props or {}) do
		if k ~= "Class" then (p :: any)[k] = v end
	end
	p.Parent = fxRoot()
	return p
end

---------------------------------------------------------------- additive FOV kick (cleanly restores)
local fovKicks = {} -- { t0, dur, delta }
local fovConn: RBXScriptConnection? = nil
local fovApplied = 0

local function stepFov()
	local cam = workspace.CurrentCamera
	if not cam then return end
	if cam.CameraType ~= Enum.CameraType.Custom then
		fovApplied = 0
		table.clear(fovKicks)
		if fovConn then fovConn:Disconnect(); fovConn = nil end
		return
	end
	-- undo previous frame's offset so we never drift or fight CharacterAnimFX
	if fovApplied ~= 0 then
		cam.FieldOfView = math.clamp(cam.FieldOfView - fovApplied, 45, 110)
		fovApplied = 0
	end
	local t = os.clock()
	local total = 0
	for i = #fovKicks, 1, -1 do
		local fk = fovKicks[i]
		local k = (t - fk[1]) / fk[2]
		if k >= 1 then
			table.remove(fovKicks, i)
		else
			-- sharp punch in first 15%, smooth exponential ease back
			local env = k < 0.15 and (k / 0.15) or (1 - (k - 0.15) / 0.85) ^ 2
			total += fk[3] * env
		end
	end
	total = math.clamp(total, -14, 18)
	if math.abs(total) > 0.01 then
		cam.FieldOfView = math.clamp(cam.FieldOfView + total, 45, 110)
		fovApplied = total
	elseif #fovKicks == 0 and fovConn then
		fovConn:Disconnect()
		fovConn = nil
	end
end

function M.fovKick(delta: number, dur: number?)
	if not VisualSettings.Get("CameraShake") then return end
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom then return end
	table.insert(fovKicks, { os.clock(), dur or 0.35, delta })
	if not fovConn then
		fovConn = RunService.RenderStepped:Connect(stepFov)
	end
end

---------------------------------------------------------------- anime impact frames (ColorCorrection + Bloom + radial lines)
local impactGui: ScreenGui? = nil
local impactFlash: Frame? = nil
local impactLines: { Frame } = {}
local impactCC: ColorCorrectionEffect? = nil
local impactBloom: BloomEffect? = nil
local impactToken = 0
local lastImpactAt = 0

local function ensureImpactRig()
	if not impactCC or not impactCC.Parent then
		local cc = Lighting:FindFirstChild("KFF_BossImpactCC") :: ColorCorrectionEffect?
		if not cc then
			cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "KFF_BossImpactCC"
			cc.Enabled = false
			cc.Parent = Lighting
		end
		impactCC = cc
	end
	if not impactBloom or not impactBloom.Parent then
		local bl = Lighting:FindFirstChild("KFF_BossImpactBloom") :: BloomEffect?
		if not bl then
			bl = Instance.new("BloomEffect")
			bl.Name = "KFF_BossImpactBloom"
			bl.Threshold = 2.0 -- keep above bright boss mesh faces
			bl.Enabled = false
			bl.Parent = Lighting
		end
		impactBloom = bl
	end
	if not impactGui or not impactGui.Parent then
		local pg = player:FindFirstChild("PlayerGui")
		if not pg then return end
		local g = Instance.new("ScreenGui")
		g.Name = "KFF_BossImpactGui"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 38
		g.Enabled = false
		g.Parent = pg

		local flash = Instance.new("Frame")
		flash.Name = "Flash"
		flash.Size = UDim2.fromScale(1, 1)
		flash.BorderSizePixel = 0
		flash.BackgroundColor3 = WHITE
		flash.BackgroundTransparency = 1
		flash.Parent = g
		impactFlash = flash

		-- 18 radial anime speed/impact lines around the viewport perimeter
		table.clear(impactLines)
		local N = 18
		for i = 1, N do
			local ang = (i - 1) / N * math.pi * 2 + (i % 2) * 0.08
			local line = Instance.new("Frame")
			line.Name = "Line" .. i
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			local dist = 0.44 + (i % 3) * 0.04
			line.Position = UDim2.fromScale(0.5 + math.cos(ang) * dist, 0.5 + math.sin(ang) * dist)
			line.Size = UDim2.fromScale(0.36, 0.005 + (i % 3) * 0.003)
			line.Rotation = math.deg(ang)
			line.BorderSizePixel = 0
			line.BackgroundColor3 = WHITE
			line.BackgroundTransparency = 1
			line.Parent = g
			local grad = Instance.new("UIGradient")
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.45, 0.15),
				NumberSequenceKeypoint.new(1, 0),
			})
			grad.Parent = line
			table.insert(impactLines, line)
		end
		impactGui = g
	end
end

-- tier: "light" | "heavy" | "ultimate"
function M.impactFrame(tier: string, color: Color3?)
	-- Don't interfere with cutscenes
	if player:GetAttribute("CutsceneWalk") == 0 then return end
	if not VisualSettings.Get("MyFX") then return end
	local t = os.clock()
	local cooldown = tier == "ultimate" and 0.12 or (tier == "heavy" and 0.28 or 0.45)
	if t - lastImpactAt < cooldown then return end
	lastImpactAt = t

	ensureImpactRig()
	local cc, bl, gui, flash = impactCC, impactBloom, impactGui, impactFlash
	if not cc or not bl or not gui or not flash then return end

	impactToken += 1
	local my = impactToken
	local col = color or WHITE
	local low = Vfx.low()

	if tier == "light" then
		M.fovKick(4.5, 0.22)
		gui.Enabled = true
		flash.BackgroundColor3 = col:Lerp(WHITE, 0.55)
		flash.BackgroundTransparency = 0.82
		for _, ln in ipairs(impactLines) do ln.BackgroundTransparency = 1 end
		TweenService:Create(flash, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		task.delay(0.18, function()
			if impactToken == my and gui.Parent then gui.Enabled = false end
		end)
		return
	end

	local isUlt = tier == "ultimate"
	M.fovKick(isUlt and 13 or 8, isUlt and 0.55 or 0.32)

	-- Stage 1 (~0.045s): Stark high-contrast anime impact frame (desaturated B&W + bright radial lines)
	gui.Enabled = true
	cc.Enabled = true
	cc.Saturation = -1
	cc.Contrast = isUlt and 1.35 or 0.95
	cc.Brightness = isUlt and 0.22 or 0.14
	cc.TintColor = WHITE:Lerp(col, 0.18)

	if not low then
		bl.Enabled = true
		bl.Intensity = isUlt and 1.2 or 0.8
		bl.Size = isUlt and 36 or 26
		bl.Threshold = 1.85
	end

	flash.BackgroundColor3 = WHITE
	flash.BackgroundTransparency = isUlt and 0.55 or 0.72
	for i, ln in ipairs(impactLines) do
		ln.BackgroundColor3 = (i % 3 == 0) and BLACK or WHITE
		ln.BackgroundTransparency = isUlt and 0.12 or 0.35
	end

	-- Stage 2 (~0.045s after Stage 1): Color-inverted / vivid accent impact frame
	task.delay(isUlt and 0.055 or 0.042, function()
		if impactToken ~= my then return end
		cc.Saturation = isUlt and 0.75 or 0.45
		cc.Contrast = isUlt and 0.65 or 0.35
		cc.Brightness = isUlt and -0.14 or -0.06
		cc.TintColor = col:Lerp(WHITE, 0.35)
		flash.BackgroundColor3 = col
		flash.BackgroundTransparency = isUlt and 0.68 or 0.82
		for i, ln in ipairs(impactLines) do
			ln.BackgroundColor3 = (i % 2 == 0) and col or WHITE
			ln.BackgroundTransparency = isUlt and 0.22 or 0.48
		end

		-- Stage 3: Smooth recovery back to clean lighting
		task.delay(isUlt and 0.06 or 0.042, function()
			if impactToken ~= my then return end
			local rec = isUlt and 0.38 or 0.24
			TweenService:Create(cc, TweenInfo.new(rec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Saturation = 0,
				Contrast = 0,
				Brightness = 0,
				TintColor = WHITE,
			}):Play()
			if bl.Enabled then
				TweenService:Create(bl, TweenInfo.new(rec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Intensity = 0,
				}):Play()
			end
			TweenService:Create(flash, TweenInfo.new(rec * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
			for _, ln in ipairs(impactLines) do
				TweenService:Create(ln, TweenInfo.new(rec * 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 1,
				}):Play()
			end
			task.delay(rec + 0.05, function()
				if impactToken ~= my then return end
				cc.Enabled = false
				bl.Enabled = false
				gui.Enabled = false
			end)
		end)
	end)
end

function M.impactNear(pos: Vector3, radius: number, tier: string, color: Color3?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	if (root.Position - pos).Magnitude <= radius then
		M.impactFrame(tier, color)
	end
end

---------------------------------------------------------------- crackling anime lightning
function M.lightningArc(p0: Vector3, p1: Vector3, color: Color3, coreColor: Color3?, thickness: number?, dur: number?, segments: number?)
	local segs = segments or 5
	local th = thickness or 0.22
	local life = dur or 0.09
	local core = coreColor or WHITE
	local delta = p1 - p0
	local dist = delta.Magnitude
	if dist < 0.3 then return end
	local prev = p0
	local jitter = math.min(dist * 0.18, 4.5)
	for i = 1, segs do
		local f = i / segs
		local nxt = i == segs and p1 or (p0 + delta * f + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * jitter)
		local len = (nxt - prev).Magnitude
		if len > 0.05 then
			local cf = CFrame.lookAt((prev + nxt) / 2, nxt)
			local outer = part(color, V(th * 1.9, th * 1.9, len + 0.05), cf, { Transparency = 0.3 })
			local inner = part(core, V(th * 0.75, th * 0.75, len + 0.05), cf, { Transparency = 0.05 })
			Debris:AddItem(outer, life)
			Debris:AddItem(inner, life * 0.85)
		end
		prev = nxt
	end
end

function M.burstLightning(center: Vector3, radius: number, count: number, color: Color3, coreColor: Color3?, dur: number?)
	local n = Vfx.low() and math.max(1, math.ceil(count * 0.45)) or count
	for _ = 1, n do
		local dir = V(math.random() - 0.5, math.random() * 0.85 - 0.15, math.random() - 0.5)
		if dir.Magnitude < 0.05 then dir = V(0, 1, 0) else dir = dir.Unit end
		local len = radius * (0.65 + math.random() * 0.55)
		M.lightningArc(center, center + dir * len, color, coreColor, math.clamp(radius * 0.015, 0.14, 0.45), dur or 0.11, 4)
	end
end

---------------------------------------------------------------- inward implosion ring (for charge windups)
function M.implosionRing(cf: CFrame, color: Color3, rStart: number, rEnd: number, dur: number, width: number?)
	Vfx.ring(cf, color, rEnd, dur, width or math.clamp(rStart * 0.08, 0.3, 1.8), rStart)
end

---------------------------------------------------------------- multi-layered anime shockwave stack
function M.shockwaveStack(pos: Vector3, r: number, color: Color3, coreColor: Color3?, dur: number?, heavy: boolean?)
	local d = (dur or 0.45) * 1.2
	local core = coreColor or WHITE
	local ground = V(pos.X, pos.Y - 0.25, pos.Z)
	-- Primary ground ring + crisp white inner ring
	Vfx.groundRing(ground, color, r, d, math.clamp(r * 0.12, 0.9, 5.5))
	Vfx.groundRing(ground + V(0, 0.45, 0), core, r * 0.82, d * 0.78, math.clamp(r * 0.045, 0.35, 2.0))
	-- Tilted 3D anime energy ring for volumetric punch
	if heavy or r >= 16 then
		local tilt1 = CFrame.new(pos + V(0, 1.5, 0)) * CFrame.Angles(math.rad(math.random(-28, 28)), math.random() * math.pi, math.rad(math.random(-28, 28)))
		Vfx.ring(tilt1, color, r * 0.92, d * 0.9, math.clamp(r * 0.09, 0.6, 3.8))
		if heavy and not Vfx.low() then
			local tilt2 = CFrame.new(pos + V(0, 2.2, 0)) * CFrame.Angles(math.rad(math.random(-50, 50)), math.random() * math.pi, math.rad(math.random(-50, 50)))
			Vfx.ring(tilt2, core, r * 0.75, d * 0.7, math.clamp(r * 0.04, 0.3, 1.8))
		end
	end
	Vfx.burst("dust", ground, RGB(155, 145, 138), math.clamp(math.floor(r * 0.55), 8, 26), math.clamp(r * 0.11, 1, 4.2))
	Vfx.burst("streak", pos + V(0, 1, 0), color, math.clamp(math.floor(r * 0.45), 6, 20), math.clamp(r * 0.07, 0.9, 2.6))
end

---------------------------------------------------------------- vertical Ki eruption pillar
function M.energyPillar(pos: Vector3, r: number, height: number, color: Color3, coreColor: Color3?, dur: number?, liveList: { any })
	local life = dur or 0.95
	local coreCol = coreColor or WHITE
	local col = part(color, V(1, r * 1.45, r * 1.45), CFrame.new(pos) * AXIS_Y, { Shape = CYL, Transparency = 0.25 })
	local core = part(coreCol, V(1, r * 0.55, r * 0.55), CFrame.new(pos) * AXIS_Y, { Shape = CYL, Transparency = 0.05 })
	local rings = {}
	local nRings = Vfx.low() and 2 or 4
	for i = 1, nRings do
		rings[i] = part(i % 2 == 0 and coreCol or color, V(0.7, r * 2.1, r * 2.1), CFrame.new(pos) * AXIS_Y, { Shape = CYL, Transparency = 0.35 })
	end
	M.shockwaveStack(pos + V(0, 0.6, 0), r * 2.0, color, coreCol, 0.5, r >= 14)
	M.burstLightning(pos + V(0, r * 0.8, 0), r * 1.4, 4, color, coreCol, 0.12)
	local t0 = os.clock()
	table.insert(liveList, function()
		local u = os.clock() - t0
		local k = u / life
		if k >= 1 then
			col:Destroy(); core:Destroy()
			for _, rg in ipairs(rings) do rg:Destroy() end
			return false
		end
		local rise = 1 - (1 - math.min(1, k * 3.4)) ^ 3
		local h = height * rise
		local pulse = 1 + math.sin(u * 48) * 0.08
		local w = r * 1.45 * pulse * (1 - k * 0.72)
		col.Size = V(h, w, w)
		col.CFrame = CFrame.new(pos + V(0, h / 2, 0)) * AXIS_Y
		col.Transparency = 0.25 + 0.75 * k * k
		core.Size = V(h, w * 0.38, w * 0.38)
		core.CFrame = col.CFrame
		core.Transparency = 0.05 + 0.95 * k
		for i, rg in ipairs(rings) do
			local f = (u * 2.4 + (i - 1) / nRings) % 1
			local rw = r * (1.8 + 0.9 * f) * (1 - k * 0.4)
			rg.Size = V(0.55 + 0.5 * (1 - f), rw, rw)
			rg.CFrame = CFrame.new(pos + V(0, h * f, 0)) * AXIS_Y
			rg.Transparency = 0.3 + 0.7 * math.max(k, f)
		end
		return true
	end)
end

---------------------------------------------------------------- enhanced charge vortex (windup)
function M.enhancedCharge(fromFn: () -> Vector3, t0: number, t1: number, size: number, color: Color3, coreColor: Color3?, darkColor: Color3?, liveList: { any }, activeFn: (() -> boolean)?)
	local coreCol = coreColor or WHITE
	local c0 = fromFn()
	GameAudio.sfx("powerUp", { pos = c0, vol = 0.8, world = true })
	local shell = darkColor and part(darkColor, V(0.3, 0.3, 0.3), CFrame.new(c0), { Shape = BALL, Material = SHELL, Transparency = 0.35 }) or nil
	local ball = part(color, V(0.3, 0.3, 0.3), CFrame.new(c0), { Shape = BALL, Transparency = 0.14 })
	local core = part(coreCol, V(0.2, 0.2, 0.2), CFrame.new(c0), { Shape = BALL, Transparency = 0.04 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(48, size * 3.2)
	light.Brightness = darkColor and 0.9 or 2.5
	light.Parent = core

	-- Swirling spiral energy ribbons orbiting into the core
	local motes = {}
	local nMotes = Vfx.low() and 8 or 16
	for i = 1, nMotes do
		local isCore = i % 3 == 0
		local m = part(isCore and coreCol or color, V(0.26, 0.26, math.clamp(size * 0.32, 1.1, 3.2)), CFrame.new(c0), { Transparency = 0.15 })
		table.insert(motes, {
			p = m,
			axis = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit,
			angle = math.random() * math.pi * 2,
			ph = math.random(),
			spd = 1.8 + math.random() * 1.4,
		})
	end

	local lastRing = 0
	local lastSpark = 0
	table.insert(liveList, function(n)
		if n >= t1 or (activeFn and not activeFn()) then
			if shell then shell:Destroy() end
			ball:Destroy(); core:Destroy()
			for _, m in ipairs(motes) do m.p:Destroy() end
			return false
		end
		local span = math.max(0.05, t1 - t0)
		local k = clamp01((n - t0) / span)
		local c = fromFn()
		local clock = os.clock()
		local pulse = 1 + math.sin(clock * (35 + 30 * k)) * (0.06 + 0.05 * k)
		local d = size * (0.14 + 0.86 * M.Ease.outCubic(k)) * pulse
		ball.Size = V(d, d, d)
		ball.CFrame = CFrame.new(c)
		if shell then
			shell.Size = V(d * 1.24, d * 1.24, d * 1.24)
			shell.CFrame = ball.CFrame
		end
		core.Size = V(d * 0.56, d * 0.56, d * 0.56)
		core.CFrame = ball.CFrame
		light.Brightness = (darkColor and 0.8 or 2.0) + (darkColor and 1.8 or 4.5) * k

		-- Spiral inward motes
		for _, m in ipairs(motes) do
			local f = (clock * m.spd + m.ph) % 1
			local radius = size * (2.6 + 0.8 * k) * (1 - f) + d * 0.35
			local a = m.angle + clock * (5 + 6 * k)
			local ortho1 = m.axis:Cross(V(0, 1, 0))
			if ortho1.Magnitude < 0.1 then ortho1 = m.axis:Cross(V(1, 0, 0)) end
			ortho1 = ortho1.Unit
			local ortho2 = m.axis:Cross(ortho1).Unit
			local pos = c + (ortho1 * math.cos(a) + ortho2 * math.sin(a)) * radius + m.axis * (radius * 0.35 * (1 - f))
			m.p.CFrame = CFrame.lookAt(pos, c)
			m.p.Transparency = 0.15 + 0.85 * (f * f)
		end

		-- Periodic contracting implosion rings
		if clock - lastRing > (0.24 - 0.1 * k) then
			lastRing = clock
			local rcf = CFrame.new(c) * CFrame.Angles(math.random() * math.pi, math.random() * math.pi, 0)
			M.implosionRing(rcf, k > 0.65 and coreCol or color, size * (2.2 + k), d * 0.35, 0.26, math.clamp(size * 0.08, 0.25, 1.4))
		end

		-- Escalating crackling lightning
		if clock - lastSpark > (0.14 - 0.08 * k) and math.random() < (0.35 + 0.55 * k) then
			lastSpark = clock
			M.burstLightning(c, d * 1.15, k > 0.6 and 2 or 1, color, coreCol, 0.07)
		end
		return true
	end)
end

---------------------------------------------------------------- enhanced projectile (with Trail + orbiting rings)
function M.enhancedProjectile(fromFn: () -> Vector3, to: Vector3, t0: number, t1: number, size: number, color: Color3, coreColor: Color3?, darkColor: Color3?, grow: number?, liveList: { any })
	local coreCol = coreColor or WHITE
	local startPos = fromFn()
	local ball = part(color, V(size, size, size), CFrame.new(startPos), { Shape = BALL, Transparency = 0.08 })
	local core = part(coreCol, V(size * 0.5, size * 0.5, size * 0.5), CFrame.new(startPos), { Shape = BALL, Transparency = 0.02 })
	local shell = darkColor and part(darkColor, V(size * 1.28, size * 1.28, size * 1.28), CFrame.new(startPos), { Shape = BALL, Material = SHELL, Transparency = 0.38 }) or nil

	-- Glowing ribbon trail
	local a0 = Instance.new("Attachment"); a0.Position = V(0, size * 0.48, 0); a0.Parent = ball
	local a1 = Instance.new("Attachment"); a1.Position = V(0, -size * 0.48, 0); a1.Parent = ball
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Lifetime = math.clamp(size * 0.025 + 0.14, 0.16, 0.45)
	tr.LightEmission = 1
	tr.FaceCamera = true
	tr.Color = ColorSequence.new(coreCol, color)
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 1) })
	tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	tr.Enabled = false
	tr.Parent = ball

	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = math.min(55, size * 3.8)
	glow.Brightness = darkColor and 1.8 or 3.2
	glow.Parent = ball

	-- Big meteors get spinning energy halo rings
	local rings = {}
	if size >= 10 then
		for i = 1, 2 do
			local rg = part(i == 1 and color or coreCol, V(0.55, size * 1.45, size * 1.45), CFrame.new(startPos), { Shape = CYL, Transparency = 0.42 })
			table.insert(rings, rg)
		end
	end

	local growEnd = grow or t0
	local launchPos: Vector3? = nil
	local lastArc = 0
	table.insert(liveList, function(n)
		if n >= t1 then
			ball:Destroy(); core:Destroy()
			if shell then shell:Destroy() end
			for _, rg in ipairs(rings) do rg:Destroy() end
			return false
		end
		local clock = os.clock()
		local pos
		if n < growEnd then
			local gSpan = math.max(0.25, growEnd - t0)
			local k = clamp01((n - t0) / gSpan)
			local pulse = 1 + math.sin(clock * 38) * 0.06
			local d = size * (0.18 + 0.82 * M.Ease.outCubic(k)) * pulse
			ball.Size = V(d, d, d)
			core.Size = V(d * 0.5, d * 0.5, d * 0.5)
			if shell then shell.Size = V(d * 1.28, d * 1.28, d * 1.28) end
			pos = fromFn()
			if size >= 10 and clock - lastArc > 0.12 then
				lastArc = clock
				M.burstLightning(pos, d * 0.9, 2, color, coreCol, 0.08)
			end
		else
			if not launchPos then
				launchPos = fromFn()
				tr.Enabled = true
				if size >= 10 then
					M.shockwaveStack(launchPos, size * 1.3, color, coreCol, 0.35, false)
				end
			end
			local k = clamp01((n - growEnd) / math.max(0.05, t1 - growEnd))
			local easeK = k * k * (0.65 + 0.35 * k)
			ball.Size = V(size, size, size)
			core.Size = V(size * 0.5, size * 0.5, size * 0.5)
			if shell then shell.Size = V(size * 1.28, size * 1.28, size * 1.28) end
			pos = (launchPos :: Vector3):Lerp(to, easeK)
		end
		ball.CFrame = CFrame.new(pos)
		core.CFrame = ball.CFrame
		if shell then shell.CFrame = ball.CFrame end
		for i, rg in ipairs(rings) do
			local s = ball.Size.X * (1.35 + 0.18 * i)
			rg.Size = V(math.clamp(s * 0.03, 0.35, 1.2), s, s)
			rg.CFrame = CFrame.new(pos) * CFrame.Angles(clock * (4 + i * 2.5), clock * (3 - i * 1.8), i * 1.1)
		end
		return true
	end)
end

---------------------------------------------------------------- enhanced beam (multi-core + helix + muzzle shockwaves + lightning)
function M.enhancedBeam(fromFn: () -> Vector3, to: Vector3, w: number, color: Color3, coreColor: Color3?, darkColor: Color3?, dur: number?, liveList: { any })
	local life = dur or 0.85
	local coreCol = coreColor or WHITE
	GameAudio.sfx("kiBlast", { pos = to, vol = 1.3, world = true })
	local function cfs()
		local from = fromFn()
		local diff = to - from
		local target = diff.Magnitude < 0.1 and (from + V(0, 0, -1)) or to
		local len = math.max(1, (target - from).Magnitude)
		local look = CFrame.lookAt(from, target)
		return from, len, look, look * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0, math.pi / 2, 0)
	end
	local from0, len0, look0, cf0 = cfs()
	local outer = darkColor and part(darkColor, V(len0, w * 1.28, w * 1.28), cf0, { Shape = CYL, Material = SHELL, Transparency = 0.25 }) or nil
	local b = part(color, V(len0, w, w), cf0, { Shape = CYL, Transparency = 0.12 })
	local core = part(coreCol, V(len0, w * 0.44, w * 0.44), cf0, { Shape = CYL, Transparency = 0.02 })
	local muzzle = part(coreCol, V(w * 1.6, w * 1.6, w * 1.6), CFrame.new(from0), { Shape = BALL, Transparency = 0.06 })
	local muzzleOuter = part(color, V(w * 2.2, w * 2.2, w * 2.2), CFrame.new(from0), { Shape = BALL, Transparency = 0.4 })

	-- Muzzle shockwave rings oriented perpendicular to beam
	local muzzleRingCF = look0 * CFrame.Angles(math.pi / 2, 0, 0)
	Vfx.ring(muzzleRingCF, color, w * 2.6, 0.38, math.clamp(w * 0.22, 0.6, 3.2))
	Vfx.ring(muzzleRingCF, coreCol, w * 1.8, 0.26, math.clamp(w * 0.1, 0.35, 1.5))
	Vfx.burst("streak", from0, color, 14, math.clamp(w * 0.12, 1.0, 2.5))

	local rings = {}
	local nRings = Vfx.low() and 4 or 8
	for i = 1, nRings do
		rings[i] = part(i % 2 == 0 and coreCol or color, V(0.7, w * 1.85, w * 1.85), look0, { Shape = CYL, Transparency = 0.32 })
	end

	-- Spiraling helix orbs racing along the beam
	local helix = {}
	local nHelix = Vfx.low() and 4 or 10
	for i = 1, nHelix do
		helix[i] = part(i % 2 == 0 and coreCol or color, V(w * 0.28, w * 0.28, w * 1.1), look0, { Transparency = 0.15 })
	end

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 55
	light.Brightness = darkColor and 2.6 or 4.5
	light.Parent = muzzle

	local t0 = os.clock()
	local lastArc = 0
	table.insert(liveList, function()
		local clock = os.clock()
		local u = clock - t0
		local k = u / life
		if k >= 1 then
			if outer then outer:Destroy() end
			b:Destroy(); core:Destroy(); muzzle:Destroy(); muzzleOuter:Destroy()
			for _, rg in ipairs(rings) do rg:Destroy() end
			for _, hx in ipairs(helix) do hx:Destroy() end
			return false
		end
		local from, len, look, cf = cfs()
		-- punchy expand on first 10%, then intense pulse + taper out
		local intro = math.min(1, k / 0.08)
		local env = intro * (1 - k * k * 0.72)
		local pulse = 1 + math.sin(u * 62) * 0.11
		local ww = math.max(0.2, w * pulse * env)
		if outer then
			outer.Size = V(len, ww * 1.28, ww * 1.28)
			outer.CFrame = cf
			outer.Transparency = 0.25 + 0.75 * k
		end
		b.Size = V(len, ww, ww)
		core.Size = V(len, ww * 0.44, ww * 0.44)
		b.CFrame, core.CFrame = cf, cf
		b.Transparency = 0.12 + 0.88 * k * k
		core.Transparency = 0.02 + 0.98 * k

		local md = w * 1.65 * pulse * (1 - k * 0.55)
		muzzle.Size = V(md, md, md)
		muzzle.CFrame = CFrame.new(from)
		muzzle.Transparency = 0.06 + 0.94 * k
		muzzleOuter.Size = V(md * 1.45, md * 1.45, md * 1.45)
		muzzleOuter.CFrame = muzzle.CFrame
		muzzleOuter.Transparency = 0.4 + 0.6 * k
		light.Brightness = (darkColor and 2.6 or 4.5) * (1 - k)

		for i, rg in ipairs(rings) do
			local f = (u * 3.4 + (i - 1) / nRings) % 1
			local rw = ww * (1.75 + 0.45 * math.sin(f * math.pi))
			rg.Size = V(0.65, rw, rw)
			rg.CFrame = look * CFrame.new(0, 0, -len * f) * CFrame.Angles(0, math.pi / 2, 0)
			rg.Transparency = 0.28 + 0.72 * math.max(k, 1 - math.sin(f * math.pi))
		end

		for i, hx in ipairs(helix) do
			local f = (u * 2.8 + (i - 1) / nHelix) % 1
			local ang = f * math.pi * 10 + (i % 2) * math.pi + u * 14
			local hr = ww * 0.72
			local p = (look * CFrame.new(math.cos(ang) * hr, math.sin(ang) * hr, -len * f)).Position
			local pNext = (look * CFrame.new(math.cos(ang + 0.35) * hr, math.sin(ang + 0.35) * hr, -len * (f + 0.02))).Position
			hx.CFrame = CFrame.lookAt(p, pNext)
			hx.Transparency = 0.15 + 0.85 * math.max(k, 1 - math.sin(f * math.pi))
		end

		if clock - lastArc > 0.09 and k < 0.75 then
			lastArc = clock
			local f = 0.1 + math.random() * 0.75
			local pA = (look * CFrame.new(0, 0, -len * f)).Position
			local pB = (look * CFrame.new((math.random() - 0.5) * w * 1.5, (math.random() - 0.5) * w * 1.5, -len * (f + 0.14))).Position
			M.lightningArc(pA, pB, color, coreCol, math.clamp(w * 0.02, 0.16, 0.4), 0.07, 4)
		end
		return true
	end)
end

---------------------------------------------------------------- enhanced explosion (layered anime blast)
function M.enhancedExplosion(pos: Vector3, r: number, color: Color3, coreColor: Color3?, darkColor: Color3?, opts: { noLight: boolean?, noDebris: boolean?, impact: string? }?, liveList: { any })
	opts = opts or {}
	local coreCol = coreColor or WHITE
	local heavy = r >= 18
	GameAudio.sfx("explosion", { pos = pos, vol = heavy and 1.1 or 0.7, pitch = heavy and 0.85 or 1.1, world = true })
	if heavy then GameAudio.sfx("bass", { pos = pos, vol = 0.8, world = true }) end
	local shell = darkColor and part(darkColor, V(1, 1, 1), CFrame.new(pos), { Shape = BALL, Material = SHELL, Transparency = 0.28 }) or nil
	local ball = part(color, V(1, 1, 1), CFrame.new(pos), { Shape = BALL, Transparency = 0.08 })
	local core = part(coreCol, V(1, 1, 1), CFrame.new(pos), { Shape = BALL, Transparency = 0.02 })

	-- Layered shockwave rings + high-speed streaks + sparks + embers + smoke
	Vfx.ring(CFrame.new(pos + V(0, 0.35, 0)), color, r * 1.45, 0.52, math.clamp(r * 0.13, 0.45, 3.0))
	Vfx.burst("ember", pos, color, math.clamp(math.floor(r * 1.1), 6, 22), math.clamp(r * 0.085, 0.8, 2.5))
	Vfx.burst("streak", pos + V(0, 0.5, 0), coreCol, math.clamp(math.floor(r * 0.65), 6, 18), math.clamp(r * 0.09, 0.9, 2.8))
	Vfx.burst("spark", pos, color, math.clamp(math.floor(r * 0.7), 6, 20), math.clamp(r * 0.06, 0.7, 2.0))
	if heavy then
		Vfx.burst("smoke", pos, RGB(65, 60, 70), math.clamp(math.floor(r * 0.35), 6, 16), math.clamp(r * 0.1, 1.4, 3.8))
		M.burstLightning(pos + V(0, r * 0.25, 0), r * 1.25, math.clamp(math.floor(r / 7), 3, 7), color, coreCol, 0.12)
	end

	if r >= 10 then
		M.shockwaveStack(pos, r * 1.7, color, coreCol, heavy and 0.55 or 0.42, heavy)
	end

	-- Optional ground crater + flying rocks + rising Ki column
	if not opts.noDebris then
		local crackColor = darkColor or RGB(25, 30, 25)
		local crack = part(crackColor, V(0.12, r * 2.15, r * 2.15), CFrame.new(pos.X, pos.Y - 0.75, pos.Z) * AXIS_Y, { Shape = CYL, Material = Enum.Material.Slate, Transparency = 0.2 })
		local glowRing = part(color, V(0.15, r * 2.25, r * 2.25), CFrame.new(pos.X, pos.Y - 0.71, pos.Z) * AXIS_Y, { Shape = CYL, Transparency = 0.4 })
		local column = part(color, V(r * 0.5, r * 0.5, r * 0.5), CFrame.new(pos), { Shape = CYL, Transparency = 0.22 })
		local colCore = part(coreCol, V(r * 0.3, r * 0.3, r * 0.3), CFrame.new(pos), { Shape = CYL, Transparency = 0.08 })
		local shards = {}
		local nShards = Vfx.low() and math.clamp(math.floor(r / 3), 2, 6) or math.clamp(math.floor(r / 1.5), 4, 14)
		for _ = 1, nShards do
			local a = math.random() * math.pi * 2
			local sz = 0.55 + math.random() * r * 0.085
			local isRock = math.random() < 0.55
			local rock = part(isRock and RGB(68, 62, 62) or color, V(sz, sz * (0.7 + math.random() * 0.6), sz), CFrame.new(pos), { Material = isRock and Enum.Material.Slate or Enum.Material.Neon })
			table.insert(shards, {
				p = rock,
				v = V(math.cos(a) * (14 + math.random() * r * 1.15), 28 + math.random() * 36, math.sin(a) * (14 + math.random() * r * 1.15)),
				spin = V(math.random(), math.random(), math.random()) * 14,
			})
		end
		local dt0, dlast = os.clock(), os.clock()
		table.insert(liveList, function()
			local t = os.clock()
			local dt = t - dlast
			dlast = t
			local u = t - dt0
			if u >= 1.65 then
				crack:Destroy(); glowRing:Destroy(); column:Destroy(); colCore:Destroy()
				for _, s in ipairs(shards) do s.p:Destroy() end
				return false
			end
			crack.Transparency = 0.2 + 0.8 * clamp01((u - 0.8) / 0.85)
			glowRing.Transparency = 0.4 + 0.6 * clamp01(u / 0.65)
			local ck = clamp01(u / 0.45)
			local h = r * 4.2 * M.Ease.outCubic(ck)
			local cw = r * 0.65 * (1 - ck) + 0.1
			column.Size = V(h, cw, cw)
			column.CFrame = CFrame.new(pos + V(0, h / 2, 0)) * AXIS_Y
			column.Transparency = 0.22 + 0.78 * ck
			colCore.Size = V(h, cw * 0.4, cw * 0.4)
			colCore.CFrame = column.CFrame
			colCore.Transparency = 0.08 + 0.92 * ck
			for _, s in ipairs(shards) do
				s.v += V(0, -115 * dt, 0)
				s.p.CFrame = (s.p.CFrame + s.v * dt) * CFrame.Angles(s.spin.X * dt, s.spin.Y * dt, s.spin.Z * dt)
				s.p.Transparency = clamp01((u - 1.1) / 0.55)
			end
			return true
		end)
	end

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.min(60, r * 2.2)
	local bright = opts.noLight and 0 or (darkColor and 2.4 or 5.0)
	light.Brightness = bright
	light.Enabled = not opts.noLight
	light.Parent = core

	-- giant blasts (Divine Wrath r=70) are see-through, else the camera inside them sees one flat colour
	local thin = 0.5 * clamp01((r - 16) / 34)
	local t0 = os.clock()
	local life = heavy and 0.72 or 0.58
	table.insert(liveList, function()
		local k = (os.clock() - t0) / life
		if k >= 1 then
			if shell then shell:Destroy() end
			ball:Destroy(); core:Destroy()
			return false
		end
		local e = 1 - (1 - k) ^ 3.5
		local d = r * 2 * (0.28 + 0.9 * e)
		if shell then
			shell.Size = V(d * 1.15, d * 1.15, d * 1.15)
			shell.Transparency = 0.28 + thin + (0.72 - thin) * k
		end
		ball.Size = V(d, d, d)
		ball.Transparency = 0.08 + thin + (0.92 - thin) * k * k
		local cd = d * 0.6 * (1 - k)
		core.Size = V(cd, cd, cd)
		core.Transparency = 0.02 + thin + (0.98 - thin) * k
		light.Brightness = bright * (1 - k)
		return true
	end)

	CameraShake.near(pos, r * 4.5, math.min(2.8, r / 8.5), heavy and 0.65 or 0.45)
	if opts.impact then
		M.impactNear(pos, math.max(95, r * 3.8), opts.impact, color)
	elseif r >= 34 then
		M.impactNear(pos, r * 3.8, "heavy", color)
	elseif r >= 18 then
		M.impactNear(pos, r * 3.5, "light", color)
	end
end

---------------------------------------------------------------- enhanced crescent slash wave & swing arc
function M.slashWave(o: Vector3, d: Vector3, len: number, w: number, color: Color3, coreColor: Color3?, darkColor: Color3?, dur: number, liveList: { any })
	local coreCol = coreColor or WHITE
	GameAudio.sfx("slash", { pos = o, vol = 1.2, world = true })
	local n = Vfx.low() and 7 or 11
	local outerSegs, coreSegs = {}, {}
	for i = 1, n do
		outerSegs[i] = part(color, V(0.7, 1.3, w / n * 1.65), CFrame.new(o), { Transparency = 0.14 })
		coreSegs[i] = part(coreCol, V(0.32, 0.75, w / n * 1.45), CFrame.new(o), { Transparency = 0.02 })
	end
	local right = d:Cross(V(0, 1, 0))
	right = right.Magnitude > 0.01 and right.Unit or V(1, 0, 0)
	local start = V(o.X, o.Y + 2.6, o.Z)
	local scar = part(darkColor or RGB(35, 16, 45), V(w * 0.28, 0.16, len), CFrame.lookAt(V(o.X, o.Y + 0.2, o.Z) + d * len / 2, V(o.X, o.Y + 0.2, o.Z) + d * len), { Material = Enum.Material.Slate, Transparency = 0.15 })
	local scarGlow = part(color, V(w * 0.13, 0.2, len), scar.CFrame, { Transparency = 0.22 })

	-- Takeoff air-cut shockwave
	Vfx.ring(CFrame.lookAt(start, start + d) * CFrame.Angles(math.pi / 2, 0, 0), color, w * 0.65, 0.26, math.clamp(w * 0.06, 0.35, 1.1))

	local t0 = os.clock()
	local lastSpark = 0
	table.insert(liveList, function()
		local clock = os.clock()
		local u = clock - t0
		local k = u / dur
		if k >= 1 then
			for i = 1, n do outerSegs[i]:Destroy(); coreSegs[i]:Destroy() end
			if k >= 3 then scar:Destroy(); scarGlow:Destroy(); return false end
			scar.Transparency = 0.15 + 0.85 * ((k - 1) / 2)
			scarGlow.Transparency = 0.22 + 0.78 * ((k - 1) / 2)
			return true
		end
		local center = start + d * len * M.Ease.outCubic(k)
		for i = 1, n do
			local a = (i - (n + 1) / 2) / ((n - 1) / 2) -- -1..1
			local curve = 1 - a * a
			local p = center + right * a * w / 2 - d * (a * a) * w * 0.42 + V(0, curve * 1.5, 0)
			local segCF = CFrame.lookAt(p, p + right)
			outerSegs[i].CFrame = segCF
			outerSegs[i].Size = V(0.65 + curve * 1.1, 1.5 + curve * 2.8, w / n * 1.75)
			outerSegs[i].Transparency = 0.12 + 0.88 * k * k
			coreSegs[i].CFrame = segCF * CFrame.new(0, 0, 0)
			coreSegs[i].Size = V(0.32 + curve * 0.55, 0.8 + curve * 1.5, w / n * 1.55)
			coreSegs[i].Transparency = 0.02 + 0.98 * k
		end
		if clock - lastSpark > 0.05 then
			lastSpark = clock
			Vfx.burst("spark", center, color, 4, 0.9)
		end
		return true
	end)
	CameraShake.near(o, len, 1.1, 0.32)
end

function M.swingSlash(cf: CFrame, radius: number, fromA: number, toA: number, tilt: number, color: Color3, coreColor: Color3?, dur: number?, liveList: { any })
	local coreCol = coreColor or WHITE
	local life = dur or 0.42
	local n = Vfx.low() and 10 or 18
	local outer, inner = {}, {}
	local segLen = radius * math.abs(toA - fromA) / n * 1.38
	for i = 1, n do
		local frac = (i - 1) / (n - 1)
		local a = fromA + (toA - fromA) * frac
		local taper = math.sin(frac * math.pi)
		local base = cf * CFrame.Angles(0, 0, tilt) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -radius)
		local rot = base * CFrame.Angles(0, math.pi / 2, 0)
		outer[i] = part(color, V(0.4 + taper * 1.25, 0.3 + taper * 0.6, segLen), rot, { Transparency = 1 })
		inner[i] = part(coreCol, V(0.18 + taper * 0.55, 0.15 + taper * 0.25, segLen * 0.95), rot, { Transparency = 1 })
	end
	local t0 = os.clock()
	table.insert(liveList, function()
		local u = os.clock() - t0
		if u > life then
			for i = 1, n do outer[i]:Destroy(); inner[i]:Destroy() end
			return false
		end
		for i = 1, n do
			local appear = (i - 1) / n * (life * 0.24)
			if u < appear then
				outer[i].Transparency = 1
				inner[i].Transparency = 1
			else
				local f = clamp01((u - appear) / (life * 0.72))
				outer[i].Transparency = 0.08 + 0.92 * f * f
				inner[i].Transparency = 0.0 + 1.0 * f
			end
		end
		return true
	end)
end

return M
