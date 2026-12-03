-- Script: ServerScriptService/KamiLookout
-- Kami's Lookout (_build/KamiLookout.build.lua): Celestial Isle-dakı LookoutPad -> Arrival, ReturnPad -> Celestial Isle.
-- NPC-lər: Piccolo (PiccoloSpot-da havada meditasiya edir, prompt "PiccoloFusion" -> FusionUI.client.lua pəncərəni açır),
-- Dende (Yer kürəsinin qoruyucusu, qısa söhbət). Fusion öyrənmək / etmək GameServer Actions FusionLearn / FusionDance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notify = require(script.Parent:WaitForChild("Modules"):WaitForChild("Notify"))

local function storyRemote(): RemoteEvent
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local r = remotes:FindFirstChild("StoryDialog") :: RemoteEvent?
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = "StoryDialog"
		r.Parent = remotes
	end
	return r :: RemoteEvent
end

local function lookout(): Model?
	for _ = 1, 60 do
		local m = workspace:FindFirstChild("KamiLookout")
		if m then return m :: Model end
		task.wait(2)
	end
	return nil
end

local function sendTo(p: Player, cf: CFrame)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	pcall(function() p:RequestStreamAroundAsync(cf.Position, 5) end)
	root.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(cf)
end

local function prompt(parent: Instance, name: string, action: string, object: string, dist: number): ProximityPrompt
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = 0.3
	pp.MaxActivationDistance = dist
	pp.RequiresLineOfSight = false
	pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	pp.Parent = parent
	return pp
end

-- sadə Namekian NPC (R15), bütün hissələr anchored
local function namekian(name: string, gi: Color3, pants: Color3, cf: CFrame, opts: { cape: boolean?, scale: number?, float: number? }): Model?
	local ok, m = pcall(function()
		local d = Instance.new("HumanoidDescription")
		local skin = Color3.fromRGB(110, 190, 90)
		d.HeadColor = skin
		d.LeftArmColor = skin
		d.RightArmColor = skin
		d.TorsoColor = gi
		d.LeftLegColor = pants
		d.RightLegColor = pants
		return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	end)
	if not ok or not m then return nil end
	m.Name = name
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = name
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		hum.MaxHealth = 1e9
		hum.Health = 1e9
	end
	pcall(function() m:ScaleTo(opts.scale or 1) end)
	m:PivotTo(cf * CFrame.new(0, opts.float or 0, 0))
	local head = m:FindFirstChild("Head") :: BasePart?
	local torso = m:FindFirstChild("UpperTorso") :: BasePart?
	local function add(size: Vector3, rel: CFrame, color: Color3, to: BasePart, mat: Enum.Material?)
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = to.CFrame * rel
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.Anchored = true
		p.Parent = m
		return p
	end
	local s = opts.scale or 1
	if head then
		-- antenalar
		add(Vector3.new(0.18, 0.9, 0.18) * s, CFrame.new(-0.35 * s, 0.9 * s, -0.25 * s) * CFrame.Angles(math.rad(-25), 0, math.rad(15)), Color3.fromRGB(110, 190, 90), head)
		add(Vector3.new(0.18, 0.9, 0.18) * s, CFrame.new(0.35 * s, 0.9 * s, -0.25 * s) * CFrame.Angles(math.rad(-25), 0, math.rad(-15)), Color3.fromRGB(110, 190, 90), head)
		if opts.cape then
			-- ağ çalma
			add(Vector3.new(1.5, 1.0, 1.5) * s, CFrame.new(0, 0.55 * s, 0), Color3.fromRGB(245, 245, 245), head, Enum.Material.Fabric)
		end
	end
	if torso and opts.cape then
		-- ağ plaş + çiyinliklər
		add(Vector3.new(2.6, 5.2, 0.25) * s, CFrame.new(0, -1.6 * s, 0.75 * s) * CFrame.Angles(math.rad(8), 0, 0), Color3.fromRGB(240, 240, 240), torso, Enum.Material.Fabric)
		add(Vector3.new(3.2, 0.6, 1.6) * s, CFrame.new(0, 0.85 * s, 0), Color3.fromRGB(240, 240, 240), torso, Enum.Material.Fabric)
		add(Vector3.new(2.1, 0.35, 1.15) * s, CFrame.new(0, -0.55 * s, 0), Color3.fromRGB(80, 140, 220), torso, Enum.Material.Fabric) -- kəmər
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false end
	end
	return m
end

local function setup()
	local L = lookout()
	if not L then
		warn("[KamiLookout] workspace.KamiLookout not found")
		return
	end
	local arrival = L:FindFirstChild("Arrival") :: BasePart?
	local isleArrival = L:FindFirstChild("IsleArrival") :: BasePart?
	local pad = L:FindFirstChild("LookoutPad") :: BasePart?
	local ret = L:FindFirstChild("ReturnPad") :: BasePart?
	local story = storyRemote()

	if pad and arrival then
		prompt(pad, "ToLookout", "Climb up", "Kami's Lookout", 14).Triggered:Connect(function(p)
			sendTo(p, arrival.CFrame)
			Notify.Send(p, "☁ Welcome to Kami's Lookout - the guardian's palace above the world.", "success")
		end)
	end
	if ret and isleArrival then
		prompt(ret, "FromLookout", "Go down", "Celestial Isle", 14).Triggered:Connect(function(p)
			sendTo(p, isleArrival.CFrame)
		end)
	end

	-- köhnə NPC-ləri sil
	for _, n in ipairs({ "Piccolo", "Dende" }) do
		local old = L:FindFirstChild(n)
		if old then old:Destroy() end
	end
	local ps = L:FindFirstChild("PiccoloSpot") :: BasePart?
	if ps then
		local pic = namekian("Piccolo", Color3.fromRGB(90, 50, 140), Color3.fromRGB(90, 50, 140), ps.CFrame, { cape = true, scale = 1.25, float = 2.2 })
		if pic then
			pic.Parent = L
			local root = pic:FindFirstChild("HumanoidRootPart")
			if root then
				local pp = prompt(root, "PiccoloFusion", "Fusion Dance", "Piccolo", 16)
				pp.KeyboardKeyCode = Enum.KeyCode.E
			end
			-- meditasiya: yavaşca yuxarı-aşağı süzülür
			task.spawn(function()
				local base = pic:GetPivot()
				local t0 = os.clock()
				while pic.Parent do
					pic:PivotTo(base * CFrame.new(0, math.sin((os.clock() - t0) * 1.2) * 0.6, 0))
					task.wait(0.1)
				end
			end)
		end
	end
	local ds = L:FindFirstChild("DendeSpot") :: BasePart?
	if ds then
		local den = namekian("Dende", Color3.fromRGB(230, 230, 240), Color3.fromRGB(230, 230, 240), ds.CFrame, { scale = 0.9 })
		if den then
			den.Parent = L
			local root = den:FindFirstChild("HumanoidRootPart")
			if root then
				prompt(root, "TalkDende", "Talk", "Dende (Guardian of Earth)", 14).Triggered:Connect(function(p)
					story:FireClient(p, "Dende", {
						"Welcome to the Lookout! I watch over the whole planet from up here.",
						"Mr. Piccolo is meditating at the edge. He knows the Metamoran Fusion Dance...",
						"Bring him two fighters of equal power and he'll teach you how to fuse them!",
					})
				end)
			end
		end
	end
end

task.spawn(setup)
