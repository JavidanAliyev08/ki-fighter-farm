-- Builds Workspace.Cutscenes.BrolyRage (crack, Cam1..Cam12, BrolyInjuredPosition, BrolyPhase2Position),
-- ReplicatedStorage.Remotes.BrolyRageCutscene and placeholder sounds in ReplicatedStorage.Sounds.
-- Crack is placed under Workspace.Bosses.Broly (fallback: LegendaryArena.Origin, then CENTER_FALLBACK).
-- Set attribute Locked = true on the BrolyRage folder to keep hand-tuned parts (build skips it).

local CENTER_FALLBACK = Vector3.new(2400, 220, -2400) -- LegendaryArena.build.lua ORIGIN (arena hələ qurulmayıbsa)
local CRACK_LENGTH = 64 -- along X (Broly lies along X, head toward +X)
local CRACK_WIDTH = 14 -- along Z
local TERRAIN_DEPTH = 5

local SOUND_IDS = { -- paste your sound IDs here (rbxassetid://...)
	BrolyLowBreathing = "",
	GroundCrack = "",
	RageGrowl = "",
	PowerUp = "",
	TransformScream = "",
	CosmicBreak = "",
	FinalBassHit = "",
	Phase2BossTheme = "",
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ROCK = Color3.fromRGB(78, 66, 58)
local ROCK_DARK = Color3.fromRGB(32, 27, 25)

local function anchorPoint(): Vector3
	local bosses = workspace:FindFirstChild("Bosses")
	local broly = bosses and bosses:FindFirstChild("Broly")
	if broly and broly:IsA("Model") then
		return broly:GetPivot().Position
	end
	local arena = workspace:FindFirstChild("LegendaryArena")
	local origin = arena and arena:FindFirstChild("Origin")
	if origin and origin:IsA("BasePart") then
		return origin.Position
	end
	return CENTER_FALLBACK
end

local function groundHit(pos: Vector3, ignore: { Instance }): (number, boolean)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = table.clone(ignore)
	for _ = 1, 25 do
		params.FilterDescendantsInstances = exclude
		local hit = workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -400, 0), params)
		if not hit then
			return pos.Y, false
		end
		local inst = hit.Instance
		if inst:IsA("Terrain") then
			return hit.Position.Y, true
		end
		if inst.CanCollide and inst.Transparency < 0.9 then
			return hit.Position.Y, false
		end
		table.insert(exclude, inst)
	end
	return pos.Y, false
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function marker(parent: Instance, name: string, cf: CFrame): Part
	local p = part(parent, name, Vector3.new(1, 1, 1), cf, Color3.fromRGB(255, 80, 80), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function cam(parent: Instance, name: string, pos: Vector3, lookAt: Vector3, track: string?)
	local p = marker(parent, name, CFrame.lookAt(pos, lookAt))
	p.Size = Vector3.new(0.6, 0.6, 1.2)
	p:SetAttribute("FocusDistance", (lookAt - pos).Magnitude)
	if track then
		p:SetAttribute("Track", track)
		p:SetAttribute("TrackFrom", lookAt)
	end
end

local function ensureRemote()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	if not remotes:FindFirstChild("BrolyRageCutscene") then
		local r = Instance.new("RemoteEvent")
		r.Name = "BrolyRageCutscene"
		r.Parent = remotes
	end
end

local function ensureSounds()
	local folder = ReplicatedStorage:FindFirstChild("Sounds")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Sounds"
		folder.Parent = ReplicatedStorage
	end
	for name, id in pairs(SOUND_IDS) do
		local s = folder:FindFirstChild(name)
		if not s then
			s = Instance.new("Sound")
			s.Name = name
			s.Volume = 0.8
			s.Looped = name == "Phase2BossTheme" or name == "BrolyLowBreathing"
			s.Parent = folder
		end
		if s:IsA("Sound") and id ~= "" then
			s.SoundId = id
		end
	end
end

return function()
	ensureRemote()
	ensureSounds()

	local root = workspace:FindFirstChild("Cutscenes")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Cutscenes"
		root.Parent = workspace
	end
	local old = root:FindFirstChild("BrolyRage")
	if old and old:GetAttribute("Locked") == true then
		return
	end
	if old then
		old:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "BrolyRage"
	folder:SetAttribute("Locked", false)

	local center = anchorPoint()
	local ignore: { Instance } = {}
	local bosses = workspace:FindFirstChild("Bosses")
	if bosses then
		table.insert(ignore, bosses)
	end
	local gy, isTerrain = groundHit(center, ignore)
	local G = Vector3.new(center.X, gy, center.Z)
	local floorY = isTerrain and (gy - TERRAIN_DEPTH) or (gy + 0.05)
	local bodyY = floorY + 1.0
	local rng = Random.new(4815)

	if isTerrain then
		workspace.Terrain:FillBlock(CFrame.new(G + Vector3.new(0, -TERRAIN_DEPTH / 2 + 0.5, 0)), Vector3.new(CRACK_LENGTH, TERRAIN_DEPTH + 1, CRACK_WIDTH), Enum.Material.Air)
		for i = 1, 8 do
			local x = rng:NextNumber(-CRACK_LENGTH / 2, CRACK_LENGTH / 2)
			local cf = CFrame.new(G + Vector3.new(x, -TERRAIN_DEPTH / 2 + 0.5, rng:NextNumber(-2, 2))) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0)
			workspace.Terrain:FillBlock(cf, Vector3.new(rng:NextNumber(8, 14), TERRAIN_DEPTH + 1, CRACK_WIDTH + rng:NextNumber(1, 5)), Enum.Material.Air)
		end
	end

	-- Crack geometry
	local crack = Instance.new("Model")
	crack.Name = "Crack"
	crack.Parent = folder
	local segs = 8
	for i = 1, segs do
		local x = -CRACK_LENGTH / 2 + (i - 0.5) * CRACK_LENGTH / segs
		local w = CRACK_WIDTH * rng:NextNumber(0.75, 1.0) * (1 - math.abs(x) / CRACK_LENGTH * 0.9)
		part(crack, "CrackFloor", Vector3.new(CRACK_LENGTH / segs + 1, 0.4, w), CFrame.new(G.X + x, floorY - 0.2, G.Z) * CFrame.Angles(0, rng:NextNumber(-0.12, 0.12), 0), ROCK_DARK, Enum.Material.Basalt)
	end
	for side = -1, 1, 2 do
		for i = 1, 12 do
			local x = -CRACK_LENGTH / 2 + (i - 0.5) * CRACK_LENGTH / 12 + rng:NextNumber(-1.5, 1.5)
			local taper = 1 - math.abs(x) / CRACK_LENGTH * 0.9
			local z = side * (CRACK_WIDTH / 2 * taper + rng:NextNumber(0.5, 2))
			local h = rng:NextNumber(2.5, 5.5)
			local size = Vector3.new(rng:NextNumber(5, 8), h, rng:NextNumber(2.5, 4.5))
			local cf = CFrame.new(G.X + x, gy + h / 2 - 1.2, G.Z + z)
				* CFrame.Angles(side * rng:NextNumber(0.25, 0.6), rng:NextNumber(-0.35, 0.35), rng:NextNumber(-0.2, 0.2))
			part(crack, "RimRock", size, cf, ROCK:Lerp(ROCK_DARK, rng:NextNumber(0, 0.4)), Enum.Material.Slate)
		end
	end
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local len = rng:NextNumber(10, 26)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local start = G + Vector3.new(dir.X * CRACK_LENGTH * 0.35, 0, dir.Z * CRACK_WIDTH * 0.6)
		local mid = start + dir * len / 2
		local p = part(crack, "BranchCrack", Vector3.new(0.7, 0.12, len), CFrame.lookAt(Vector3.new(mid.X, gy + 0.06, mid.Z), Vector3.new(mid.X, gy + 0.06, mid.Z) + dir), ROCK_DARK, Enum.Material.Basalt)
		p.CanCollide = false
	end
	for _, d in ipairs(crack:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanQuery = d.Name == "CrackFloor"
		end
	end

	-- Markers
	local B = Vector3.new(G.X, bodyY, G.Z)
	local front = Vector3.new(-1, 0, 0) -- upright Broly faces -X
	local injured = marker(folder, "BrolyInjuredPosition", CFrame.lookAt(B, B + front))
	injured:SetAttribute("FloorY", floorY)
	injured:SetAttribute("GroundY", gy)
	injured:SetAttribute("EdgeHalfX", CRACK_LENGTH / 2 + 3)
	injured:SetAttribute("EdgeHalfZ", CRACK_WIDTH / 2 + 3)

	local P2 = Vector3.new(G.X, gy + 0.5, G.Z - (CRACK_WIDTH / 2 + 10))
	local phase2 = marker(folder, "BrolyPhase2Position", CFrame.lookAt(P2, P2 + front))
	phase2:SetAttribute("GroundY", gy)

	-- Camera waypoints in rig space (LegendaryBossRig: origin = crack floor, Broly faces local -Z = world -X,
	-- lying on his back with the head toward local +Z). Rig is ~11 studs tall, x2.1 after the transformation.
	local O = CFrame.lookAt(Vector3.new(G.X, floorY, G.Z), Vector3.new(G.X - 1, floorY, G.Z))
	local function L(x: number, y: number, z: number): Vector3
		return (O * CFrame.new(x, y, z)).Position
	end

	cam(folder, "Cam1", L(3.5, 0.9, 11.5), L(0, 1.2, 5.7), "Head")
	cam(folder, "Cam2", L(-9, 7, 3), L(0, 1, 2.5))
	cam(folder, "Cam3", L(0, 14, -24), L(0, 1, 3))
	cam(folder, "Cam4", L(1.2, 6.5, 2.4), L(0, 3, 5), "Eyes")
	cam(folder, "Cam5", L(-30, 16, -24), L(0, 3, 3))
	cam(folder, "Cam6", L(-4, 0.9, -9), L(0, 6, 0), "Chest")
	cam(folder, "Cam7", L(-1.5, 8.6, -6.5), L(0, 8.2, -1.2), "Head")
	cam(folder, "Cam8", L(-55, 16, -62), L(0, 14, 0))
	cam(folder, "Cam9", L(-75, 8, -85), L(0, 90, 0))
	cam(folder, "Cam10", L(-4, 1.5, -10), L(0, 34, 0))
	cam(folder, "Cam11", L(0, 40, -8), L(0, 40, 0), "Face")
	cam(folder, "Cam12", L(-34, 24, -36), L(0, 22, 0))

	folder.Parent = root
end
