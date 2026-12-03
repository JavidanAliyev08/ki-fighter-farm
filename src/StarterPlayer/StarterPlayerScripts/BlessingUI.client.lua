-- src-managed: "Blessed by the Gods" boost göstəricisi (BlessingConfig). Yuxarıda ortada lövhə:
-- aktivdirsə boost + qalan vaxt, deyilsə növbətiyə qədər countdown. Boost başlayanda ekranın ortasında böyük mesaj.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local BlessingConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BlessingConfig"))

local FONT = Enum.Font.FredokaOne
local RGB = Color3.fromRGB
local GOLD = RGB(255, 215, 70)

local gui = Instance.new("ScreenGui")
gui.Name = "BlessingUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 15
gui.Parent = player:WaitForChild("PlayerGui")

local function label(parent, size, pos, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.Size = size
	l.Position = pos
	l.TextColor3 = color or Color3.new(1, 1, 1)
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Parent = l
	l.Parent = parent
	return l
end

---------------------------------------------------------------- yuxarıdakı lövhə
local pill = Instance.new("Frame")
pill.AnchorPoint = Vector2.new(0.5, 0)
pill.Position = UDim2.new(0.5, 0, 0, 60) -- TravelHud (My Base / Market / Sell) altında, Market-in mərkəzində (BTN_H 50 + GAP 10 + 2)
pill.Size = UDim2.fromOffset(330, 52)
pill.BackgroundColor3 = RGB(28, 24, 44)
pill.BackgroundTransparency = 0.1
pill.Parent = gui
local pillCorner = Instance.new("UICorner"); pillCorner.CornerRadius = UDim.new(0, 14); pillCorner.Parent = pill
local pillStroke = Instance.new("UIStroke"); pillStroke.Thickness = 3; pillStroke.Color = GOLD; pillStroke.Parent = pill
local topLbl = label(pill, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 4), GOLD)
local botLbl = label(pill, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 28))
TweenService:Create(pillStroke, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.6 }):Play()

---------------------------------------------------------------- böyük mesaj
local popup = Instance.new("Frame")
popup.AnchorPoint = Vector2.new(0.5, 0.5)
popup.Position = UDim2.fromScale(0.5, 0.32)
popup.Size = UDim2.fromOffset(560, 130)
popup.BackgroundTransparency = 1
popup.Visible = false
popup.Parent = gui
local popTitle = label(popup, UDim2.new(1, 0, 0, 62), UDim2.new(), GOLD)
popTitle.Text = "✨ You are blessed by the Gods! ✨"
local popPerk = label(popup, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 66))
local popDesc = label(popup, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 106), RGB(220, 220, 235))
local popScale = Instance.new("UIScale"); popScale.Parent = popup

local function showPopup(b)
	popPerk.Text = b.icon .. "  " .. b.name .. "  " .. b.icon
	popPerk.TextColor3 = b.color
	popDesc.Text = b.desc .. " for " .. math.floor(BlessingConfig.Duration / 60) .. " minutes!"
	popup.Visible = true
	popScale.Scale = 0.4
	TweenService:Create(popScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(5, function()
		local t = TweenService:Create(popScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
		t:Play()
		t.Completed:Wait()
		popup.Visible = false
	end)
end

local function clock(sec: number): string
	sec = math.max(0, math.floor(sec))
	return ("%d:%02d"):format(sec // 60, sec % 60)
end

---------------------------------------------------------------- yeniləmə
local lastKey = nil
local first = true
while true do
	local now = workspace:GetServerTimeNow()
	local b, endsAt, nextStart = BlessingConfig.Current(now)
	if b then
		topLbl.Text = "✨ BLESSED BY THE GODS ✨"
		botLbl.Text = b.icon .. " " .. b.name .. "  •  " .. clock(endsAt - now)
		botLbl.TextColor3 = b.color
		pillStroke.Color = b.color
		local key = b.id .. ":" .. tostring(endsAt)
		if key ~= lastKey and not first then showPopup(b) end
		lastKey = key
	else
		topLbl.Text = "Next Gods' Blessing"
		botLbl.Text = "⏳ in " .. clock(nextStart - now)
		botLbl.TextColor3 = Color3.new(1, 1, 1)
		pillStroke.Color = GOLD
		lastKey = nil
	end
	if first and b then showPopup(b) end -- girəndə boost aktivdirsə də göstər
	first = false
	task.wait(0.5)
end
