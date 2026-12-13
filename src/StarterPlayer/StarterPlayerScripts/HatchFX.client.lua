-- src-managed: Ki Fighter Farm - 3D hatch effect on the pad (local only)
-- Light pillar + shockwave ring + spark burst + flash, tinted by rarity / variant.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function myPlot(): Instance?
	local plots = workspace:FindFirstChild("Plots")
	for _, p in ipairs(plots and plots:GetChildren() or {}) do
		if p:GetAttribute("OwnerUserId") == player.UserId then return p end
	end
	return nil
end

local function pivotOf(inst: Instance?): CFrame?
	if not inst then return nil end
	if inst:IsA("BasePart") then return inst.CFrame * CFrame.new(0, inst.Size.Y / 2, 0) end
	if inst:IsA("Model") then
		local cf, size = inst:GetBoundingBox()
		return cf * CFrame.new(0, -size.Y / 2, 0)
	end
	return nil
end

-- fighter stand slot first (where the fighter actually shows), then the pad
local function slotCFrame(slot: string): CFrame?
	local plot = myPlot()
	if not plot then return nil end
	local stand = plot:FindFirstChild("FighterStand")
	local slots = stand and stand:FindFirstChild("Slots")
	local s = slots and slots:FindFirstChild("Slot" .. slot)
	local cf = pivotOf(s)
	if cf then return cf end
	local pads = plot:FindFirstChild("Pads")
	cf = pivotOf(pads and pads:FindFirstChild("Pad" .. slot))
	if cf then return cf end
	local f2 = plot:FindFirstChild("Floor2")
	local p2 = f2 and f2:FindFirstChild("Pads")
	return pivotOf(p2 and p2:FindFirstChild("Pad" .. slot))
end

local function part(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	return p
end

local function play(slot: string, color: Color3, order: number)
	local base = slotCFrame(slot)
	if not base then return end
	local folder = Instance.new("Folder")
	folder.Name = "HatchFX"
	local up = CFrame.Angles(0, 0, math.rad(90)) -- cylinders are X-aligned
	local big = order >= 5
	local h = 18 + order * 4

	-- light pillar shooting up, then thinning out
	local pillar = part("Pillar", Enum.PartType.Cylinder, Vector3.new(0.5, 1.2, 1.2), base * CFrame.new(0, 0.25, 0) * up, color, 0.15)
	pillar.Parent = folder
	TweenService:Create(pillar, TweenInfo.new(0.25, Enum.EasingStyle.Quart), {
		Size = Vector3.new(h, big and 5 or 3.5, big and 5 or 3.5), CFrame = base * CFrame.new(0, h / 2, 0) * up,
	}):Play()
	task.delay(0.3, function()
		TweenService:Create(pillar, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = Vector3.new(h * 1.1, 0.2, 0.2), Transparency = 1 }):Play()
	end)
	-- white core inside the pillar
	local core = part("Core", Enum.PartType.Cylinder, Vector3.new(0.5, 0.6, 0.6), base * CFrame.new(0, 0.25, 0) * up, Color3.new(1, 1, 1), 0)
	core.Parent = folder
	TweenService:Create(core, TweenInfo.new(0.25, Enum.EasingStyle.Quart), { Size = Vector3.new(h, 1.4, 1.4), CFrame = base * CFrame.new(0, h / 2, 0) * up }):Play()
	task.delay(0.25, function()
		TweenService:Create(core, TweenInfo.new(0.5), { Size = Vector3.new(h, 0.1, 0.1), Transparency = 1 }):Play()
	end)

	-- ground shockwave ring(s)
	for i = 1, (big and 2 or 1) do
		task.delay((i - 1) * 0.15, function()
			local ring = part("Ring", Enum.PartType.Cylinder, Vector3.new(0.3, 2, 2), base * CFrame.new(0, 0.15, 0) * up, color, 0.1)
			ring.Parent = folder
			local r = 16 + order * 2
			TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quart), { Size = Vector3.new(0.05, r, r), Transparency = 1 }):Play()
		end)
	end

	-- sparks + light
	local anchor = Instance.new("Attachment")
	local holder = part("Holder", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.2), base * CFrame.new(0, 1.5, 0), color, 1)
	holder.Parent = folder
	anchor.Parent = holder
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.6, 1.2)
	pe.Speed = NumberRange.new(14, 26 + order * 3)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, -30, 0)
	pe.Drag = 2
	pe.Rate = 0
	pe.Parent = anchor
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 22
	light.Brightness = 6
	light.Parent = holder
	TweenService:Create(light, TweenInfo.new(1, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()

	folder.Parent = workspace
	pe:Emit(25 + order * 8)
	Debris:AddItem(folder, 2.5)
end

Remotes:WaitForChild("CapsuleRevealed").OnClientEvent:Connect(function(_capsuleId, result)
	if type(result) ~= "table" or not result.ok or not result.slot then return end
	if not VisualSettings.Get("MyFX") then return end
	local fighter = Config.FighterById[result.fighterId]
	local rarity = fighter and Config.RarityById[fighter.rarity]
	if not rarity then return end
	local variant = Config.VariantById[result.variant or "Normal"]
	local color = (variant and variant.id ~= "Normal") and variant.color or rarity.color
	play(tostring(result.slot), color, rarity.order)
end)
