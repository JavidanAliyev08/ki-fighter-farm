-- LocalScript: StarterPlayerScripts/HouseDragon
-- "Lantern Wyrm": original dragon coiled behind the house of the plots in PLOTS (client only).
-- The old Studio-only snake (BaseThemes."Theme 8".House.SnakeMesh) is hidden on this client, never deleted.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx"))

local V, RGB = Vector3.new, Color3.fromRGB
local OFFSET = V(0, 0, 0) -- moves the whole dragon (Plot.Base space, house is at Z ~112)
local PLOTS = { Plot8 = true } -- where the old snake was; Plot1 has its own roof dragon, on Plot3 the body would cut the rock
local RANGE = 380 -- from the camera to the house
local STEPS = 5 -- body pieces between two path points

-- head -> tail, Plot.Base space
local PATH = {
	V(-6, 86, 118), V(-12, 85, 132), V(-27, 75, 143), V(-39, 56, 147), V(-30, 38, 149), V(-6, 31, 150),
	V(20, 38, 150), V(40, 53, 148), V(56, 50, 146), V(66, 33, 144), V(75, 19, 142), V(88, 17, 138),
}
local HIDE, BACK, BELLY = RGB(56, 66, 150), RGB(128, 88, 196), RGB(255, 172, 146)
local SAIL, HORN, GLOW = RGB(238, 104, 132), RGB(238, 232, 255), RGB(255, 214, 120)

local points = {}
for i = 1, #PATH - 1 do
	local a, b, c, d = PATH[math.max(1, i - 1)], PATH[i], PATH[i + 1], PATH[math.min(#PATH, i + 2)]
	for k = 0, STEPS - 1 do
		local t = k / STEPS
		table.insert(points, (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t ^ 2 + (b * 3 - a - c * 3 + d) * t ^ 3) / 2)
	end
end
table.insert(points, PATH[#PATH])
local N = #points

local function thick(i: number): number
	local s = (i - 1) / (N - 1)
	return if s < 0.2 then 8 + 15 * s else math.max(1.6, 11 * (1 - (s - 0.2) / 0.8) ^ 0.75)
end

local function build(base: CFrame, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "LanternWyrm"
	local parts, bones, offs = {}, {}, {}
	local function add(name: string, bone: number, size: Vector3, off: CFrame, color: Color3, shape: string?, glow: boolean?): BasePart
		local p = Instance.new(if shape == "Wedge" then "WedgePart" else "Part") :: BasePart
		p.Name, p.Size, p.Color = name, size, color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.CastShadow = name == "Body"
		p.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if shape == "Tube" then
			(p :: Part).Shape = Enum.PartType.Cylinder
		elseif shape == "Egg" then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		end
		p.Parent = model
		table.insert(parts, p)
		table.insert(bones, bone)
		table.insert(offs, off)
		return p
	end

	local side = CFrame.Angles(0, math.pi / 2, 0) -- cylinder axis X -> body axis Z
	for i = 1, N - 1 do
		local d, len = thick(i), (points[i + 1] - points[i]).Magnitude
		add("Body", i, V(len + d * 0.2, d, d), side, HIDE, "Tube")
		add("Joint", i, V(d, d, d), CFrame.new(0, 0, len / 2), HIDE, "Egg")
		add("Belly", i, V(d * 0.72, d * 0.5, len + 0.6), CFrame.new(0, -d * 0.32, 0), BELLY, "Egg")
		add("Saddle", i, V(d * 0.62, d * 0.4, len * 0.8), CFrame.new(0, d * 0.4, 0), BACK, "Egg")
		if i % 2 == 0 and i > 3 then -- low sail along the back
			add("Sail", i, V(0.5, d * 0.65, len * 1.5), CFrame.new(0, d * 0.75, 0), SAIL, "Wedge")
		end
		if i % 7 == 0 then -- lanterns hang under the body
			add("Cord", i, V(0.3, 4, 0.3), CFrame.new(0, -d * 0.5 - 2, 0), HORN)
			local l = add("Lantern", i, V(3.2, 4, 3.2), CFrame.new(0, -d * 0.5 - 5.5, 0), GLOW, "Egg", true)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = GLOW, 18, 0.8, false
			light.Parent = l
		end
	end
	for k = -2, 2 do -- fan tail
		add("TailFan", N - 1, V(0.5, 4, 12 - math.abs(k) * 2), CFrame.new(0, 0, 3) * CFrame.Angles(k * 0.42, math.pi, 0) * CFrame.new(0, 0, -6), if k % 2 == 0 then SAIL else BACK, "Wedge")
	end

	-- head (bone 0, -Z = nose): wide, flat, four eyes, one blade horn, side sails
	add("Skull", 0, V(16, 9, 17), CFrame.new(0, 0, -2), HIDE, "Egg")
	add("Snout", 0, V(12, 5.5, 14), CFrame.new(0, -0.6, -11), HIDE, "Egg")
	add("Bridge", 0, V(5, 3, 16), CFrame.new(0, 2.6, -8), BACK, "Egg")
	local jaw = #parts + 1
	add("Jaw", 0, V(10.5, 3.2, 15), CFrame.new(0, -3.8, -8), BELLY, "Egg")
	for _, s in ipairs({ -1, 1 }) do
		add("EyeBig", 0, V(2.6, 2.2, 3.4), CFrame.new(s * 6.4, 2.2, -7.5) * CFrame.Angles(0, s * -0.5, s * -0.3), GLOW, "Egg", true)
		add("EyeSmall", 0, V(1.5, 1.3, 2), CFrame.new(s * 7.4, 1.6, -3.6), GLOW, "Egg", true)
		add("Pupil", 0, V(0.7, 1.8, 1.2), CFrame.new(s * 7.2, 2.3, -8.6), RGB(30, 24, 60), "Egg")
		add("Nostril", 0, V(1.1, 0.8, 1.3), CFrame.new(s * 2.4, 1, -17), RGB(30, 24, 60), "Egg")
		for k = 0, 2 do
			add("CheekSail", 0, V(0.6, 5 - k, 13 - k * 2.5), CFrame.new(s * 7, 1.5 - k * 2.2, 3) * CFrame.Angles(0.25 - k * 0.3, math.pi - s * 0.7, 0) * CFrame.new(0, 0, -5), if k == 1 then BACK else SAIL, "Wedge")
		end
	end
	for k = 0, 3 do
		add("Horn", 0, V(1.6 - k * 0.3, 4.4 - k * 0.8, 5.5 - k), CFrame.new(0, 5 + k * 2.8, -3 + k * k * 0.7) * CFrame.Angles(-0.35 - k * 0.2, 0, 0), HORN, "Egg")
	end

	local cfs = table.create(#parts)
	local frames = {}
	local function update(t: number)
		local up = V(0, 1, 0)
		local pos = table.create(N)
		for i = 1, N do
			local grow = math.min(1, (i + 4) / 14)
			pos[i] = points[i] + OFFSET + V(math.sin(t * 0.7 - i * 0.16) * 1.4, math.sin(t * 1.1 - i * 0.24) * 2 * grow, 0)
		end
		for i = 1, N - 1 do
			local look = (pos[i] - pos[i + 1]).Unit -- -Z points at the head
			up = (up - look * up:Dot(look)).Unit -- carried along the body, never flips
			local right = look:Cross(up)
			frames[i] = CFrame.fromMatrix((pos[i] + pos[i + 1]) / 2, right, up)
		end
		-- the head looks down at the yard and sways slowly
		frames[0] = CFrame.new(pos[1] + V(0, 1, -3)) * CFrame.Angles(0, math.sin(t * 0.35) * 0.3, 0) * CFrame.Angles(-0.42 + math.sin(t * 0.8) * 0.05, 0, math.sin(t * 0.5) * 0.05)
		for i = 1, #parts do
			cfs[i] = base * frames[bones[i]] * offs[i]
		end
		local open = 0.12 + 0.08 * math.sin(t * 0.9)
		cfs[jaw] = base * frames[0] * CFrame.new(0, -2, 0) * CFrame.Angles(-open, 0, 0) * CFrame.new(0, -1.8, -8)
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	model.Parent = parent
	update(0)
	return { model = model, update = update }
end

-- old snake ------------------------------------------------------------------
local function hideSnake(d: Instance)
	if d:IsA("BasePart") and d.Name == "SnakeMesh" then
		d.LocalTransparencyModifier = 1
		d.CanCollide = false
		d.CastShadow = false
	end
end
local themes = workspace:WaitForChild("BaseThemes", 30)
if themes then
	themes.DescendantAdded:Connect(hideSnake)
	for _, d in ipairs(themes:GetDescendants()) do hideSnake(d) end
end

-- build near the camera, move only the nearest one ----------------------------
local plots = workspace:WaitForChild("Plots")
local folder = Instance.new("Folder")
folder.Name = "KFF_HouseDragons"
folder.Parent = workspace
local built: { [Instance]: any } = {}
local nearest: any = nil

task.spawn(function()
	while true do
		local eye = workspace.CurrentCamera.CFrame.Position
		local near = {}
		for _, plot in ipairs(plots:GetChildren()) do
			local base = plot:FindFirstChild("Base")
			if PLOTS[plot.Name] and base and base:IsA("BasePart") then
				local house = (base.CFrame * CFrame.new(0, 40, 130)).Position
				local dist = (house - eye).Magnitude
				if dist < RANGE then table.insert(near, { plot = plot, cf = base.CFrame, house = house, dist = dist }) end
			end
		end
		table.sort(near, function(a, b) return a.dist < b.dist end)
		local keep = {}
		for i = 1, math.min(#near, if Vfx.low() then 1 else 2) do keep[near[i].plot] = near[i] end
		for plot, d in pairs(built) do
			if not keep[plot] then
				d.model:Destroy()
				built[plot] = nil
			end
		end
		for plot, e in pairs(keep) do
			if not built[plot] then
				built[plot] = build(e.cf, folder)
				break -- one per check, no frame spike
			end
		end
		local first = near[1]
		nearest = first and built[first.plot] and { dragon = built[first.plot], pos = first.house } or nil
		task.wait(0.5)
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then return end
	acc = 0
	if not nearest or not nearest.dragon.model.Parent or not VisualSettings.Get("WorldFX") then return end
	local cam = workspace.CurrentCamera.CFrame
	local to = nearest.pos - cam.Position
	if to.Magnitude > 90 and to:Dot(cam.LookVector) < 0 then return end
	nearest.dragon.update(os.clock())
end)
