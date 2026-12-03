-- src-managed: Üst panel (My Base / Market / Sell). Referans dizayn: tünd şüşə fon, rəngli kənar, solda ikon, sağda ad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
-- Teleport remote-u server Travel.Init-də yaranır. Gözləyib skript dayanmasın: düymələr yenə yaransın.
local teleport = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Teleport", 10)

local BUTTONS = {
	-- Id-lər Travel.lua-dakı destinasiyalardır: Home = My Base, Plaza = Market (Capsule Market), Sell = Trader
	{ Id = "Home", Icon = "🏠", Text = "My Base", Color = Color3.fromRGB(90, 210, 110) },
	{ Id = "Plaza", Icon = "🛒", Text = "Market", Color = Color3.fromRGB(255, 165, 60) },
	{ Id = "Sell", Icon = "💵", Text = "Sell", Color = Color3.fromRGB(255, 90, 100) },
}

local gui = Instance.new("ScreenGui")
gui.Name = "TravelHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- Roblox üst menyusunun altında görünsün
gui.DisplayOrder = 10
gui.Parent = player:WaitForChild("PlayerGui")

local BTN_W, BTN_H, GAP = 160, 50, 10

local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.BackgroundTransparency = 1
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.new(0.5, 0, 0, 2)
bar.Size = UDim2.new(0, #BUTTONS * BTN_W + (#BUTTONS - 1) * GAP, 0, BTN_H)
bar.Parent = gui

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, GAP)
layout.Parent = bar

-- Kiçik ekranlarda kiçilsin
local scale = Instance.new("UIScale")
scale.Parent = bar
local function updateScale()
	local cam = workspace.CurrentCamera
	if cam then
		scale.Scale = math.clamp(cam.ViewportSize.X / 1100, 0.55, 1)
	end
end
updateScale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)

for i, info in ipairs(BUTTONS) do
	-- düymənin özü (klik + hover üçün), şəffaf; görünən hissə aşağıdakı çərçivələrdir
	local btn = Instance.new("TextButton")
	btn.Name = info.Id
	btn.LayoutOrder = i
	btn.Size = UDim2.fromOffset(BTN_W, BTN_H)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = bar

	local btnScale = Instance.new("UIScale")
	btnScale.Parent = btn

	-- fon: tünd şüşə (gradient yalnız bu çərçivəyə təsir edir, mətnə yox)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = Color3.fromRGB(24, 26, 36)
	body.BorderSizePixel = 0
	body.Parent = btn
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = body
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(44, 47, 62), Color3.fromRGB(12, 13, 20))
	grad.Rotation = 90
	grad.Parent = body
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = info.Color
	border.Thickness = 3
	border.Parent = body

	-- ikon (solda, rəngli dairədə)
	local iconBg = Instance.new("Frame")
	iconBg.Name = "IconBg"
	iconBg.AnchorPoint = Vector2.new(0, 0.5)
	iconBg.Position = UDim2.new(0, 6, 0.5, 0)
	iconBg.Size = UDim2.fromOffset(38, 38)
	iconBg.BackgroundColor3 = info.Color
	iconBg.BackgroundTransparency = 0.8
	iconBg.BorderSizePixel = 0
	iconBg.Parent = body
	local iconCorner = Instance.new("UICorner")
	iconCorner.CornerRadius = UDim.new(1, 0)
	iconCorner.Parent = iconBg

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(1, 1)
	icon.Font = Enum.Font.GothamBold
	icon.Text = info.Icon
	icon.TextScaled = true
	icon.TextColor3 = Color3.new(1, 1, 1)
	icon.Parent = iconBg

	-- ad (sağda)
	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.new(0, 52, 0.5, 0)
	text.Size = UDim2.new(1, -58, 0.6, 0)
	text.Font = Enum.Font.FredokaOne
	text.Text = info.Text
	text.TextScaled = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Parent = body
	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 2
	tStroke.Color = Color3.fromRGB(10, 10, 16)
	tStroke.Parent = text

	btn.MouseEnter:Connect(function()
		TweenService:Create(btnScale, TweenInfo.new(0.1), { Scale = 1.06 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btnScale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	btn.Activated:Connect(function()
		btnScale.Scale = 0.92
		TweenService:Create(btnScale, TweenInfo.new(0.15), { Scale = 1 }):Play()
		if teleport then teleport:FireServer(info.Id) end
	end)
end
