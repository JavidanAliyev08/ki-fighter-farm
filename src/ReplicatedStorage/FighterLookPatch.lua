-- Fighter look upgrade (all fighters, generic - nothing character-specific).
-- FighterBuilder.lua is synced from Minelord_777's files, so it is not edited: this wraps FighterBuilder.Build and
-- improves each model right after it is built:
--   eyes  : rounded whites, iris tinted with the fighter's ki colour, black pupil, catchlight, upper lash line
--   brows : bolder
--   hair  : alternating light/dark spikes + darker root for depth
--   outfit: light shading (darker abdomen/waist, lighter shoulders)
-- New parts carry the same "Bone" attribute as their neighbours, so the idle animation (FighterRig) keeps working.
-- Loaded by ServerScriptService.FighterLookPatchServer (pads) and StarterPlayerScripts.FighterLookPatchClient (Tower,
-- squads, Index, previews). To undo: delete those scripts and this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RGB = Color3.fromRGB
local BLACK = RGB(14, 12, 16)
local WHITE = RGB(255, 255, 255)

local Patch = {}

-- Blender meshes (uploaded as ReplicatedStorage.VerdantBossMeshes): curved hair spike, brows, fists.
-- The importer mirrored them, so left/right meshes are used on the opposite side.
local function meshTemplate(name: string): MeshPart?
	for _, rootName in ipairs({ "VerdantBossMeshes", "FighterMeshes" }) do
		local root = ReplicatedStorage:FindFirstChild(rootName)
		local t = root and root:FindFirstChild(name, true)
		if t and t:IsA("MeshPart") then return t end
	end
	return nil
end

local function meshFrom(model: Model, tplName: string, like: BasePart, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?)
	local t = meshTemplate(tplName)
	if not t then return nil end
	local p = t:Clone()
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = true, false, false, false, true
	p:SetAttribute("Bone", like:GetAttribute("Bone"))
	p.Parent = model
	return p
end

-- Swap an old part for its mesh: what hung on it (sparkles, trait/aura attachments, lights) and the labels that
-- point at it move to the new part first, otherwise they die with the old one.
local function swap(m: Model, old: BasePart, new: BasePart)
	for _, c in ipairs(old:GetChildren()) do
		if not c:IsA("DataModelMesh") then c.Parent = new end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BillboardGui") and d.Adornee == old then d.Adornee = new end
	end
	if m.PrimaryPart == old then m.PrimaryPart = new end
	old:Destroy()
end

-- Blender body meshes (ReplicatedStorage.FighterMeshes): anime head (skull tapering to jaw/chin), gi chest, boot.
-- Sized to the parts they replace, so eyes, lapels, belts and the animation bones line up.
local function bodyMeshes(m: Model)
	local head = m:FindFirstChild("Head")
	if head and head:IsA("Part") and head.Shape == Enum.PartType.Ball and meshTemplate("FHead") then
		local h = meshFrom(m, "FHead", head, "Head", Vector3.new(1.36, 1.45, 1.36), head.CFrame * CFrame.new(0, -0.045, 0), head.Color, head.Material)
		if h then
			swap(m, head, h)
			for _, n in ipairs({ "Jaw", "Chin" }) do
				local p = m:FindFirstChild(n)
				if p then p:Destroy() end
			end
		end
	end
	local torso = m:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") and meshTemplate("FChest") then
		local c = meshFrom(m, "FChest", torso, "Torso", torso.Size, torso.CFrame, torso.Color, torso.Material)
		if c then swap(m, torso, c) end
	end
	if meshTemplate("FBoot") then
		for _, b in ipairs(m:GetChildren()) do
			if b.Name == "Boot" and b:IsA("Part") then
				-- one boot mesh covers the old Boot + BootToe pair on the same foot
				local toe
				for _, t in ipairs(m:GetChildren()) do
					if t.Name == "BootToe" and t:IsA("BasePart") and (t.Position - b.Position).Magnitude < 1.2 then toe = t break end
				end
				local s = b.Size.X / 0.86 -- builder scale
				local nb = meshFrom(m, "FBoot", b, "Boot", Vector3.new(0.86, 0.78, 1.375) * s, b.CFrame * CFrame.new(0, 0, -0.163 * s), b.Color, b.Material)
				if nb then
					swap(m, b, nb)
					if toe then toe:Destroy() end
				end
			end
		end
	end
end
-- Hair spikes are built from WedgePart pairs ("<name><i>a" / "<name><i>b", one pair per view angle). Each spike
-- becomes one curved spike mesh at the same place and size.
-- hair volume (fighters' spiky hair): main spike length, filler spike length, filler offsets around the head
local HAIR_VOLUME = { length = 1.2, fill = 0.8, fillAngles = { -16, 16 } }
local function meshHair(m: Model, head: BasePart?)
	if not meshTemplate("HairSpike") then return end
	local groups = {}
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("WedgePart") then
			local base, idx, ab = string.match(p.Name, "^(.-)(%d+)([ab])$")
			if base and (string.find(base, "Spike") or string.find(base, "Hair") or string.find(base, "Mohawk") or string.find(base, "Crest")) then
				local g = groups[base] or {}
				groups[base] = g
				table.insert(g, p)
				if ab == "a" and (not g.a or tonumber(idx) < g.idx) then g.a, g.idx = p, tonumber(idx) end
			end
		end
	end
	for name, g in pairs(groups) do
		local a = g.a
		if a then
			local w, h = a.Size.Z * 2, a.Size.Y
			local cc = a.CFrame * CFrame.new(0, 0, w / 4) -- centre of the pair, +Y along the spike
			if head and head.CFrame:PointToObjectSpace(cc.Position).X > 0.05 then cc *= CFrame.Angles(0, math.pi, 0) end
			-- fuller hair: main spikes (not bangs / long-hair tips) are longer and get a filler spike on each side
			local main = (string.find(name, "Spike") or string.find(name, "Mane") or string.find(name, "Mohawk") or string.find(name, "Crest")) and true or false
			local k = main and HAIR_VOLUME.length or 1.05
			-- grow from the root: shift the centre up along the spike by the extra length
			local grown = cc * CFrame.new(0, h * (k - 1) / 2, 0)
			local mp = meshFrom(m, "HairSpike", a, name, Vector3.new(w * 1.05, h * k, w * 0.6), grown, a.Color, a.Material)
			if mp then
				for _, p in ipairs(g) do p:Destroy() end
				if main and head then
					local hc = head.Position
					for i, ang in ipairs(HAIR_VOLUME.fillAngles) do
						local rootPos = (cc * CFrame.new(0, -h / 2, 0)).Position
						local turn = CFrame.new(hc) * CFrame.fromAxisAngle(head.CFrame.UpVector, math.rad(ang)) * CFrame.new(-hc)
						local fcf = turn * (cc * CFrame.new(0, -h / 2, 0)) * CFrame.Angles(math.rad(-6), 0, 0) * CFrame.new(0, h * HAIR_VOLUME.fill / 2, 0)
						local fp = meshFrom(m, "HairSpike", a, name .. "Fill" .. i, Vector3.new(w * 0.9, h * HAIR_VOLUME.fill, w * 0.55), fcf, a.Color, a.Material)
						if fp and rootPos then fp.CFrame = fcf end
					end
				end
			end
		end
	end
end

local function addPart(model: Model, like: BasePart, name: string, size: Vector3, cf: CFrame, color: Color3, mesh: boolean?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = true, false, false, false, true
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p:SetAttribute("Bone", like:GetAttribute("Bone"))
	if mesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = model
	return p
end

local function sphere(p: BasePart)
	if not p:FindFirstChildOfClass("SpecialMesh") then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
end

local HAIR_PREFIX = { "Spike", "HairBang", "HairMane", "HairTip", "HairPeak", "Mohawk", "Crest" }
local function hairGroup(name: string): string?
	for _, pre in ipairs(HAIR_PREFIX) do
		if string.sub(name, 1, #pre) == pre then
			-- "Spike2R1a" -> "Spike2R": one group per spike (all its wedges share a shade)
			return (string.gsub(name, "%d*[ab]$", ""))
		end
	end
	return nil
end

function Patch.Enhance(m: Model)
	if m:GetAttribute("LookV") then return end
	m:SetAttribute("LookV", 1)
	local head = m:FindFirstChild("Head") :: BasePart?
	local ki = m:GetAttribute("KiColor")
	local irisColor = typeof(ki) == "Color3" and ki:Lerp(BLACK, 0.25) or RGB(60, 90, 160)
	pcall(bodyMeshes, m)
	head = m:FindFirstChild("Head") :: BasePart?
	pcall(meshHair, m, head)
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and head then
			local right = head.CFrame:PointToObjectSpace(p.Position).X > 0
			if p.Name == "Hand" and meshTemplate("FistL") then
				local f = meshFrom(m, right and "FistL" or "FistR", p, "Hand", Vector3.new(0.82, 0.8, 0.72), p.CFrame, p.Color, p.Material)
				if f then swap(m, p, f) end
			elseif (p.Name == "Thumb" or p.Name == "Knuckles") and meshTemplate("FistL") then
				p:Destroy()
			elseif p.Name == "Brow" and meshTemplate("BrowL") then
				local b = meshFrom(m, right and "BrowL" or "BrowR", p, "Brow", Vector3.new(0.42, 0.13, 0.1), p.CFrame, p.Color, p.Material)
				if b then swap(m, p, b) end
			end
		end
	end
	local shadeToggle = {}
	local n = 0
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			local name = p.Name
			local sx = 1
			if head then
				sx = head.CFrame:PointToObjectSpace(p.Position).X >= 0 and 1 or -1
			end
			if name == "EyeWhite" then
				p.Size = Vector3.new(0.34, 0.25, 0.06)
				sphere(p)
				-- upper lash line, outer end lifted
				addPart(m, p, "Lash", Vector3.new(0.38, 0.055, 0.05), p.CFrame * CFrame.new(0, 0.11, -0.012) * CFrame.Angles(0, 0, 0.18 * sx), BLACK)
			elseif name == "Iris" then
				p.Size = Vector3.new(0.16, 0.21, 0.05)
				p.Color = irisColor
				sphere(p)
				addPart(m, p, "Pupil", Vector3.new(0.08, 0.11, 0.03), p.CFrame * CFrame.new(0, -0.005, -0.016), BLACK, true)
			elseif name == "EyeShine" then
				p.Size = Vector3.new(0.06, 0.06, 0.02)
				p.Color = WHITE
				p.Material = Enum.Material.Neon
				sphere(p)
				p.CFrame *= CFrame.new(0, 0, -0.022)
			elseif name == "Brow" and not p:IsA("MeshPart") then
				p.Size = Vector3.new(p.Size.X * 1.1, p.Size.Y * 1.4, p.Size.Z)
			elseif name == "Abdomen" or name == "LowerTorso" then
				p.Color = p.Color:Lerp(BLACK, 0.08)
			elseif name == "Shoulder" then
				p.Color = p.Color:Lerp(WHITE, 0.06)
			elseif name == "HairCap" then
				p.Color = p.Color:Lerp(BLACK, 0.12)
				p.Size *= 1.06
			elseif p:IsA("WedgePart") or (p:IsA("MeshPart") and hairGroup(name)) then
				local g = hairGroup(name)
				if g then
					if shadeToggle[g] == nil then
						n += 1
						shadeToggle[g] = (n % 2 == 0)
					end
					-- light spikes pick up a sheen of the fighter's ki colour (anime-style highlights)
					local sheen = typeof(ki) == "Color3" and ki or WHITE
					if shadeToggle[g] then p.Color = p.Color:Lerp(sheen, 0.24) else p.Color = p.Color:Lerp(BLACK, 0.08) end
				end
			end
		end
	end
end

function Patch.Apply()
	local Builder = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FighterBuilder"))
	if Builder._lookPatched then return Builder end
	if type(Builder.Build) ~= "function" then
		warn("[FighterLookPatch] FighterBuilder changed shape, patch skipped")
		return Builder
	end
	Builder._lookPatched = true
	local build = Builder.Build
	Builder.Build = function(...)
		local model = build(...)
		if model then
			-- mesh sizes are written for scale 1: enhance there, then bring the level/Zenkai/variant scale back
			local scale = model:GetScale()
			if scale ~= 1 then model:ScaleTo(1) end
			local ok, err = pcall(Patch.Enhance, model)
			if scale ~= 1 then model:ScaleTo(scale) end
			if not ok then warn("[FighterLookPatch]", err) end
		end
		return model
	end
	return Builder
end

return Patch
