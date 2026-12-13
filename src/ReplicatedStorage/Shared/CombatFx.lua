--!strict
-- Ki Fighter Farm - shared boss-fight feedback (client only):
--   damageNumber  - floating 3D number that pops, drifts up and fades
--   sparks        - pooled ParticleEmitter burst at a world point
--   impactRing    - small flat ring on a hit point (faces the camera)
--   kiTrail       - glowing trail on a moving ki ball part
--   hurtVignette  - red screen edges when the local character takes damage
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local M = {}

local folder: Folder? = nil
local function fxFolder(): Folder
	if folder and folder.Parent then return folder end
	local f = Instance.new("Folder")
	f.Name = "_CombatFx"
	f.Parent = workspace
	folder = f
	return f
end

local function anchored(name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	return p
end

-- Damage numbers -------------------------------------------------------------
local MAX_NUMBERS = 14
local liveNumbers: { BillboardGui } = {}
function M.damageNumber(pos: Vector3, text: string, color: Color3, big: boolean?)
	while #liveNumbers >= MAX_NUMBERS do
		local old = table.remove(liveNumbers, 1)
		if old then old:Destroy() end
	end
	local holder = anchored("DmgNum", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(big and 260 or 170, big and 80 or 50)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 400
	bb.StudsOffset = Vector3.new(0, 0, 0)
	bb.Adornee = holder
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.Rotation = math.random(-8, 8)
	l.Parent = bb
	local s = Instance.new("UIStroke")
	s.Thickness = big and 3.5 or 2.5
	s.Color = color:Lerp(Color3.new(0, 0, 0), 0.75)
	s.Parent = l
	local sc = Instance.new("UIScale")
	sc.Scale = big and 2.2 or 1.6
	sc.Parent = l
	bb.Parent = holder
	holder.Parent = fxFolder()
	table.insert(liveNumbers, bb)
	-- pop (big overshoot) -> settle -> drift up + fade
	TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local life = big and 1.3 or 0.95
	local drift = TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(bb, drift, { StudsOffset = Vector3.new(math.random(-15, 15) / 10, big and 4.5 or 3.2, 0) }):Play()
	local fade = TweenInfo.new(life * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.6)
	TweenService:Create(l, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(s, fade, { Transparency = 1 }):Play()
	task.delay(life + 0.05, function()
		local i = table.find(liveNumbers, bb)
		if i then table.remove(liveNumbers, i) end
		holder:Destroy()
	end)
end

-- Sparks (one pooled emitter, moved to each hit point) -----------------------
local sparkPart: Part? = nil
local sparkEmitter: ParticleEmitter? = nil
local function emitter(): ParticleEmitter
	if sparkPart and sparkPart.Parent and sparkEmitter then return sparkEmitter end
	local p = anchored("Sparks", Vector3.new(0.2, 0.2, 0.2), CFrame.new())
	local a = Instance.new("Attachment"); a.Parent = p
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.25, 0.5)
	pe.Speed = NumberRange.new(18, 34)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Drag = 6
	pe.Acceleration = Vector3.new(0, -20, 0)
	pe.Rate = 0
	pe.LockedToPart = false
	pe.Parent = a
	p.Parent = fxFolder()
	sparkPart, sparkEmitter = p, pe
	return pe
end
function M.sparks(pos: Vector3, color: Color3, count: number?)
	local pe = emitter()
	;(sparkPart :: Part).CFrame = CFrame.new(pos)
	pe.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	pe:Emit(count or 8)
end

-- Impact ring that faces the camera ------------------------------------------
function M.impactRing(pos: Vector3, color: Color3, size: number?)
	local cam = workspace.CurrentCamera
	local look = cam and CFrame.lookAt(pos, cam.CFrame.Position) or CFrame.new(pos)
	-- cylinder axis is X: turn it to face the camera
	local cf = look * CFrame.Angles(0, math.rad(90), 0)
	local r = anchored("ImpactRing", Vector3.new(0.15, 0.6, 0.6), cf)
	r.Shape = Enum.PartType.Cylinder
	r.Material = Enum.Material.Neon
	r.Color = color
	r.Transparency = 0.15
	r.Parent = fxFolder()
	local d = size or 5
	TweenService:Create(r, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, d, d), Transparency = 1 }):Play()
	task.delay(0.25, function() r:Destroy() end)
end

-- Glowing trail on a moving part (ki balls) ----------------------------------
function M.kiTrail(p: BasePart, color: Color3, width: number?)
	local w = (width or p.Size.X) * 0.5
	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, w, 0); a0.Parent = p
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -w, 0); a1.Parent = p
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Lifetime = 0.18
	t.LightEmission = 1
	t.FaceCamera = true
	t.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	t.Parent = p
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 6
	light.Brightness = 2
	light.Parent = p
	return t
end

-- Boss hit flash: boss view scripts register their local model, the HUD flashes it on HP loss
local bossModel: Model? = nil
local bossHl: Highlight? = nil
local lastFlash = 0
function M.setBossModel(m: Model?)
	bossModel = m
	if bossHl then bossHl:Destroy(); bossHl = nil end
end
function M.bossHit(strength: number)
	local m = bossModel
	if not m or not m.Parent then return end
	local t = os.clock()
	if t - lastFlash < 0.12 then return end
	lastFlash = t
	if not bossHl or bossHl.Parent ~= m then
		local h = Instance.new("Highlight")
		h.Name = "HitFlash"
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = Color3.new(1, 1, 1)
		h.OutlineColor = Color3.new(1, 1, 1)
		h.FillTransparency = 1
		h.OutlineTransparency = 1
		h.Parent = m
		bossHl = h
	end
	local h = bossHl :: Highlight
	local a = math.clamp(strength, 0.25, 1)
	h.FillTransparency = 1 - a * 0.6
	h.OutlineTransparency = 1 - a
	TweenService:Create(h, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
end

-- Red edges when the local player gets hurt ------------------------------------
local vignette: Frame? = nil
local function vig(): Frame
	if vignette and vignette.Parent then return vignette end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local g = Instance.new("ScreenGui")
	g.Name = "HurtVignette"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 40
	g.Parent = pg
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromRGB(255, 30, 30)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = g
	-- transparent middle, red edges (two crossed gradients would double the centre; one radial-ish fake)
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.22, 0.85), NumberSequenceKeypoint.new(0.78, 0.85), NumberSequenceKeypoint.new(1, 0),
	})
	grad.Parent = f
	local f2 = f:Clone()
	f2.Parent = g
	f2:FindFirstChildOfClass("UIGradient").Rotation = 90
	vignette = f
	return f
end
function M.hurt(intensity: number)
	local f = vig()
	local g = f.Parent :: ScreenGui
	local a = math.clamp(intensity, 0.15, 1)
	for _, fr in ipairs(g:GetChildren()) do
		if fr:IsA("Frame") then
			fr.BackgroundTransparency = 1 - a * 0.75
			TweenService:Create(fr, TweenInfo.new(0.45 + a * 0.4, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
		end
	end
end

-- Watch the local character's health while `active()` is true.
function M.watchHurt(active: () -> boolean)
	local function hook(char: Model)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if not hum then return end
		local last = hum.Health
		hum.HealthChanged:Connect(function(h)
			local lost = last - h
			last = h
			if lost > 0 and active() then
				M.hurt(lost / math.max(hum.MaxHealth, 1) * 3)
			end
		end)
	end
	local plr = Players.LocalPlayer
	if plr.Character then task.spawn(hook, plr.Character) end
	plr.CharacterAdded:Connect(hook)
end

return M
