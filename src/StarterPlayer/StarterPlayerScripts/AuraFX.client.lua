-- src-managed: Rank auralarının client tərəfi (yalnız görüntü).
--  * B rankındakı ildırımlar (AuraBolts) hər an təsadüfi yerdə çaxır.
--  * Uzaqdakı fighterlərin aura hissəcikləri sönür (performans), yaxınlaşanda yanır.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local VisualSettings = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("VisualSettings"))

local LOD_RANGE = 160 -- bu məsafədən uzaq auralar sönür
local tracked = {} -- [Model] = true

local function add(m: Instance)
	if m:IsA("Model") then
		tracked[m] = true
	end
end
for _, m in ipairs(CollectionService:GetTagged("KFF_Fighter")) do
	add(m)
end
CollectionService:GetInstanceAddedSignal("KFF_Fighter"):Connect(add)
CollectionService:GetInstanceRemovedSignal("KFF_Fighter"):Connect(function(m)
	tracked[m] = nil
end)

local rng = Random.new()

local function setEmitters(m: Model, on: boolean)
	for _, name in ipairs({ "AuraVolume", "AuraMotes", "AuraWind" }) do
		local p = m:FindFirstChild(name)
		if p then
			for _, e in ipairs(p:GetChildren()) do
				if e:IsA("ParticleEmitter") and e.Enabled ~= on then
					e.Enabled = on
				end
			end
		end
	end
end

local function flickerBolts(m: Model)
	local bolts = m:FindFirstChild("AuraBolts")
	local vol = m:FindFirstChild("AuraVolume")
	if not bolts or not vol then return end
	local half = vol.Size / 2
	for _, beam in ipairs(bolts:GetChildren()) do
		if beam:IsA("Beam") and beam.Attachment0 and beam.Attachment1 then
			local on = rng:NextNumber() < 0.55
			beam.Enabled = on
			if on then
				local side = rng:NextNumber() < 0.5 and -1 or 1
				local y = rng:NextNumber(-half.Y * 0.6, half.Y * 0.8)
				beam.Attachment0.Position = Vector3.new(side * half.X * rng:NextNumber(0.6, 1.1), y, rng:NextNumber(-half.Z, half.Z))
				beam.Attachment1.Position = beam.Attachment0.Position + Vector3.new(-side * rng:NextNumber(0.3, 0.9), rng:NextNumber(0.8, 1.8), rng:NextNumber(-0.4, 0.4))
			end
		end
	end
end

local acc = 0
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < 0.09 then return end
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	for m in pairs(tracked) do
		if not m.Parent then
			tracked[m] = nil
		elseif m.PrimaryPart then
			-- Settings (VisualSettings): effektlər söndürülübsə aura hissəcikləri / ildırımlar yanmır
			local allowed = VisualSettings.FxAllowed(m)
			local near = allowed and (m.PrimaryPart.Position - camPos).Magnitude < LOD_RANGE
			setEmitters(m, near)
			if near then
				flickerBolts(m)
			elseif not allowed then
				local bolts = m:FindFirstChild("AuraBolts")
				if bolts then
					for _, b in ipairs(bolts:GetChildren()) do
						if b:IsA("Beam") and b.Enabled then b.Enabled = false end
					end
				end
			end
		end
	end
end)
