-- LocalScript: StarterPlayer/StarterPlayerScripts/LegendaryChests
-- Broly mükafat sandıqlarının client görüntüsü: başqasının sandığında "Open" düyməsi gizlənir,
-- aura dairəsi və işıq nəbz kimi döyünür, Secret sandıqlar göy qurşağı rəngində axır.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("_LegendaryChests", math.huge)

local tracked = {} -- [Model] = { ring, light, base ring size, neon parts, beam, sparks, mist, rainbow }

local function track(m: Instance)
	if not m:IsA("Model") or tracked[m] then return end
	task.defer(function()
		local body = m:WaitForChild("Body", 5)
		if not body then return end
		local prompt = body:FindFirstChildOfClass("ProximityPrompt")
		if prompt and m:GetAttribute("Owner") ~= player.UserId then
			prompt.Enabled = false
		end
		local ring = m:FindFirstChild("AuraRing")
		local neon = {}
		for _, p in ipairs(m:GetChildren()) do
			if p:IsA("BasePart") and p.Material == Enum.Material.Neon and p.Name ~= "Lock" and p.Name ~= "Hinge" then
				table.insert(neon, p)
			end
		end
		tracked[m] = {
			ring = ring, ringSize = ring and ring.Size, light = body:FindFirstChildOfClass("PointLight"),
			neon = neon, beam = body:FindFirstChild("Pillar"), sparks = body:FindFirstChild("Sparks"),
			mist = ring and ring:FindFirstChild("Mist"), rainbow = m:GetAttribute("Rarity") == "Secret",
			label = body:FindFirstChild("Label"), ph = math.random() * 10,
		}
	end)
end

for _, m in ipairs(folder:GetChildren()) do track(m) end
folder.ChildAdded:Connect(track)
folder.ChildRemoved:Connect(function(m) tracked[m] = nil end)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for m, d in pairs(tracked) do
		if not m.Parent then
			tracked[m] = nil
		else
			local pulse = 0.5 + 0.5 * math.sin(t * 3 + d.ph)
			if d.ring and d.ringSize and d.ring.Parent then
				local s = 1 + pulse * 0.12
				d.ring.Size = Vector3.new(d.ringSize.X, d.ringSize.Y * s, d.ringSize.Z * s)
				d.ring.Transparency = 0.45 + 0.3 * (1 - pulse)
			end
			d.baseB = d.baseB or (d.light and d.light.Brightness)
			if d.light and d.baseB then d.light.Brightness = d.baseB * (0.7 + 0.6 * pulse) end
			if d.rainbow then
				local c = Color3.fromHSV((t * 0.35 + d.ph) % 1, 0.75, 1)
				for _, p in ipairs(d.neon) do p.Color = c end
				local cs = ColorSequence.new(c)
				if d.beam then d.beam.Color = cs end
				if d.sparks then d.sparks.Color = cs end
				if d.mist then d.mist.Color = cs end
				if d.light then d.light.Color = c end
				local r = d.label and d.label:FindFirstChild("Rarity")
				if r then r.TextColor3 = c end
			end
			if m:GetAttribute("Opened") and d.sparks then d.sparks.Enabled = false end
		end
	end
end)
