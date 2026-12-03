-- ModuleScript: ReplicatedStorage/Shared/ConfirmDialog
-- Client: "Are you sure?" pəncərəsi. ConfirmDialog.ask(text, onYes) -> Yes basılsa onYes() çağırılır.
local Players = game:GetService("Players")

local ButtonStyle = require(script.Parent:WaitForChild("ButtonStyle"))
local FONT = Enum.Font.FredokaOne

local ConfirmDialog = {}
local gui, msgLabel, yesBtn, noBtn
local pendingYes = nil

local function build()
	if gui then return end
	local player = Players.LocalPlayer

	gui = Instance.new("ScreenGui")
	gui.Name = "ConfirmDialog"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.5
	dim.BorderSizePixel = 0
	dim.Parent = gui

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(0.7, 0.3)
	box.BackgroundColor3 = Color3.fromRGB(40, 37, 58)
	box.BorderSizePixel = 0
	box.Parent = dim
	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(280, 160)
	sc.MaxSize = Vector2.new(460, 230)
	sc.Parent = box
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = box

	msgLabel = Instance.new("TextLabel")
	msgLabel.BackgroundTransparency = 1
	msgLabel.Font = FONT
	msgLabel.TextScaled = true
	msgLabel.TextWrapped = true
	msgLabel.TextColor3 = Color3.new(1, 1, 1)
	msgLabel.Size = UDim2.new(0.9, 0, 0.5, 0)
	msgLabel.Position = UDim2.fromScale(0.05, 0.08)
	msgLabel.Parent = box

	yesBtn = Instance.new("TextButton")
	yesBtn.Font = FONT
	yesBtn.TextScaled = true
	yesBtn.Text = "Yes"
	yesBtn.TextColor3 = Color3.new(1, 1, 1)
	yesBtn.Size = UDim2.new(0.4, 0, 0.25, 0)
	yesBtn.Position = UDim2.fromScale(0.07, 0.68)
	yesBtn.BackgroundColor3 = Color3.fromRGB(60, 170, 90)
	yesBtn.Parent = box
	ButtonStyle.apply(yesBtn, Color3.fromRGB(60, 170, 90))

	noBtn = Instance.new("TextButton")
	noBtn.Font = FONT
	noBtn.TextScaled = true
	noBtn.Text = "No"
	noBtn.TextColor3 = Color3.new(1, 1, 1)
	noBtn.Size = UDim2.new(0.4, 0, 0.25, 0)
	noBtn.Position = UDim2.fromScale(0.53, 0.68)
	noBtn.BackgroundColor3 = Color3.fromRGB(200, 90, 60)
	noBtn.Parent = box
	ButtonStyle.apply(noBtn, Color3.fromRGB(200, 90, 60))

	yesBtn.Activated:Connect(function()
		gui.Enabled = false
		local f = pendingYes
		pendingYes = nil
		if f then f() end
	end)
	noBtn.Activated:Connect(function()
		gui.Enabled = false
		pendingYes = nil
	end)
end

function ConfirmDialog.ask(text: string, onYes: () -> ())
	build()
	msgLabel.Text = text
	pendingYes = onYes
	gui.Enabled = true
end

return ConfirmDialog
