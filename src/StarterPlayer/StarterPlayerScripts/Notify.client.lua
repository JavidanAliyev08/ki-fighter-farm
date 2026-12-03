local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify")

local COLORS = {
	info = Color3.fromRGB(255, 255, 255),
	success = Color3.fromRGB(90, 255, 110),
	error = Color3.fromRGB(255, 80, 80),
	rare = Color3.fromRGB(255, 200, 40),
}

local gui = Instance.new("ScreenGui")
gui.Name = "NotifyGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

local holder = Instance.new("Frame")
holder.BackgroundTransparency = 1
holder.AnchorPoint = Vector2.new(0.5, 0)
holder.Position = UDim2.new(0.5, 0, 0.12, 0)
holder.Size = UDim2.new(0.5, 0, 0.4, 0)
holder.Parent = gui

local layout = Instance.new("UIListLayout")
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 4)
layout.Parent = holder

local order = 0

event.OnClientEvent:Connect(function(text: string, kind: string, color: Color3?)
	order += 1
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, kind == "rare" and 46 or 32)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or COLORS[kind] or COLORS.info
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Parent = label
	label.Parent = holder

	local children = holder:GetChildren()
	if #children > 7 then
		for _, c in ipairs(children) do
			if c:IsA("TextLabel") and c ~= label then
				c:Destroy()
				break
			end
		end
	end

	task.delay(kind == "rare" and 3.5 or 2.2, function()
		local info = TweenInfo.new(0.4)
		TweenService:Create(label, info, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		task.wait(0.45)
		label:Destroy()
	end)
end)
