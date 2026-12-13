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
	-- entrance: drop in with an overshoot, fade from transparent
	local sc = Instance.new("UIScale")
	sc.Scale = 0.4
	sc.Parent = label
	label.TextTransparency = 1
	stroke.Transparency = 1
	label.Parent = holder
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(label, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 0 }):Play()
	if kind == "rare" then
		-- rare: gold shimmer sweeping across the text
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 210)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
		})
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0) })
		g.Offset = Vector2.new(-1, 0)
		g.Parent = label
		TweenService:Create(g, TweenInfo.new(1.2, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Offset = Vector2.new(1, 0) }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 4 }):Play()
	end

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
		if not label.Parent then return end
		local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(label, info, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		TweenService:Create(sc, info, { Scale = 0.7 }):Play()
		task.wait(0.4)
		label:Destroy()
	end)
end)
