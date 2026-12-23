-- ModuleScript: ReplicatedStorage/Shared/LocalStage (client only)
-- A small 3D stage far away from the map, seen only by this player. Built on first use, kept in memory, one scene at a time.
--   local stage = LocalStage.open(color)   nil = already in use
--   stage.Floor (CFrame, feet height, looks at the camera side)   stage:spawn(fighterId, item?, cframe) -> Actor
--   stage:tint(color)   stage:close()
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Shared = script.Parent
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local Actor = require(Shared:WaitForChild("Combat"):WaitForChild("Actor"))

local V = Vector3.new
local RGB = Color3.fromRGB
local ORIGIN = CFrame.new(6000, 1500, 6000)

local LocalStage = {}
local set: any = nil
local open: any = nil

local Stage = {}
Stage.__index = Stage

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, o: any?): Part
	o = o or {}
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Material = o.Material or Enum.Material.SmoothPlastic
	if o.Shape then p.Shape = o.Shape end
	p.Transparency = o.Transparency or 0
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function build()
	local m = Instance.new("Folder")
	m.Name = "KFF_Stage"
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	local CYL, NEON = Enum.PartType.Cylinder, Enum.Material.Neon
	part(m, "Floor", V(2, 46, 46), ORIGIN * CFrame.new(0, -1, 0) * flat, RGB(38, 36, 58), { Shape = CYL, Material = Enum.Material.Slate })
	part(m, "Step", V(0.5, 20, 20), ORIGIN * CFrame.new(0, -0.22, 0) * flat, RGB(58, 54, 88), { Shape = CYL })
	local glow = {}
	glow[1] = part(m, "RingA", V(0.1, 21, 21), ORIGIN * CFrame.new(0, -0.1, 0) * flat, RGB(255, 255, 255), { Shape = CYL, Material = NEON })
	part(m, "RingB", V(0.14, 20.2, 20.2), ORIGIN * CFrame.new(0, -0.08, 0) * flat, RGB(44, 41, 68), { Shape = CYL })
	glow[2] = part(m, "Rim", V(0.3, 46.6, 46.6), ORIGIN * CFrame.new(0, -0.6, 0) * flat, RGB(255, 255, 255), { Shape = CYL, Material = NEON })
	-- dark wall around, so the scene has its own mood at any hour
	for i = 0, 19 do
		local a = i / 20 * math.pi * 2
		part(m, "Wall", V(22, 90, 1), ORIGIN * CFrame.Angles(0, a, 0) * CFrame.new(0, 20, -66), RGB(16, 14, 34):Lerp(RGB(34, 24, 66), i % 2 * 0.5))
	end
	part(m, "Top", V(1, 150, 150), ORIGIN * CFrame.new(0, 62, 0) * flat, RGB(10, 9, 24), { Shape = CYL })
	part(m, "Deep", V(1, 150, 150), ORIGIN * CFrame.new(0, -24, 0) * flat, RGB(12, 10, 28), { Shape = CYL })
	-- pillars with a light strip
	for i = 0, 5 do
		local cf = ORIGIN * CFrame.Angles(0, i / 6 * math.pi * 2 + math.pi / 6, 0) * CFrame.new(0, 7, -26)
		part(m, "Pillar", V(3, 18, 3), cf, RGB(52, 48, 80), { Material = Enum.Material.Slate })
		glow[#glow + 1] = part(m, "Strip", V(0.5, 15, 0.3), cf * CFrame.new(0, 0, 1.55), RGB(255, 255, 255), { Material = NEON })
	end
	local key = part(m, "Key", V(1, 1, 1), CFrame.lookAt((ORIGIN * CFrame.new(-10, 16, -18)).Position, ORIGIN.Position + V(0, 4, 0)), RGB(0, 0, 0), { Transparency = 1 })
	local k = Instance.new("SpotLight")
	k.Face, k.Angle, k.Range, k.Brightness, k.Color, k.Parent = Enum.NormalId.Front, 60, 60, 2.2, RGB(255, 244, 225), key
	local rim = part(m, "RimLight", V(1, 1, 1), CFrame.lookAt((ORIGIN * CFrame.new(9, 12, 16)).Position, ORIGIN.Position + V(0, 4, 0)), RGB(0, 0, 0), { Transparency = 1 })
	local r = Instance.new("SpotLight")
	r.Face, r.Angle, r.Range, r.Brightness, r.Parent = Enum.NormalId.Front, 70, 50, 3, rim
	return { folder = m, glow = glow, rim = r, key = k }
end

function LocalStage.open(color: Color3, light: number?) -- light = strength of the two spots (1 = normal)
	if open then return nil end
	set = set or build()
	set.key.Brightness = 2.2 * (light or 1)
	set.rim.Brightness = 3 * (light or 1)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KFF_StageCC"
	cc.Contrast, cc.Saturation = 0.08, 0.08
	cc.Parent = Lighting
	set.folder.Parent = workspace
	local stage = setmetatable({ Floor = ORIGIN, folder = set.folder, cc = cc, actors = {}, key = set.key }, Stage)
	open = stage
	stage:tint(color)
	return stage
end

function Stage:tint(color: Color3, dur: number?)
	for _, g in ipairs(set.glow) do
		if dur then TweenService:Create(g, TweenInfo.new(dur), { Color = color }):Play() else g.Color = color end
	end
	set.rim.Color = color
end

function Stage:spawn(fighterId: string, item: any?, cf: CFrame)
	item = item or {}
	local model = Builder.Build(fighterId, item.level or 1, cf, item.variant or "Normal", item.rank or "E", item.zk, item.weapon, nil, item.trait)
	if not model then return nil end
	CollectionService:RemoveTag(model, "KFF_Fighter")
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		elseif d:IsA("BillboardGui") then
			d:Destroy()
		end
	end
	model.Parent = self.folder
	local a = Actor.new(model, fighterId)
	if not a then
		model:Destroy()
		return nil
	end
	table.insert(self.actors, a)
	return a
end

function Stage:close()
	if open ~= self then return end
	open = nil
	for _, a in ipairs(self.actors) do a:destroy() end
	self.cc:Destroy()
	set.folder.Parent = nil
end

function LocalStage.isOpen(): boolean
	return open ~= nil
end

return LocalStage
