-- LocalScript: StarterPlayer/StarterPlayerScripts/WorldAmbience (yalnız client görüntüsü, serverə yük yoxdur)
-- Dünyanı canlandırır:
--   * workspace.GlobalWind: terrain otu və buludlar küləklə hərəkət edir
--   * ağac yarpaqları / sakura tacları küləkdə yellənir (adında Leaves/Leaf/Canopy/Foliage/Blossom/Bush/Crown olan anchored hissələr)
--   * sakura (çəhrayı) taclarından ləçəklər düşür
--   * fənər / məşəl işıqları titrəyir (adında Lantern/Torch/Lamp/Candle/Fire olan modellərdəki PointLight-lar)
--   * kameranın ətrafında havada seyrək işıqlı zərrələr süzülür (dərinlik hissi)
--   * göydə quş dəstələri dövrə vurur, qanad çalır
--   * NPC-lər (King Kai; Lookout-dakılar LookoutNpcs.client.lua-dadır) nəfəs alır, yaxındakı oyunçuya başını çevirir (JointPose "npc" qatı)
-- LOD: yalnız kameraya yaxın olanlar yenilənir; zəif cihazda az ləçək / quş. Settings: VisualSettings "WorldFX".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local JointPose = require(Shared:WaitForChild("JointPose"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))

local player = Players.LocalPlayer
local V = Vector3.new
local nz = math.noise

local LOW = (function()
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local ok, lvl = pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value end)
	return touch or (ok and lvl > 0 and lvl <= 3)
end)()
local FOLIAGE_RANGE = LOW and 140 or 230
local LIGHT_RANGE = 220
local WIND = V(7, 0, 3.5)

local function enabled(): boolean return VisualSettings.Get("WorldFX") end

-- part-statue NPCs (shopkeepers etc.) have face parts; their "Crown" hair is not a tree crown (NpcLife moves them)
local faceCache = setmetatable({}, { __mode = "k" })
local function hasFace(m: Model): boolean
	local v = faceCache[m]
	if v == nil then
		v = m:GetAttribute("Service") ~= nil
		if not v then
			for _, c in m:GetChildren() do
				local n = c.Name:lower()
				if c:IsA("BasePart") and (n:find("eye", 1, true) or n:find("mouth", 1, true) or n:find("iris", 1, true)) then v = true break end
			end
		end
		faceCache[m] = v
	end
	return v
end

-- öz yaratdığımız / animasiyalı obyektlərin içinə girmirik
local function skipAncestor(inst: Instance): boolean
	local cur = inst.Parent
	while cur and cur ~= workspace do
		local n = cur.Name
		if n:sub(1, 4) == "KFF_" or n:sub(1, 5) == "_KFF_" then return true end
		-- personajlar, NPC-lər və rig modelləri (fighterlər, cutscene / boss modelləri) öz animasiyasını idarə edir
		if cur:IsA("Model") and (cur:GetAttribute("Rig") or cur:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(cur) or hasFace(cur)) then return true end
		cur = cur.Parent
	end
	return false
end

---------------------------------------------------------------- yarpaqlar + ləçəklər
local FOLIAGE_WORDS = { "leaves", "leaf", "canopy", "foliage", "blossom", "bush", "crown", "sakura" }
local foliage = {} -- { part, base, pivot, ph, amp, petals }
local known = setmetatable({}, { __mode = "k" })

local function isFoliage(p: BasePart): boolean
	if not p.Anchored or p.Transparency >= 1 then return false end
	local n = p.Name:lower()
	if n:find("trunk") or n:find("stem") or n:find("pot") then return false end
	for _, w in FOLIAGE_WORDS do
		if n:find(w, 1, true) then return true end
	end
	-- adı ümumi olsa da, ağac modelinin içində yaşıl / çəhrayı iri hissə
	local m = p.Parent
	if m and m:IsA("Model") then
		local mn = m.Name:lower()
		if (mn:find("tree") or mn:find("sakura") or mn:find("blossom")) and not mn:find("dead") then
			local c = p.Color
			local green = c.G > c.R * 1.1 and c.G > c.B
			local pink = c.R > 0.75 and c.B > 0.55 and c.G < c.R * 0.9
			return (green or pink) and p.Size.Magnitude > 3
		end
	end
	return false
end

local function isPink(c: Color3): boolean
	return c.R > 0.78 and c.B > 0.55 and c.G < c.R * 0.88
end

local function addPetals(p: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Name = "KFF_Petals"
	e.Color = ColorSequence.new(p.Color:Lerp(Color3.new(1, 1, 1), 0.25), p.Color)
	e.LightInfluence = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0.2) })
	e.Squash = NumberSequence.new(-0.6)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(5, 8)
	e.Speed = NumberRange.new(0.4, 1.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = V(1.4, -1.3, 0.7)
	e.Drag = 0.6
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-140, 140)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Rate = LOW and 0.6 or 1.6
	e.Enabled = false
	e.Parent = p
	return e
end

local function track(p: Instance)
	if known[p] or not p:IsA("BasePart") then return end
	if not p.Anchored or p.Name:sub(1, 4) == "KFF_" then return end
	if not isFoliage(p) or skipAncestor(p) then return end
	known[p] = true
	local pos = p.Position
	local f = {
		part = p, base = p.CFrame,
		pivot = pos - V(0, p.Size.Y * 0.65, 0),
		ph = (pos.X * 0.13 + pos.Z * 0.07) % (math.pi * 2),
		amp = math.clamp(0.24 / math.max(p.Size.Y, 3), 0.008, 0.03),
		active = false,
	}
	if isPink(p.Color) then f.petals = addPetals(p) end
	table.insert(foliage, f)
end

---------------------------------------------------------------- havada zərrələr (bir emitter, kameranı izləyir)
local motes: { part: Part, e: ParticleEmitter }? = nil
local function stepMotes(camPos: Vector3, on: boolean)
	if LOW then return end
	local m = motes
	if not m then
		if not on then return end
		local p = Instance.new("Part")
		p.Name = "KFF_Motes"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = V(90, 30, 90)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 244, 214))
		e.LightEmission, e.LightInfluence = 0.6, 0.3
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(5, 8)
		e.Speed = NumberRange.new(0.2, 0.8)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = V(0.25, 0.08, 0.12)
		e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		e.Rate = 9
		e.Parent = p
		p.Parent = workspace
		m = { part = p, e = e }
		motes = m
	end
	if m.e.Enabled ~= on then m.e.Enabled = on end
	if on and (m.part.Position - camPos).Magnitude > 12 then m.part.CFrame = CFrame.new(camPos) end
end

---------------------------------------------------------------- fənərlər
local LIGHT_WORDS = { "lantern", "torch", "lamp", "candle", "fire", "brazier" }
local lights = {} -- { light, bright, range, ph, pos }
local knownL = setmetatable({}, { __mode = "k" })

local function trackLight(l: Instance)
	if knownL[l] or not l:IsA("PointLight") then return end
	if l:GetAttribute("NoFlicker") then return end
	local holder = l.Parent
	if not (holder and holder:IsA("BasePart")) or holder:GetAttribute("NoFlicker") then return end
	if holder.Name == "CeilingLamp" then return end
	local cur, hit = holder, false
	for _ = 1, 3 do
		if not cur or cur == workspace then break end
		local n = cur.Name:lower()
		for _, w in LIGHT_WORDS do
			if n:find(w, 1, true) then hit = true break end
		end
		if hit then break end
		cur = cur.Parent
	end
	if not hit or skipAncestor(l) then return end
	knownL[l] = true
	table.insert(lights, { light = l, bright = l.Brightness, range = l.Range, ph = math.random() * 100, part = holder, active = false })
end

---------------------------------------------------------------- quşlar
local birdFolder = Instance.new("Folder")
birdFolder.Name = "KFF_Birds"
birdFolder.Parent = workspace
local flocks = {}

local function birdPart(color: Color3, size: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Color, p.Size = color, size
	p.Parent = birdFolder
	return p
end

local function makeFlock(center: Vector3, radius: number, count: number, speed: number, color: Color3)
	local fl = { center = center, radius = radius, speed = speed, birds = {}, ph = math.random() * 6 }
	for i = 1, count do
		local s = 0.8 + math.random() * 0.4
		table.insert(fl.birds, {
			body = birdPart(color, V(0.5, 0.4, 1.3) * s),
			wl = birdPart(color:Lerp(Color3.new(1, 1, 1), 0.15), V(1.5, 0.1, 0.6) * s),
			wr = birdPart(color:Lerp(Color3.new(1, 1, 1), 0.15), V(1.5, 0.1, 0.6) * s),
			s = s,
			off = V((math.random() - 0.5) * 10, (math.random() - 0.5) * 4, (math.random() - 0.5) * 10) + V(0, 0, -i * 2.2),
			flap = math.random() * 6,
		})
	end
	table.insert(flocks, fl)
end

task.defer(function()
	-- mərkəzlər: spawn / plaza ətrafı, oyunçunun ilk yerindən asılı deyil
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	local hub = spawn and spawn.Position or V(0, 0, 0)
	local n = LOW and 4 or 7
	makeFlock(hub + V(0, 75, 0), 90, n, 0.12, Color3.fromRGB(70, 66, 74))
	makeFlock(hub + V(260, 95, -180), 120, n, 0.09, Color3.fromRGB(235, 235, 240))
	if not LOW then makeFlock(hub + V(-280, 85, 240), 100, n, 0.1, Color3.fromRGB(80, 70, 60)) end
end)

local birdParts, birdCfs = {}, {}
local function stepBirds(t: number, cam: Camera?, camPos: Vector3, on: boolean)
	table.clear(birdParts)
	table.clear(birdCfs)
	for _, fl in flocks do
		local visible = on and (fl.center - camPos).Magnitude < 700
		if visible and cam then
			local a = t * fl.speed + fl.ph
			local lead = fl.center + V(math.cos(a) * fl.radius, math.sin(a * 2.3) * 6, math.sin(a) * fl.radius)
			local _, onScreen = cam:WorldToViewportPoint(lead)
			if not onScreen and (lead - camPos).Magnitude > 140 then visible = false end
		end
		for _, b in fl.birds do
			if not visible then
				if b.body.Transparency < 1 then b.body.Transparency, b.wl.Transparency, b.wr.Transparency = 1, 1, 1 end
				continue
			end
			if b.body.Transparency > 0 then b.body.Transparency, b.wl.Transparency, b.wr.Transparency = 0, 0, 0 end
			local a = t * fl.speed + fl.ph
			local lead = fl.center + V(math.cos(a) * fl.radius, math.sin(a * 2.3) * 6, math.sin(a) * fl.radius)
			local fwd = V(-math.sin(a), 0, math.cos(a))
			local frame = CFrame.lookAt(lead, lead + fwd) * CFrame.Angles(0, 0, -0.25) -- dövrə içinə yatır
			local cf = frame * CFrame.new(b.off)
			local flap = math.sin(t * 9 + b.flap) * 0.7
			table.insert(birdParts, b.body); table.insert(birdCfs, cf)
			table.insert(birdParts, b.wl); table.insert(birdCfs, cf * CFrame.new(-0.25 * b.s, 0.1, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-0.75 * b.s, 0, 0))
			table.insert(birdParts, b.wr); table.insert(birdCfs, cf * CFrame.new(0.25 * b.s, 0.1, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(0.75 * b.s, 0, 0))
		end
	end
	if #birdParts > 0 then pcall(workspace.BulkMoveTo, workspace, birdParts, birdCfs, Enum.BulkMoveMode.FireCFrameChanged) end
end

---------------------------------------------------------------- NPC-lər
local NPC_NAMES = { KingKaiNPC = true, ["King Kai"] = true }
local npcs = {}
local knownN = setmetatable({}, { __mode = "k" })
local function trackNpc(m: Instance)
	if knownN[m] or not m:IsA("Model") then return end
	if not (NPC_NAMES[m.Name] or m:GetAttribute("NPC")) then return end
	if not m:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(m) then return end
	knownN[m] = true
	table.insert(npcs, { m = m, ph = math.random() * 6, yaw = 0, pitch = 0 })
end
-- tək bir başlanğıc skanı (3 ayrı GetDescendants əvəzinə)
task.defer(function()
	local n = 0
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			track(d)
		elseif d:IsA("PointLight") then
			trackLight(d)
		elseif d:IsA("Model") then
			trackNpc(d)
		end
		n += 1
		if n % 4000 == 0 then task.wait() end
	end
	workspace.DescendantAdded:Connect(function(d)
		local name = d.Name
		if name:sub(1, 4) == "KFF_" or name:sub(1, 5) == "_KFF_" then return end
		if d:IsA("BasePart") then
			if d.Anchored then task.defer(track, d) end
		elseif d:IsA("PointLight") then
			task.defer(trackLight, d)
		elseif d:IsA("Model") then
			task.defer(trackNpc, d)
		end
	end)
end)

local function stepNpcs(t: number, dt: number, camPos: Vector3, on: boolean)
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	for i = #npcs, 1, -1 do
		local n = npcs[i]
		local m = n.m
		if not m.Parent then
			table.remove(npcs, i)
			continue
		end
		local torso = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")
		if not on or not torso or (torso.Position - camPos).Magnitude > 120 then
			JointPose.clear(m, "npc")
			continue
		end
		-- yaxındakı oyunçuya bax (30 stud), yoxsa yavaş ətrafa
		local yawT, pitchT = math.sin(t * 0.25 + n.ph) * 0.35, 0
		if head and (head.Position - torso.Position).Magnitude < 30 then
			local lp = torso.CFrame:PointToObjectSpace(head.Position)
			yawT = math.clamp(math.atan2(-lp.X, -lp.Z), -1.0, 1.0)
			pitchT = math.clamp(math.atan2(lp.Y - 1.6, math.sqrt(lp.X * lp.X + lp.Z * lp.Z)), -0.35, 0.35)
		end
		local k = 1 - math.exp(-4 * dt)
		n.yaw += (yawT - n.yaw) * k
		n.pitch += (pitchT - n.pitch) * k
		local br = math.sin(t * 1.7 + n.ph)
		JointPose.set(m, "npc", "Neck", CFrame.Angles(n.pitch * 0.8, n.yaw * 0.75, 0))
		JointPose.set(m, "npc", "Waist", CFrame.Angles(br * 0.025, n.yaw * 0.25, 0))
		JointPose.set(m, "npc", "RightShoulder", CFrame.Angles(br * 0.03, 0, 0))
		JointPose.set(m, "npc", "LeftShoulder", CFrame.Angles(br * 0.03, 0, 0))
	end
end

---------------------------------------------------------------- dövr
local lastFol, lastLight, lastLod, lastT = 0, 0, 0, os.clock()
local wasOn = nil
local parts, cfs = {}, {}

RunService.PreRender:Connect(function()
	local t = os.clock()
	local dt = math.min(t - lastT, 0.1)
	lastT = t
	local on = enabled()
	local c = workspace.CurrentCamera
	local camPos = c and c.CFrame.Position or Vector3.zero

	if on ~= wasOn then
		wasOn = on
		workspace.GlobalWind = on and WIND or Vector3.zero
		if not on then
			-- hər şeyi yerinə qaytar
			table.clear(parts)
			table.clear(cfs)
			for _, f in foliage do
				if f.active and f.part.Parent then
					table.insert(parts, f.part)
					table.insert(cfs, f.base)
				end
				f.active = false
				if f.petals then f.petals.Enabled = false end
			end
			if #parts > 0 then pcall(workspace.BulkMoveTo, workspace, parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
			for _, L in lights do
				if L.active and L.light.Parent then L.light.Brightness, L.light.Range = L.bright, L.range end
				L.active = false
			end
		end
	end

	stepMotes(camPos, on and c ~= nil and c.CameraType == Enum.CameraType.Custom)
	stepBirds(t, c, camPos, on)
	stepNpcs(t, dt, camPos, on)
	if not on then return end

	-- ləçək LOD (saniyədə 1 dəfə)
	if t - lastLod > 1 then
		lastLod = t
		for _, f in foliage do
			if f.petals and f.part.Parent then
				f.petals.Enabled = (f.part.Position - camPos).Magnitude < 160
			end
		end
	end

	-- yarpaqlar ~24 FPS (yalnız ekranda və yaxındakılar; uzaqlaşanlar yerinə qayıdır)
	if t - lastFol >= 1 / 24 then
		lastFol = t
		table.clear(parts)
		table.clear(cfs)
		local gust = 0.75 + 0.5 * (nz(t * 0.15, 3.3) + 0.5) -- vaxtaşırı güclü külək
		for i = #foliage, 1, -1 do
			local f = foliage[i]
			local p = f.part
			if not p.Parent then
				table.remove(foliage, i)
			else
				local dist = (f.base.Position - camPos).Magnitude
				local inView = dist < FOLIAGE_RANGE
				if inView and c and dist > 28 then
					local _, seen = c:WorldToViewportPoint(f.base.Position)
					inView = seen
				end
				if inView then
					f.active = true
					local a = f.amp * gust * (math.sin(t * 1.3 + f.ph) + 0.45 * math.sin(t * 3.1 + f.ph * 1.7))
					local b = f.amp * gust * 0.6 * math.sin(t * 1.05 + f.ph * 0.6)
					local pv = f.pivot
					table.insert(parts, p)
					table.insert(cfs, CFrame.new(pv) * CFrame.Angles(b, 0, a) * CFrame.new(-pv) * f.base)
				elseif f.active then
					f.active = false
					table.insert(parts, p)
					table.insert(cfs, f.base)
				end
			end
		end
		if #parts > 0 then pcall(workspace.BulkMoveTo, workspace, parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	end

	-- fənərlər ~15 FPS
	if t - lastLight >= 1 / 15 then
		lastLight = t
		for i = #lights, 1, -1 do
			local L = lights[i]
			local l = L.light
			if not l.Parent then
				table.remove(lights, i)
			elseif l.Enabled and (L.part.Position - camPos).Magnitude < LIGHT_RANGE then
				L.active = true
				local f = 0.86 + 0.1 * nz(t * 2.6, L.ph) + 0.06 * nz(t * 9, L.ph + 7)
				l.Brightness = L.bright * f
				l.Range = L.range * (0.96 + 0.04 * f)
			elseif L.active then
				L.active = false
				l.Brightness, l.Range = L.bright, L.range
			end
		end
	end
end)
