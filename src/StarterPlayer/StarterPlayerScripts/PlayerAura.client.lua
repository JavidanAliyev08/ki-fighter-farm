-- LocalScript: StarterPlayerScripts/PlayerAura
-- Oyunçuların taxdığı aura (player attribute "Aura", GameServer AuraEquip/AuraRoll qoyur) xarakterin üstündə görünür.
-- Hər klient bütün oyunçular üçün öz görüntüsünü qurur (server yükü yoxdur).
-- Aura taxılanda/dəyişəndə "görünmə" animasiyası: işıq partlayışı + genişlənən halqa + qığılcım.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local AuraConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraConfig"))

local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FOLDER = "KFF_PlayerAura"
local LOD_RANGE = 180

local active = {} -- [Player] = { folder, root, aura, spinners = {}, bolts = {}, emitters = {}, rainbow = {} }
local rng = Random.new()

local function NS(a, b) return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }) end
local function CS(a, b) return ColorSequence.new(a, b) end

local function fxPart(parent, name, size, shape, color, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency or 0
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Anchored = false
	p.Parent = parent
	return p
end

local function weldTo(root: BasePart, p: BasePart, offset: CFrame)
	local w = Instance.new("Weld")
	w.Part0 = root
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	return w
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.LightEmission = 1
	e.LockedToPart = false
	for k, v in pairs(props) do e[k] = v end
	e.Parent = parent
	return e
end

local function clear(p: Player)
	local info = active[p]
	if info and info.folder then info.folder:Destroy() end
	active[p] = nil
end

-- Görünmə animasiyası (aura taxılanda)
local function appearBurst(root: BasePart, a)
	local holder = Instance.new("Attachment")
	holder.Parent = root
	local burst = emitter(holder, {
		Texture = TEX_SPARK,
		Color = CS(a.color, a.color2),
		Size = NS(1.2, 0),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(14, 24),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		Rate = 0,
	})
	burst:Emit(45)
	local ring = fxPart(workspace, "AuraAppearRing", Vector3.new(0.3, 2, 2), Enum.PartType.Cylinder, a.color, 0.2)
	ring.Anchored = true
	ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.3, 22, 22), Transparency = 1 }):Play()
	local pillar = fxPart(workspace, "AuraAppearPillar", Vector3.new(3, 1, 3), Enum.PartType.Cylinder, a.color2, 0.3)
	pillar.Anchored = true
	pillar.Shape = Enum.PartType.Block
	pillar.CFrame = CFrame.new(root.Position)
	TweenService:Create(pillar, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.4, 26, 0.4), Transparency = 1 }):Play()
	local light = Instance.new("PointLight")
	light.Color = a.color
	light.Range = 22
	light.Brightness = 6
	light.Parent = root
	TweenService:Create(light, TweenInfo.new(0.7), { Brightness = 0 }):Play()
	task.delay(1.2, function()
		holder:Destroy(); ring:Destroy(); pillar:Destroy(); light:Destroy()
	end)
end

local function build(p: Player, char: Model, auraId: string, animate: boolean)
	clear(p)
	local a = AuraConfig.Get(auraId)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not a or not root then return end
	local order = AuraConfig.RarityOrder(a.rarity)

	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = char
	local info = { folder = folder, root = root, aura = a, spinners = {}, bolts = {}, emitters = {}, rainbow = {}, t0 = os.clock() }
	active[p] = info

	-- bədəni örtən görünməz "həcm" (emitterlər buradan çıxır)
	local vol = fxPart(folder, "AuraVolume", Vector3.new(3.2, 5.4, 2.2), Enum.PartType.Block, a.color, 1)
	weldTo(root, vol, CFrame.new(0, -0.3, 0))

	local base = order * 4 + 6
	local function add(e, rainbow)
		table.insert(info.emitters, e)
		if rainbow then table.insert(info.rainbow, e) end
		return e
	end

	if a.style == "spark" then
		add(emitter(vol, { Texture = TEX_SPARK, Color = CS(a.color, a.color2), Size = NS(0.35, 0), Transparency = NS(0, 1),
			Lifetime = NumberRange.new(0.6, 1.1), Rate = 14, Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }))
	elseif a.style == "glow" then
		add(emitter(vol, { Texture = TEX_SMOKE, Color = CS(a.color, a.color2), Size = NS(2.4, 3.2), Transparency = NS(0.75, 1),
			Lifetime = NumberRange.new(0.8, 1.2), Rate = 12, Speed = NumberRange.new(0.5, 1.5), Acceleration = Vector3.new(0, 2, 0),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }))
	elseif a.style == "wave" then
		add(emitter(vol, { Texture = TEX_SMOKE, Color = CS(a.color, a.color2), Size = NS(1.6, 3), Transparency = NS(0.5, 1),
			Lifetime = NumberRange.new(0.7, 1.1), Rate = 18, Speed = NumberRange.new(2, 4), Acceleration = Vector3.new(0, 5, 0),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, RotSpeed = NumberRange.new(-90, 90) }))
	elseif a.style == "majin" then
		add(emitter(vol, { Texture = TEX_SMOKE, Color = CS(a.color, a.color2), Size = NS(2.2, 3.6), Transparency = NS(0.35, 1),
			Lifetime = NumberRange.new(0.8, 1.3), Rate = 26, Speed = NumberRange.new(2, 4), Acceleration = Vector3.new(0, 6, 0),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, LightEmission = 0.2 }))
		add(emitter(vol, { Texture = TEX_FIRE, Color = CS(a.color, Color3.fromRGB(90, 0, 20)), Size = NS(1.4, 0), Transparency = NS(0.3, 1),
			Lifetime = NumberRange.new(0.4, 0.7), Rate = 30, Speed = NumberRange.new(3, 6),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }))
		-- alında "M" işarəsi
		local head = char:FindFirstChild("Head")
		if head then
			local bb = Instance.new("BillboardGui")
			bb.Name = "MajinMark"
			bb.Size = UDim2.fromOffset(40, 40)
			bb.StudsOffset = Vector3.new(0, 0.25, 0)
			bb.AlwaysOnTop = false
			bb.MaxDistance = 60
			bb.Adornee = head
			bb.Parent = folder
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Font = Enum.Font.GothamBlack
			t.TextScaled = true
			t.Text = "M"
			t.TextColor3 = Color3.fromRGB(220, 20, 40)
			t.TextStrokeTransparency = 0.3
			t.Parent = bb
		end
	else
		-- alov növləri (flame/disc/orb/silver/destroyer/rainbow)
		local rainbow = a.style == "rainbow"
		add(emitter(vol, { Texture = TEX_FIRE, Color = CS(a.color, a.color2), Size = NS(1.8 + order * 0.1, 0), Transparency = NS(0.15, 1),
			Lifetime = NumberRange.new(0.45, 0.8), Rate = base * 3, Speed = NumberRange.new(4, 7), Acceleration = Vector3.new(0, 10, 0),
			SpreadAngle = Vector2.new(10, 10), EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }), rainbow)
		add(emitter(vol, { Texture = TEX_FIRE, Color = CS(a.color2, a.color), Size = NS(3.2, 1), Transparency = NS(0.7, 1),
			Lifetime = NumberRange.new(0.5, 0.8), Rate = base, Speed = NumberRange.new(2, 4), EmissionDirection = Enum.NormalId.Top,
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }), rainbow)
	end

	if a.sparkle then
		add(emitter(vol, { Texture = TEX_SPARK, Color = CS(a.color2, Color3.new(1, 1, 1)), Size = NS(0.5, 0),
			Lifetime = NumberRange.new(0.8, 1.4), Rate = 16, Speed = NumberRange.new(1, 3), Acceleration = Vector3.new(0, 3, 0),
			SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume }), a.style == "rainbow")
	end

	-- xüsusi hissələr
	if a.style == "disc" then
		local disc = fxPart(folder, "Disc", Vector3.new(0.15, 3.4, 3.4), Enum.PartType.Cylinder, a.color, 0.15)
		local w = weldTo(root, disc, CFrame.new(0, 4.2, 0))
		table.insert(info.spinners, { weld = w, base = CFrame.new(0, 4.2, 0), fn = function(t)
			return CFrame.Angles(0, t * 9, 0) * CFrame.Angles(0, 0, math.rad(90))
		end })
	elseif a.style == "orb" then
		local orb = fxPart(folder, "SpiritBomb", Vector3.new(2.6, 2.6, 2.6), Enum.PartType.Ball, a.color, 0.15)
		local w = weldTo(root, orb, CFrame.new(0, 5.4, 0))
		local l = Instance.new("PointLight"); l.Color = a.color; l.Range = 12; l.Brightness = 2; l.Parent = orb
		add(emitter(orb, { Texture = TEX_SPARK, Color = CS(a.color2, a.color), Size = NS(0.6, 0), Lifetime = NumberRange.new(0.6, 1),
			Rate = 20, Speed = NumberRange.new(-3, -1), SpreadAngle = Vector2.new(180, 180) })) -- içəri çəkilən enerji
		table.insert(info.spinners, { weld = w, base = CFrame.new(0, 5.4, 0), fn = function(t)
			return CFrame.new(0, math.sin(t * 2) * 0.25, 0)
		end, part = orb, pulse = true })
	elseif a.style == "destroyer" or a.style == "silver" or a.style == "rainbow" then
		-- bel ətrafında fırlanan halqa
		local ring = fxPart(folder, "AuraRing", Vector3.new(0.12, 5.2, 5.2), Enum.PartType.Cylinder, a.color, 0.35)
		local w = weldTo(root, ring, CFrame.new(0, -1.6, 0))
		local tilt = a.style == "destroyer" and 0.35 or 0
		table.insert(info.spinners, { weld = w, base = CFrame.new(0, -1.6, 0), fn = function(t)
			return CFrame.Angles(tilt, t * 2.5, 0) * CFrame.Angles(0, 0, math.rad(90))
		end, part = ring, rainbow = a.style == "rainbow" })
	end

	if a.bolts then
		for _ = 1, 3 do
			local a0 = Instance.new("Attachment"); a0.Parent = vol
			local a1 = Instance.new("Attachment"); a1.Parent = vol
			local beam = Instance.new("Beam")
			beam.Attachment0 = a0; beam.Attachment1 = a1
			beam.Color = ColorSequence.new(a.style == "rainbow" and Color3.new(1, 1, 1) or a.color2)
			beam.LightEmission = 1
			beam.Width0 = 0.2; beam.Width1 = 0.05
			beam.Segments = 6
			beam.CurveSize0 = 0.8; beam.CurveSize1 = -0.8
			beam.FaceCamera = true
			beam.Enabled = false
			beam.Parent = vol
			table.insert(info.bolts, beam)
		end
	end

	if order >= 4 then
		local l = Instance.new("PointLight")
		l.Color = a.color
		l.Range = 8 + order
		l.Brightness = 1.2
		l.Parent = vol
		info.light = l
	end

	if animate then appearBurst(root, a) end
end

-- Oyunçunu izlə -------------------------------------------------------------
local VisualSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VisualSettings"))

local function refresh(p: Player, animate: boolean)
	local char = p.Character
	local id = p:GetAttribute("Aura")
	-- Settings: "Other Players' Auras" söndürülübsə başqalarının aurası qurulmur
	local hidden = p ~= Players.LocalPlayer and not VisualSettings.Get("PlayerAuras")
	if not char or not id or hidden then
		clear(p)
		return
	end
	local info = active[p]
	if info and info.folder.Parent == char and info.aura.id == id then return end
	build(p, char, id, animate)
end

local function watch(p: Player)
	p:GetAttributeChangedSignal("Aura"):Connect(function()
		-- öz roll-umuz: lent dayanana qədər gözlə (AuraUI "AuraRollHold" qoyur), nəticə əvvəlcədən görünməsin
		if p == Players.LocalPlayer then
			local t0 = os.clock()
			while p:GetAttribute("AuraRollHold") and os.clock() - t0 < 8 do task.wait(0.1) end
		end
		refresh(p, true)
	end)
	p.CharacterAdded:Connect(function(char)
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.2)
		refresh(p, false)
	end)
	if p.Character then task.spawn(refresh, p, false) end
end

for _, p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerAdded:Connect(watch)
Players.PlayerRemoving:Connect(clear)
VisualSettings.Changed:Connect(function(key)
	if key ~= "PlayerAuras" then return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= Players.LocalPlayer then refresh(p, false) end
	end
end)

-- Animasiya: fırlanan hissələr, ildırımlar, rainbow, LOD -----------------------
local boltAcc = 0
RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	boltAcc += dt
	local doBolts = boltAcc >= 0.08
	if doBolts then boltAcc = 0 end
	local now = os.clock()
	local hue = (now * 0.4) % 1
	for p, info in pairs(active) do
		if not info.folder.Parent or not info.root.Parent then
			active[p] = nil
		else
			local near = (info.root.Position - camPos).Magnitude < LOD_RANGE
			if info.near ~= near then
				info.near = near
				for _, e in ipairs(info.emitters) do e.Enabled = near end
			end
			if near then
				local t = now - info.t0
				for _, s in ipairs(info.spinners) do
					s.weld.C0 = s.base * s.fn(t)
					if s.pulse and s.part then
						local k = 2.6 + math.sin(t * 3) * 0.25
						s.part.Size = Vector3.new(k, k, k)
					end
					if s.rainbow and s.part then s.part.Color = Color3.fromHSV(hue, 0.7, 1) end
				end
				if #info.rainbow > 0 then
					local c1 = Color3.fromHSV(hue, 0.8, 1)
					local c2 = Color3.fromHSV((hue + 0.33) % 1, 0.8, 1)
					for _, e in ipairs(info.rainbow) do e.Color = ColorSequence.new(c1, c2) end
					if info.light then info.light.Color = c1 end
				end
				if doBolts and #info.bolts > 0 then
					for _, beam in ipairs(info.bolts) do
						local on = rng:NextNumber() < 0.45
						beam.Enabled = on
						if on then
							local sx = rng:NextNumber() < 0.5 and -1 or 1
							local y = rng:NextNumber(-2.2, 2.2)
							beam.Attachment0.Position = Vector3.new(sx * rng:NextNumber(1.2, 1.8), y, rng:NextNumber(-0.8, 0.8))
							beam.Attachment1.Position = beam.Attachment0.Position + Vector3.new(-sx * rng:NextNumber(0.3, 0.9), rng:NextNumber(0.8, 1.8), rng:NextNumber(-0.4, 0.4))
						end
					end
				end
			end
		end
	end
end)
