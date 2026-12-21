-- LocalScript: StarterPlayer/StarterPlayerScripts/CapsuleLife
-- Capsules that wait on the pads are alive: they breathe and hop, wobble in the last 10 s, crack in the last 3 s, pull in
-- energy in the last 1.5 s and burst when the server opens them. Works on every plot; the server only sets the attributes
-- Cap and ReadyAt on the Egg folder. Colours come from the capsule, never from the fighter inside.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx")) :: any

local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local RANGE = 130
local WOBBLE, CRACK, PULL = 10, 3, 1.5

local eggs = {} -- [Egg folder] = state

local function deco(st, name: string, size: Vector3, rel: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, color, mat
	if shape then p.Shape = shape end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = st.base * rel
	p.Parent = st.egg
	table.insert(st.parts, p)
	table.insert(st.rels, rel)
	return p
end

local function dress(st)
	local cap = Config.CapsuleById[st.egg:GetAttribute("Cap")]
	st.color = cap and cap.color or st.shell.Color
	st.accent = cap and cap.accent or WHITE
	local r = st.shell.Size.X / 2
	st.r = r
	st.parts, st.rels = { st.shell }, { CFrame.identity }
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	deco(st, "Band", V(0.34, r * 2.06, r * 2.06), flat, st.color:Lerp(Color3.new(0, 0, 0), 0.55), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	deco(st, "Button", V(0.2, 0.8, 0.8), CFrame.new(0, 0, -r) * CFrame.Angles(0, math.pi / 2, 0), WHITE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	st.lamp = deco(st, "Lamp", V(0.26, 0.45, 0.45), CFrame.new(0, 0, -r) * CFrame.Angles(0, math.pi / 2, 0), st.accent, Enum.Material.Neon, Enum.PartType.Cylinder)
	deco(st, "Shine", V(0.5, 0.3, 0.12), CFrame.Angles(0.75, 0.5, 0) * CFrame.new(0, 0, -r + 0.02), WHITE, Enum.Material.Neon).Transparency = 0.35
	st.light = st.shell:FindFirstChildOfClass("PointLight")
end

-- glowing cracks, one more every half second
local function crack(st)
	st.cracks = (st.cracks or 0) + 1
	local i = st.cracks
	for j = 0, 1 do
		local a = i * 2.4 + j * 0.5
		local rel = CFrame.Angles(0, a, 0) * CFrame.Angles(0.5 - (i % 3) * 0.45 + j * 0.28, 0, 0) * CFrame.new(0, 0, -st.r + 0.01) * CFrame.Angles(0, 0, a + j * 1.1)
		deco(st, "Crack", V(0.1, 0.95 - j * 0.3, 0.08), rel, WHITE:Lerp(st.accent, 0.3), Enum.Material.Neon)
	end
	Vfx.burst("spark", st.base.Position, st.accent, 5, 0.8)
end

local function burst(st)
	if (workspace.CurrentCamera.CFrame.Position - st.base.Position).Magnitude > RANGE or not VisualSettings.FxAllowed(st.pad) then return end
	local at = st.base.Position
	-- two halves fly apart, small shards around them
	for i = 1, 8 do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color = Enum.Material.SmoothPlastic, i % 2 == 0 and st.color or st.accent
		local s = i <= 2 and 1.3 or 0.55
		p.Size = V(s, s * 0.5, s)
		local a = i / 8 * math.pi * 2
		local dir = i <= 2 and V(0, i == 1 and 1.4 or 0.4, 0) + V(math.cos(a), 0, math.sin(a)) * 0.4 or V(math.cos(a), 0.6, math.sin(a))
		p.CFrame = CFrame.new(at)
		p.Parent = workspace
		TweenService:Create(p, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(at + dir * 5) * CFrame.Angles(a * 3, a * 5, 0), Transparency = 1 }):Play()
		Debris:AddItem(p, 0.6)
	end
	Vfx.impact(at, st.accent, 1)
	Vfx.groundRing(at - V(0, 1.3, 0), st.accent, 7, 0.45)
	Vfx.burst("smoke", at, WHITE, 7, 1.1)
end

local function step()
	local now = workspace:GetServerTimeNow()
	local t = os.clock()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	for egg, st in pairs(eggs) do
		if egg.Parent and st.ready and (eye - st.base.Position).Magnitude < RANGE then
			local left = st.ready - now
			local w = math.clamp(1 - left / WOBBLE, 0, 1) -- 0 far from hatching .. 1 at hatching
			local ph = st.ph
			-- calm: slow breath, a hop every few seconds; close to hatching: faster and wider rocking with short pauses
			local hop = math.max(0, math.sin(t * 1.4 + ph) - 0.86) * 5 * (1 - w)
			local speed = 5 + 16 * w * w
			st.phase = (st.phase or 0) + speed * st.dt
			local gate = w < 0.7 and math.clamp(math.sin(t * 2.1 + ph) * 3, 0, 1) or 1
			local rock = math.sin(st.phase) * (0.05 + 0.34 * w * w) * (w > 0 and gate or 0.4)
			local jolt = left < CRACK and math.sin(t * 60) * 0.05 * (1 - math.max(left, 0) / CRACK) or 0
			local cf = st.base * CFrame.new(jolt, hop + math.abs(math.sin(st.phase)) * 0.22 * w, 0) * CFrame.new(0, -st.r, 0)
				* CFrame.Angles(rock * 0.5, 0, rock) * CFrame.new(0, st.r, 0)
			for i, rel in ipairs(st.rels) do st.cfs[i] = cf * rel end
			workspace:BulkMoveTo(st.parts, st.cfs, Enum.BulkMoveMode.FireCFrameChanged)
			-- lamp blinks faster and faster
			local blink = 0.5 + 0.5 * math.sin(t * (2 + 18 * w))
			st.lamp.Color = st.accent:Lerp(WHITE, blink * (0.4 + 0.6 * w))
			if st.light then
				st.light.Range = 6 + 8 * w
				st.light.Brightness = 0.4 + 2.6 * w * (0.6 + 0.4 * blink)
			end
			if left < CRACK and VisualSettings.FxAllowed(st.pad) then
				if (st.cracks or 0) < math.clamp(math.floor((CRACK - left) * 2) + 1, 0, 6) then crack(st) end
				if left < PULL and t - (st.pulled or 0) > 0.26 then
					st.pulled = t
					Vfx.ring(CFrame.new(st.base.Position) * CFrame.Angles(math.sin(t) * 0.6, 0, math.cos(t) * 0.6), st.accent, 0.8, 0.3, 0.35, 5.5)
					Vfx.burst("core", st.base.Position, st.accent, 1, 5)
				end
			end
		end
	end
end
local last = os.clock()
RunService.PreRender:Connect(function()
	local t = os.clock()
	local dt = math.min(t - last, 0.1)
	last = t
	for _, st in pairs(eggs) do st.dt = dt end
	if next(eggs) then step() end
end)

local function add(pad: BasePart, egg: Instance)
	local shell = egg:WaitForChild("Shell", 5) :: BasePart?
	if not shell or eggs[egg] then return end
	local st = { egg = egg, pad = pad, shell = shell, base = shell.CFrame, ph = math.random() * 6, cfs = {}, dt = 0, ready = egg:GetAttribute("ReadyAt") }
	dress(st)
	eggs[egg] = st
	egg:GetAttributeChangedSignal("ReadyAt"):Connect(function() st.ready = egg:GetAttribute("ReadyAt") end)
end

local function addPad(pad: Instance)
	if not pad:IsA("BasePart") or not string.match(pad.Name, "^Pad%d+$") then return end
	local egg = pad:FindFirstChild("Egg")
	if egg then task.spawn(add, pad, egg) end
	pad.ChildAdded:Connect(function(c)
		if c.Name == "Egg" then add(pad, c) end
	end)
	pad.ChildRemoved:Connect(function(c)
		local st = eggs[c]
		if not st then return end
		eggs[c] = nil
		-- opened (a fighter follows) and not just cleared when a player leaves
		task.defer(function()
			if pad:FindFirstChild("Fighter") then burst(st) end
		end)
	end)
end

local function addPlot(plot: Instance)
	local pads = plot:WaitForChild("Pads", 30)
	if not pads then return end
	for _, p in ipairs(pads:GetChildren()) do addPad(p) end
	pads.ChildAdded:Connect(addPad)
end
local plots = workspace:WaitForChild("Plots")
for _, p in ipairs(plots:GetChildren()) do task.spawn(addPlot, p) end
plots.ChildAdded:Connect(addPlot)
