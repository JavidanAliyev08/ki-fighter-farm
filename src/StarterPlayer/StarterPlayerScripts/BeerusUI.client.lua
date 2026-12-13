-- LocalScript: StarterPlayer/StarterPlayerScripts/BeerusUI
-- Beerus-un təhdidi client (Beerus.server.lua): Beerus Plaza-dadırsa yuxarıda "Feast" metri + vaxt,
-- aktiv bonus / cəza göstəricisi (Player attr BeerusMult / BeerusUntil), "Hakai" = bənövşəyi ekran partlayışı + silkələnmə.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Beerus") :: RemoteEvent
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local PURPLE = Color3.fromRGB(190, 120, 230)

local gui = Instance.new("ScreenGui")
gui.Name = "BeerusUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 13
gui.Parent = player:WaitForChild("PlayerGui")

local meter = Instance.new("Frame")
meter.AnchorPoint = Vector2.new(0.5, 0)
meter.Position = UDim2.new(0.5, 0, 0, 156) -- Blessing (y 60) + Invasion (y 120) zolaqlarının altında
meter.Size = UDim2.fromOffset(440, 58)
meter.BackgroundColor3 = Color3.fromRGB(30, 16, 40)
meter.BackgroundTransparency = 0.15
meter.Visible = false
meter.Parent = gui
Instance.new("UICorner", meter).CornerRadius = UDim.new(0, 12)
do local s = Instance.new("UIStroke"); s.Color = PURPLE; s.Thickness = 2.5; s.Parent = meter end
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(10, 4)
title.Size = UDim2.new(1, -120, 0, 24)

-- Beerus-a teleport (server: Beerus.server.lua "Teleport")
local tpBtn = Instance.new("TextButton")
tpBtn.Name = "TeleportButton"
tpBtn.AnchorPoint = Vector2.new(1, 0)
tpBtn.Position = UDim2.new(1, -8, 0, 4)
tpBtn.Size = UDim2.fromOffset(100, 24)
tpBtn.BackgroundColor3 = Color3.fromRGB(140, 80, 200)
tpBtn.Font = FONT
tpBtn.TextScaled = true
tpBtn.TextColor3 = Color3.new(1, 1, 1)
tpBtn.Text = "🌀 Teleport"
tpBtn.Parent = meter
Instance.new("UICorner", tpBtn).CornerRadius = UDim.new(0, 8)
tpBtn.Activated:Connect(function()
	remote:FireServer("Teleport")
end)
title.Font = FONT
title.TextScaled = true
title.TextColor3 = Color3.new(1, 1, 1)
title.Parent = meter
local barBg = Instance.new("Frame")
barBg.Position = UDim2.fromOffset(10, 32)
barBg.Size = UDim2.new(1, -20, 0, 16)
barBg.BackgroundColor3 = Color3.fromRGB(50, 30, 60)
barBg.Parent = meter
Instance.new("UICorner", barBg).CornerRadius = UDim.new(0.5, 0)
local bar = Instance.new("Frame")
bar.Size = UDim2.fromScale(0, 1)
bar.BackgroundColor3 = Color3.fromRGB(255, 190, 90)
bar.Parent = barBg
Instance.new("UICorner", bar).CornerRadius = UDim.new(0.5, 0)

-- bonus / cəza nişanı (sol aşağı, Ki yazısının üstündə)
local buff = Instance.new("TextLabel")
buff.AnchorPoint = Vector2.new(0, 1)
buff.Position = UDim2.new(0, 140, 1, -150)
buff.Size = UDim2.fromOffset(260, 26)
buff.BackgroundTransparency = 1
buff.Font = FONT
buff.TextScaled = true
buff.TextXAlignment = Enum.TextXAlignment.Left
buff.Visible = false
buff.Parent = gui
do local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.Parent = buff end

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(150, 60, 220)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 50
flash.Parent = gui
local big = Instance.new("TextLabel")
big.AnchorPoint = Vector2.new(0.5, 0.5)
big.Position = UDim2.fromScale(0.5, 0.4)
big.Size = UDim2.fromOffset(700, 140)
big.BackgroundTransparency = 1
big.Font = FONT
big.TextScaled = true
big.TextTransparency = 1
big.Text = "" -- boş: default "Label" konturu görünməsin
big.ZIndex = 51
big.Parent = gui
local bigStroke = Instance.new("UIStroke")
bigStroke.Thickness = 3
bigStroke.Transparency = 1
bigStroke.Parent = big

local function shout(text: string, color: Color3, flashColor: Color3?)
	big.Text = text
	big.TextColor3 = color
	big.TextTransparency = 0
	bigStroke.Transparency = 0
	local ti = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.4)
	TweenService:Create(big, ti, { TextTransparency = 1 }):Play()
	TweenService:Create(bigStroke, ti, { Transparency = 1 }):Play()
	if flashColor then
		flash.BackgroundColor3 = flashColor
		flash.BackgroundTransparency = 0.15
		TweenService:Create(flash, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
	end
end

remote.OnClientEvent:Connect(function(kind, who)
	if kind == "Arrive" then
		shout("😾 BEERUS IS HUNGRY", PURPLE, nil)
	elseif kind == "Pleased" then
		shout("😋 BEERUS IS PLEASED!", Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 220, 140))
	elseif kind == "Hakai" then
		shout("💥 HAKAI!", Color3.fromRGB(230, 150, 255), Color3.fromRGB(150, 60, 220))
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local k = os.clock() - t0
			if k > 1.2 then conn:Disconnect() return end
			local a = 2 * (1 - k / 1.2)
			local cam = workspace.CurrentCamera
			cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
		end)
	end
end)

RunService.RenderStepped:Connect(function()
	local hungry = workspace:GetAttribute("BEE_State") == "Hungry"
	meter.Visible = hungry and Players.LocalPlayer:GetAttribute("LegendaryState") == nil and Players.LocalPlayer:GetAttribute("BlackGokuState") == nil -- boss döyüşündə gizli
	if hungry then
		local fed, need = tonumber(workspace:GetAttribute("BEE_Fed")) or 0, math.max(1, tonumber(workspace:GetAttribute("BEE_Need")) or 1)
		local left = math.max(0, (tonumber(workspace:GetAttribute("BEE_At")) or 0) - workspace:GetServerTimeNow())
		title.Text = ("😾 FEED BEERUS at the Plaza  •  %d/%d meals  •  %d:%02d"):format(fed, need, left // 60, math.floor(left % 60))
		bar.Size = UDim2.fromScale(math.clamp(fed / need, 0, 1), 1)
	end
	local untilT = tonumber(player:GetAttribute("BeerusUntil")) or 0
	local left = untilT - os.time()
	if left > 0 then
		local mult = tonumber(player:GetAttribute("BeerusMult")) or 1
		buff.Visible = true
		buff.Text = (mult >= 1 and "😋 Beerus x%g Ki  %d:%02d" or "💥 Hakai x%g Ki  %d:%02d"):format(mult, left // 60, left % 60)
		buff.TextColor3 = mult >= 1 and Color3.fromRGB(255, 220, 120) or Color3.fromRGB(220, 140, 255)
	else
		buff.Visible = false
	end
end)
