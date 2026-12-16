-- src-managed: Ki Fighter Farm - 3D hatch effect on the pad (local only)
-- Light pillar + shockwave ring + spark burst + flash, tinted by rarity / variant.
-- Also: pulse on the pad when one of my placed fighters gains a level, changes rank or gets a weapon (read from DataUpdate).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local CameraShake = require(Shared:WaitForChild("CameraShake"))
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
	for i = 1, (big and 3 or 1) do
		task.delay((i - 1) * 0.14, function()
			Vfx.groundRing((base * CFrame.new(0, 0.2, 0)).Position, color, 8 + order - (i - 1) * 2, 0.6)
		end)
	end
	Vfx.burst("ember", (base * CFrame.new(0, 1, 0)).Position, color, 8 + order * 3, 1.2)
	if big then CameraShake.near(base.Position, 70, 0.4 + order * 0.12, 0.5) end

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

-- Upgrade pulse ---------------------------------------------------------------
local RankConfig = require(Shared:WaitForChild("RankConfig"))
local LEVEL_COLOR = Color3.fromRGB(110, 215, 255)
local WEAPON_COLOR = Color3.fromRGB(255, 210, 90)

local SlotFx = require(Shared:WaitForChild("Combat"):WaitForChild("SlotFx"))
local function padOf(slot: string): BasePart?
	local plot = myPlot()
	local p = plot and plot:FindFirstChild("Pads")
	return p and p:FindFirstChild("Pad" .. slot) :: BasePart?
end

local function pulse(slot: string, color: Color3, strong: boolean)
	local base = slotCFrame(slot)
	if not base then return end
	local pos = base.Position
	Vfx.groundRing(pos + Vector3.new(0, 0.25, 0), color, strong and 6.5 or 4.5, 0.5, strong and 0.8 or 0.5)
	Vfx.burst("ember", pos + Vector3.new(0, 0.8, 0), color, strong and 18 or 10, strong and 1.2 or 0.9)
	Vfx.burst("core", pos + Vector3.new(0, 3, 0), color, 1, strong and 8 or 5)
	Vfx.light(pos + Vector3.new(0, 3, 0), color, 14, strong and 4 or 2.5, 0.5)
end

local seen: { [string]: { level: number, rank: any, weapon: any } } = {}
local primed = false
local lastPulse: { [string]: number } = {}
Remotes:WaitForChild("DataUpdate").OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or type(d.Inventory) ~= "table" or type(d.Placed) ~= "table" then return end
	local show = primed and VisualSettings.Get("MyFX")
	local now = os.clock()
	local fresh = {}
	for slot, uid in d.Placed do
		local item = d.Inventory[uid]
		if type(item) ~= "table" then continue end
		local cur = { level = item.level or 1, rank = item.rank, weapon = item.weapon }
		fresh[uid] = cur
		local old = seen[uid]
		slot = tostring(slot)
		if show and old and now - (lastPulse[slot] or 0) > 0.35 then
			local r = cur.rank ~= old.rank and cur.rank and RankConfig.Get(cur.rank)
			local color = r and r.color or (cur.level > old.level and LEVEL_COLOR) or (cur.weapon and cur.weapon ~= old.weapon and WEAPON_COLOR) or nil
			if color then
				lastPulse[slot] = now
				local pad = padOf(slot)
				if r and pad then
					SlotFx.Rank(pad, cur.rank, color)
				else
					pulse(slot, color, cur.level % 10 == 0)
					if pad and cur.level > old.level then SlotFx.Level(pad, cur.level, color) end
				end
			end
		end
	end
	seen = fresh
	primed = true
end)
