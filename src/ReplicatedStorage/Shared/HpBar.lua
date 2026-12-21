-- ModuleScript: ReplicatedStorage/Shared/HpBar (client only)
-- One small health bar for every enemy in the world: coloured fill, white part that follows late, flash on hit.
--   local bar = HpBar.new(adornee, { offset = studs up, width = px, color, range })   bar:set(0..1)   bar:destroy()
local TweenService = game:GetService("TweenService")

local HpBar = {}
HpBar.__index = HpBar

local GREEN, YELLOW, RED = Color3.fromRGB(90, 230, 110), Color3.fromRGB(255, 205, 70), Color3.fromRGB(255, 75, 70)

local function frame(parent: Instance, color: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
	return f
end

function HpBar.new(adornee: BasePart, o: any?)
	o = o or {}
	local gui = Instance.new("BillboardGui")
	gui.Name = "HpBar"
	gui.Size = UDim2.fromOffset(o.width or 84, o.height or 10)
	gui.StudsOffsetWorldSpace = Vector3.new(0, o.offset or 2, 0)
	gui.MaxDistance = o.range or 70
	gui.LightInfluence = 0
	gui.AlwaysOnTop = o.onTop == true
	gui.Adornee = adornee
	local back = frame(gui, Color3.fromRGB(18, 16, 26), 1)
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = Color3.fromRGB(10, 8, 16)
	st.Parent = back
	local late = frame(back, Color3.new(1, 1, 1), 2)
	local fill = frame(back, o.color or GREEN, 3)
	gui.Parent = adornee
	return setmetatable({ gui = gui, late = late, fill = fill, color = o.color, k = 1 }, HpBar)
end

function HpBar:set(k: number)
	k = math.clamp(k, 0, 1)
	self.k = k
	local color = self.color or (k > 0.55 and GREEN or k > 0.25 and YELLOW or RED)
	self.fill.Size = UDim2.fromScale(k, 1)
	self.fill.Visible = k > 0.01
	self.fill.BackgroundColor3 = Color3.new(1, 1, 1)
	TweenService:Create(self.fill, TweenInfo.new(0.16), { BackgroundColor3 = color }):Play()
	TweenService:Create(self.late, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.12), { Size = UDim2.fromScale(k, 1) }):Play()
end

function HpBar:destroy()
	self.gui:Destroy()
end

return HpBar
