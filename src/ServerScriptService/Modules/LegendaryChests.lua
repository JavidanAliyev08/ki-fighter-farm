-- ModuleScript: ServerScriptService/Modules/LegendaryChests
-- Broly qələbəsindən sonra mükafat sandıqları: bossdan uçub hər oyunçunun yanına düşür, rarity rəngində parlayır
-- (neon zolaqlar, işıq, aura hissəcikləri, göyə qalxan işıq sütunu, ad yazısı). Yalnız sahibi açır (ProximityPrompt);
-- açılanda mükafat verilir. Vaxt bitəndə açılmamış sandıq avtomatik toplanır.
-- Atributlar (client LegendaryChests oxuyur): Owner (UserId), Rarity, Opened
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Notify = require(script.Parent:WaitForChild("Notify"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local C = require(Shared:WaitForChild("LegendaryBossConfig"))

local Chests = {}

local V = Vector3.new
local folder: Folder

local ORDER = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Divine = 7, Secret = 8 }

local function getFolder(): Folder
	if folder and folder.Parent then return folder end
	folder = Instance.new("Folder")
	folder.Name = "_LegendaryChests"
	folder.Parent = workspace
	return folder
end

local function colorOf(rarity: string): Color3
	local r = Config.RarityById[rarity]
	return r and r.color or Color3.new(1, 1, 1)
end

local function newPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function seq(a: number, b: number) return NumberSequence.new(a, b) end

-- sandıq modeli (yerdəki mövqe = cf, alt mərkəz)
local function build(rarity: string, label: string, ownerId: number, ownerName: string): Model
	local color = colorOf(rarity)
	local ord = ORDER[rarity] or 3
	local m = Instance.new("Model")
	m.Name = "LegendaryChest"
	local cf = CFrame.new()
	local body = newPart(m, "Body", V(3.4, 1.9, 2.3), cf * CFrame.new(0, 0.95, 0), Color3.fromRGB(85, 52, 30), Enum.Material.Wood)
	m.PrimaryPart = body
	-- qapaq (arxa kənardan menteşə: Hinge)
	local lid = newPart(m, "Lid", V(3.5, 0.9, 2.4), cf * CFrame.new(0, 2.35, 0), Color3.fromRGB(70, 42, 24), Enum.Material.Wood)
	local hinge = newPart(m, "Hinge", V(0.2, 0.2, 0.2), cf * CFrame.new(0, 1.9, 1.2), color, Enum.Material.Neon)
	hinge.Transparency = 1
	-- rarity zolaqları + kilid (neon)
	for _, x in ipairs({ -1.25, 1.25 }) do
		newPart(m, "Trim", V(0.28, 1.95, 2.36), cf * CFrame.new(x, 0.95, 0), color, Enum.Material.Neon)
		newPart(m, "LidTrim", V(0.3, 0.95, 2.46), cf * CFrame.new(x, 2.35, 0), color, Enum.Material.Neon)
	end
	newPart(m, "Rim", V(3.55, 0.22, 2.45), cf * CFrame.new(0, 1.9, 0), color, Enum.Material.Neon)
	newPart(m, "Lock", V(0.6, 0.7, 0.25), cf * CFrame.new(0, 1.85, -1.22), Color3.fromRGB(255, 220, 120), Enum.Material.Neon)
	-- içindəki parıltı (açılanda görünür)
	local core = newPart(m, "Core", V(2.2, 2.2, 2.2), cf * CFrame.new(0, 1.7, 0), color, Enum.Material.Neon)
	core.Shape = Enum.PartType.Ball
	core.Transparency = 1
	-- yerdə aura dairəsi
	local ring = newPart(m, "AuraRing", V(0.12, 7 + ord * 0.6, 7 + ord * 0.6), cf * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.55

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 10 + ord * 2
	light.Brightness = 1.5 + ord * 0.4
	light.Parent = body

	-- aura: rarity rəngində yuxarı qalxan parıltılar + duman
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(color)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = seq(0.1, 1)
	sparks.Lifetime = NumberRange.new(1, 1.8)
	sparks.Speed = NumberRange.new(2, 5)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.Rate = 6 + ord * 4
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = body
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "Mist"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(color)
	mist.LightEmission = 0.8
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 3.5) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
	mist.Lifetime = NumberRange.new(1.5, 2.5)
	mist.Speed = NumberRange.new(0.5, 1.5)
	mist.Rate = 3 + ord * 1.5
	mist.EmissionDirection = Enum.NormalId.Top
	mist.Parent = ring
	local burst = sparks:Clone()
	burst.Name = "Burst"
	burst.Rate = 0
	burst.Speed = NumberRange.new(10, 22)
	burst.SpreadAngle = Vector2.new(70, 70)
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	burst.Parent = core

	-- göyə qalxan işıq sütunu (rarity yüksəldikcə hündür)
	local a0 = Instance.new("Attachment")
	a0.Position = V(0, -0.9, 0)
	a0.Parent = body
	local a1 = Instance.new("Attachment")
	a1.Position = V(0, 12 + ord * 5, 0)
	a1.Parent = body
	local beam = Instance.new("Beam")
	beam.Name = "Pillar"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(color)
	beam.LightEmission = 1
	beam.Width0 = 1.6 + ord * 0.15
	beam.Width1 = 0.3
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	beam.Parent = body

	-- ad yazısı
	local bb = Instance.new("BillboardGui")
	bb.Name = "Label"
	bb.Size = UDim2.new(0, 220, 0, 54)
	bb.StudsOffset = V(0, 3.4, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 140
	bb.Parent = body
	local function lbl(text: string, y: number, h: number, col: Color3)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, h, 0)
		t.Position = UDim2.new(0, 0, y, 0)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextColor3 = col
		t.Text = text
		local s = Instance.new("UIStroke")
		s.Thickness = 2
		s.Parent = t
		t.Parent = bb
		return t
	end
	lbl(string.upper(rarity) .. " CHEST", 0, 0.42, color).Name = "Rarity"
	lbl(label, 0.42, 0.34, Color3.new(1, 1, 1)).Name = "Reward"
	lbl(ownerName, 0.76, 0.24, Color3.fromRGB(200, 200, 200)).Name = "Owner"

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = rarity .. " Chest"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	m:SetAttribute("Owner", ownerId)
	m:SetAttribute("Rarity", rarity)
	m:SetAttribute("Opened", false)
	return m
end

local function groundAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	local ignore = { getFolder() }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	local lf = workspace:FindFirstChild("_LegendaryFight")
	if lf then table.insert(ignore, lf) end
	params.FilterDescendantsInstances = ignore
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(pos + V(0, 25, 0), V(0, -80, 0), params)
	return hit and hit.Position or pos
end

-- bossdan sandığın yerinə qövs üzrə uçuş, sonra yerə dəymə
local function fly(m: Model, from: Vector3, to: CFrame, dur: number)
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not m.Parent then conn:Disconnect() return end
		local k = math.clamp((os.clock() - t0) / dur, 0, 1)
		local p = from:Lerp(to.Position, k) + V(0, math.sin(k * math.pi) * 18, 0)
		m:PivotTo(CFrame.new(p) * to.Rotation * CFrame.Angles(0, (1 - k) * 8, 0))
		if k >= 1 then
			conn:Disconnect()
			m:PivotTo(to)
		end
	end)
end

local function open(m: Model, player: Player, labelOf: () -> string, grant: () -> (), auto: boolean)
	if m:GetAttribute("Opened") then return end
	m:SetAttribute("Opened", true)
	local body = m.PrimaryPart
	local prompt = body and body:FindFirstChildOfClass("ProximityPrompt")
	if prompt then prompt.Enabled = false end
	local ok, err = pcall(grant)
	if not ok then warn("[LegendaryChests] " .. tostring(err)) end
	if player.Parent then
		Notify.Send(player, (auto and "Chest auto-collected: " or "") .. labelOf(), "success")
	end
	-- qapaq açılır, içindən parıltı və hissəcik partlayışı
	local lid, hinge, core = m:FindFirstChild("Lid"), m:FindFirstChild("Hinge"), m:FindFirstChild("Core")
	if lid and hinge then
		local rel = hinge.CFrame:ToObjectSpace(lid.CFrame)
		local trims = {}
		for _, t in ipairs(m:GetChildren()) do
			if t.Name == "LidTrim" then table.insert(trims, { t, hinge.CFrame:ToObjectSpace(t.CFrame) }) end
		end
		local t0 = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			if not lid.Parent then conn:Disconnect() return end
			local k = math.clamp((os.clock() - t0) / 0.35, 0, 1)
			local rot = hinge.CFrame * CFrame.Angles(math.rad(110) * (1 - (1 - k) ^ 3), 0, 0)
			lid.CFrame = rot * rel
			for _, tr in ipairs(trims) do tr[1].CFrame = rot * tr[2] end
			if k >= 1 then conn:Disconnect() end
		end)
	end
	if core then
		core.Transparency = 0.2
		local burst = core:FindFirstChild("Burst")
		if burst then burst:Emit(70) end
		TweenService:Create(core, TweenInfo.new(1.2), { Size = V(6, 6, 6), Transparency = 1 }):Play()
	end
	task.delay(2.2, function()
		if m.Parent then m:Destroy() end
	end)
end

-- rewards: { { rarity = "Epic", label = "+5B Ki", grant = function() ... end }, ... }
function Chests.Spawn(player: Player, from: Vector3, rewards)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local base = root and root.Position or from
	local n = #rewards
	for i, r in ipairs(rewards) do
		local a = (i - 1) / math.max(1, n) * math.pi * 2 + math.random() * 0.4
		local spot = groundAt(base + V(math.cos(a) * 7, 0, math.sin(a) * 7))
		local face = CFrame.lookAt(spot, Vector3.new(base.X, spot.Y, base.Z))
		-- r.ki varsa yazı oyunçunun hazırkı Ki səviyyəsi ilə qurulur (səviyyə qalxanda sandığın yazısı da yenilənir)
		local function labelOf(): string
			return r.ki and ("+" .. Config.FormatKi(r.ki, player) .. " Ki") or r.label
		end
		local m = build(r.rarity, labelOf(), player.UserId, player.DisplayName)
		if r.ki then
			local conn = player:GetAttributeChangedSignal("KiTierMult"):Connect(function()
				local lbl = m:FindFirstChild("Reward", true)
				if lbl and lbl:IsA("TextLabel") then lbl.Text = labelOf() end
			end)
			m.Destroying:Once(function() conn:Disconnect() end)
		end
		m:PivotTo(CFrame.new(from))
		m.Parent = getFolder()
		task.delay((i - 1) * 0.18, function()
			if m.Parent then fly(m, from, face, C.Chests.dropTime) end
		end)
		local prompt = m.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
		prompt.Triggered:Connect(function(who: Player)
			if who ~= player then
				Notify.Send(who, "This chest belongs to " .. player.DisplayName, "error")
				return
			end
			open(m, player, labelOf, r.grant, false)
		end)
		task.delay(C.Chests.lifetime, function()
			if m.Parent and not m:GetAttribute("Opened") then
				if player.Parent then
					open(m, player, labelOf, r.grant, true)
				else
					m:Destroy()
				end
			end
		end)
	end
end

-- Ki / zenkai payına görə rarity
function Chests.TierFor(list, share: number): string
	for _, e in ipairs(list) do
		if share >= e[1] then return e[2] end
	end
	return list[#list][2]
end

return Chests
