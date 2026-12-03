-- LocalScript: StarterPlayer/StarterPlayerScripts/OfflineEarningsUI
-- Oyuna girəndə offline earnings pəncərəsi: oflayn müddət (max 6 saat) və qazanılan Ki (gəlirin 5%-i).
-- Server player attribute "OfflineKi" / "OfflineSecs" qoyur (GameServer data.OfflinePending); "TAKE" = Actions.OfflineClaim.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local RequestFn = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Request") :: RemoteFunction

local RGB = Color3.fromRGB
local FONT = Enum.Font.FredokaOne
local KI_COLOR = RGB(120, 220, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "OfflineEarnings"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 60
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local dim = Instance.new("Frame")
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = Color3.new(0, 0, 0)
dim.BackgroundTransparency = 1
dim.BorderSizePixel = 0
dim.Parent = gui

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(380, 300)
panel.BackgroundColor3 = RGB(36, 33, 54)
panel.BorderSizePixel = 0
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(380, 300)
sizeLimit.Parent = panel
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 18)
local stroke = Instance.new("UIStroke")
stroke.Color = KI_COLOR
stroke.Thickness = 3
stroke.Parent = panel
local grad = Instance.new("UIGradient")
grad.Color = ColorSequence.new(RGB(60, 56, 92), RGB(30, 28, 44))
grad.Rotation = 90
grad.Parent = panel

local function label(text: string, y: number, h: number, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, y)
	l.Size = UDim2.new(1, -40, 0, h)
	l.Font = FONT
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.Parent = panel
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	local st = Instance.new("UIStroke")
	st.Color = RGB(10, 8, 20)
	st.Thickness = 2
	st.Parent = l
	return l
end

label("🌙 OFFLINE EARNINGS", 18, 34, 30, RGB(255, 230, 140))
local timeLbl = label("You were away for 0m", 60, 24, 20, RGB(210, 205, 230))
local kiLbl = label("+0 Ki", 104, 60, 50, KI_COLOR)
label(("Your fighters kept training: %d%% of your income (max %dh)"):format(
	math.floor(Config.OfflineRate * 100 + 0.5), math.floor(Config.OfflineMaxSeconds / 3600)), 172, 36, 16, RGB(170, 165, 195)).TextWrapped = true

local take = Instance.new("TextButton")
take.AnchorPoint = Vector2.new(0.5, 1)
take.Position = UDim2.new(0.5, 0, 1, -20)
take.Size = UDim2.fromOffset(200, 56)
take.BackgroundColor3 = RGB(70, 200, 100)
take.BorderSizePixel = 0
take.Font = FONT
take.Text = "TAKE"
take.TextSize = 30
take.TextColor3 = Color3.new(1, 1, 1)
take.AutoButtonColor = true
take.Parent = panel
Instance.new("UICorner", take).CornerRadius = UDim.new(0, 14)
local tStroke = Instance.new("UIStroke")
tStroke.Color = RGB(20, 90, 40)
tStroke.Thickness = 3
tStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
tStroke.Parent = take

local function fmtTime(secs: number): string
	secs = math.max(0, math.floor(secs))
	local h, m = math.floor(secs / 3600), math.floor(secs % 3600 / 60)
	if h > 0 then return ("%dh %dm"):format(h, m) end
	if m > 0 then return ("%dm"):format(m) end
	return ("%ds"):format(secs)
end

-- açılış: say animasiyası 0 -> məbləğ
local countConn: RBXScriptConnection? = nil
local claiming = false
local function open()
	local ki = tonumber(player:GetAttribute("OfflineKi")) or 0
	if ki <= 0 then return end
	local secs = tonumber(player:GetAttribute("OfflineSecs")) or 0
	timeLbl.Text = "You were away for " .. fmtTime(secs) .. (secs >= Config.OfflineMaxSeconds and " (max)" or "")
	claiming = false
	take.Text = "TAKE"
	gui.Enabled = true
	dim.BackgroundTransparency = 1
	scale.Scale = 0.6
	TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	if countConn then countConn:Disconnect() end
	local t0 = os.clock()
	countConn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / 1.2, 0, 1)
		k = 1 - (1 - k) ^ 3
		kiLbl.Text = "+" .. Config.FormatNumber(math.floor(ki * k)) .. " " .. Config.CurrencyName
		if k >= 1 and countConn then countConn:Disconnect() countConn = nil end
	end)
end

local function close()
	TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	local tw = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.6 })
	tw.Completed:Once(function() gui.Enabled = false end)
	tw:Play()
end

take.Activated:Connect(function()
	if claiming then return end
	claiming = true
	take.Text = "..."
	local ok, res = pcall(RequestFn.InvokeServer, RequestFn, "OfflineClaim")
	if ok and type(res) == "table" and res.ok then
		close()
	else
		claiming = false
		take.Text = "TAKE"
		if (tonumber(player:GetAttribute("OfflineKi")) or 0) <= 0 then close() end
	end
end)

-- başlanğıc cutscene (KFF_LoadingCutscene) bitəndən sonra açılır
local function afterIntro(fn: () -> ())
	task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		while playerGui:FindFirstChild("KFF_LoadingCutscene") do
			task.wait(0.2)
		end
		task.wait(0.5)
		fn()
	end)
end

player:GetAttributeChangedSignal("OfflineKi"):Connect(function()
	if (tonumber(player:GetAttribute("OfflineKi")) or 0) > 0 then
		afterIntro(open)
	end
end)
if (tonumber(player:GetAttribute("OfflineKi")) or 0) > 0 then
	afterIntro(open) -- cutscene bitəndən sonra
end
