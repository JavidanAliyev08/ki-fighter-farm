-- Script: ServerScriptService/KamiLookout
-- Kami's Lookout (_build/KamiLookout.build.lua): Celestial Isle-dakı LookoutPad -> Arrival, ReturnPad -> Celestial Isle.
-- NPC-lər (görünüş: Shared/LookoutNpcs): Piccolo = fusion ustası (PiccoloSpot, prompt "PiccoloFusion" -> FusionUI.client.lua),
-- Gohan = bulud gözətçisi (DendeSpot, qısa söhbət). Fusion öyrənmək / etmək GameServer Actions FusionLearn / FusionDance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LookoutNpcs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LookoutNpcs"))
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

-- NPC lövbəri: görünməz kök + ad. Bədəni client qurur (LookoutNpcs.client.lua)
local function npc(id: string, spot: BasePart, L: Instance): BasePart
	local info = LookoutNpcs.List[id]
	local m = Instance.new("Model")
	m.Name = id
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 2)
	root.CFrame = spot.CFrame
	root.Transparency = 1
	root.Anchored, root.CanCollide, root.CanTouch, root.CanQuery = true, false, false, false
	root.Parent = m
	m.PrimaryPart = root
	local bb = Instance.new("BillboardGui")
	bb.Name = "NameTag"
	bb.Size = UDim2.fromScale(7, 1.5)
	bb.StudsOffsetWorldSpace = Vector3.new(0, (info.float or 0) + 7.6 * info.scale - 1.4, 0)
	bb.MaxDistance = 70
	bb.Parent = root
	for i, text in ipairs({ info.name, info.title }) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, i == 1 and 0.6 or 0.4)
		t.Position = UDim2.fromScale(0, i == 1 and 0 or 0.6)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.Text = text
		t.TextColor3 = i == 1 and Color3.new(1, 1, 1) or info.color
		t.TextStrokeTransparency = 0.3
		t.Parent = bb
	end
	m.Parent = L
	return root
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
	for _, n in ipairs({ "Piccolo", "Dende", "Gohan" }) do
		local old = L:FindFirstChild(n)
		if old then old:Destroy() end
	end
	local ps = L:FindFirstChild("PiccoloSpot") :: BasePart?
	if ps then
		prompt(npc("Piccolo", ps, L), "PiccoloFusion", "Fusion Dance", "Piccolo", 16).KeyboardKeyCode = Enum.KeyCode.E
	end
	local ds = L:FindFirstChild("DendeSpot") :: BasePart?
	if ds then
		prompt(npc("Gohan", ds, L), "TalkGohan", "Talk", "Gohan (Lookout Guide)", 14).Triggered:Connect(function(p)
			story:FireClient(p, "Gohan", {
				"Welcome to the Lookout! The Time Chamber is where my father and I trained.",
				"Piccolo can teach you the Fusion Dance. Look for him at the edge of the platform.",
				"Bring him two fighters that belong together and he'll make them one!",
			})
		end)
	end
end

task.spawn(setup)
