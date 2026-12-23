-- ModuleScript: ReplicatedStorage/Shared/Combat/SlotFx (client only)
-- One look for each moment of a farming slot: Unlock (glass breaks), Start (first battle), Leave, Level, Rank.
-- The entrance itself is played by Actor:enter in FarmDuel.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Shared = script.Parent.Parent
local Vfx = require(Shared:WaitForChild("Vfx")) :: any
local CombatFx = require(Shared:WaitForChild("CombatFx")) :: any
local CameraShake = require(Shared:WaitForChild("CameraShake")) :: any
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))

local V = Vector3.new
local BLUE, GLASS = Color3.fromRGB(110, 215, 255), Color3.fromRGB(150, 175, 235)
local RED = Color3.fromRGB(255, 120, 80)
local SlotFx = {}

local function top(pad: BasePart): Vector3
	return pad.Position + V(0, pad.Size.Y / 2 + 0.15, 0)
end
local function allowed(pad: Instance): boolean
	return VisualSettings.FxAllowed(pad)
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

-- light that runs once around the edge of the pad
local function lap(pad: BasePart, color: Color3, dur: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size = Enum.Material.Neon, color, V(0.4, 0.4, 0.4)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = V(0, 0.5, 0), V(0, -0.2, 0)
	a0.Parent, a1.Parent = p, p
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1, t.Color = a0, a1, ColorSequence.new(Color3.new(1, 1, 1), color)
	t.Lifetime, t.LightEmission, t.LightInfluence, t.Transparency = dur * 0.7, 1, 0, NumberSequence.new(0.1, 1)
	t.Parent = p
	local hx, hz, y = pad.Size.X / 2 - 0.4, pad.Size.Z / 2 - 0.4, pad.Size.Y / 2 + 0.2
	local pts = { V(-hx, y, -hz), V(hx, y, -hz), V(hx, y, hz), V(-hx, y, hz), V(-hx, y, -hz) }
	p.CFrame = pad.CFrame * CFrame.new(pts[1])
	p.Parent = workspace
	task.spawn(function()
		for i = 2, 5 do
			local tw = TweenService:Create(p, TweenInfo.new(dur / 4, Enum.EasingStyle.Linear), { CFrame = pad.CFrame * CFrame.new(pts[i]) })
			tw:Play()
			tw.Completed:Wait()
		end
		p.Transparency = 1
	end)
	Debris:AddItem(p, dur * 2 + 0.5)
end

function SlotFx.Unlock(pad: BasePart, slot: any)
	if not allowed(pad) then return end
	local c = top(pad)
	GameAudio.sfx("glass") GameAudio.sfx("ding")
	-- the glass cover bursts into shards
	local n = Vfx.low() and 8 or 16
	for i = 1, n do
		local a = i / n * math.pi * 2
		local dir = V(math.cos(a), 0, math.sin(a))
		local s = Instance.new("WedgePart")
		s.Anchored, s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = true, false, false, false, false
		s.Material, s.Color, s.Transparency = Enum.Material.Glass, GLASS, 0.35
		s.Size = V(0.15, 1.6 + i % 3 * 0.5, 1.2 + i % 2 * 0.6)
		local at = CFrame.new(c + dir * (pad.Size.X / 2 - 1) + V(0, 1.5 + i % 4, 0)) * CFrame.Angles(a, a * 2, 0)
		s.CFrame = at
		s.Parent = workspace
		TweenService:Create(s, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = at.Position + dir * 7 + V(0, 4 - i % 4 * 2, 0), Orientation = V(i * 70, i * 110, i * 40), Transparency = 1 }):Play()
		Debris:AddItem(s, 0.8)
	end
	lap(pad, BLUE, 0.9)
	Vfx.groundRing(c, BLUE, pad.Size.X * 0.6, 0.6)
	Vfx.burst("ember", c + V(0, 1, 0), BLUE, 24, 1.3)
	Vfx.light(c + V(0, 4, 0), BLUE, 26, 5, 0.6)
	CameraShake.near(c, 60, 0.35, 0.35)
	CombatFx.damageNumber(c + V(0, 5, 0), "SLOT " .. tostring(slot) .. " OPEN!", BLUE, true)
end

-- watches the lock glass that GameServer shows and hides
function SlotFx.WatchLock(pad: BasePart, slot: number, live: () -> boolean)
	local function hook(cover: Instance)
		if cover.Name ~= "LockCover" or not cover:IsA("BasePart") then return end
		local locked = cover.Transparency < 0.9
		cover:GetPropertyChangedSignal("Transparency"):Connect(function()
			local now = cover.Transparency < 0.9
			if locked and not now and live() then SlotFx.Unlock(pad, slot) end
			locked = now
		end)
	end
	local c = pad:FindFirstChild("LockCover")
	if c then hook(c) end
	pad.ChildAdded:Connect(hook)
end

-- the first foe has come: this slot is farming now
function SlotFx.Start(pad: BasePart)
	if not allowed(pad) then return end
	GameAudio.sfx("whoosh", { pos = top(pad), world = true })
	lap(pad, RED, 0.7)
	Vfx.groundRing(top(pad), RED, 7, 0.45)
	CombatFx.damageNumber(top(pad) + V(0, 6, 0), "FIGHT!", RED, false)
end

function SlotFx.Leave(pad: BasePart)
	if not allowed(pad) then return end
	local c = top(pad)
	Vfx.burst("streak", c + V(0, 3, 0), BLUE, 14, 1.2)
	Vfx.burst("smoke", c + V(0, 1, 0), Color3.fromRGB(210, 220, 240), 6, 0.8)
	Vfx.ring(CFrame.new(c), BLUE, 1, 0.35, 0.5, 6) -- closes instead of opening
end

function SlotFx.Level(pad: BasePart, level: number, color: Color3)
	if not allowed(pad) then return end
	GameAudio.sfx("ding", { pos = top(pad), pitch = 1.2, vol = 0.8, world = true })
	CombatFx.damageNumber(top(pad) + V(0, 7.5, 0), "LEVEL " .. tostring(level), color, false, 0.8)
end

function SlotFx.Rank(pad: BasePart, rank: string, color: Color3)
	if not allowed(pad) then return end
	local c = top(pad)
	lap(pad, color, 0.8)
	GameAudio.sfx("powerUp", { vol = 0.8 }) GameAudio.sfx("sparkle", { vol = 0.7 })
	Vfx.blast(c, color, 8)
	for i = 0, 3 do -- rings climb up the fighter
		task.delay(i * 0.07, function() Vfx.ring(CFrame.new(c + V(0, 1 + i * 2, 0)), color, 4 - i * 0.5, 0.4, 0.5) end)
	end
	Vfx.light(c + V(0, 4, 0), color, 24, 5, 0.5)
	CameraShake.near(c, 50, 0.3, 0.3)
	CombatFx.damageNumber(c + V(0, 8, 0), "RANK " .. tostring(rank), color, true)
end

-- light pillar of a hatch, higher and wider with the rarity
function SlotFx.Pillar(pad: BasePart, color: Color3, order: number)
	local base = CFrame.new(top(pad))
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

return SlotFx
