-- LocalScript: StarterPlayer/StarterPlayerScripts/MentorTips
-- Dragon Ball mentorlarından ipuçları (MentorConfig): girişdən M.FirstDelay saniyə sonra salam, sonra hər M.Every saniyə.
-- Kart ekranın aşağı-ortasında, oyunu bloklamır (X ilə bağlanır, M.ShowTime sonra özü gedir).
-- Cutscene / dialoq / Scriptable kamera zamanı gözləyir. Söndürmək: Settings -> Mentor Tips (VisualSettings "MentorTips").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MentorConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "MentorTips"
gui.ResetOnSpawn = false
gui.DisplayOrder = -1 -- HUD-un boş yerində görünür; açıq pəncərə və lövhələr həmişə kartın üstündə qalır
gui.Parent = playerGui

local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 1)
local SHOWN = UDim2.new(0.5, 0, 1, -96) -- above the ClientUI bottom dock (70px + margin)
local HIDDEN = UDim2.new(0.5, 0, 1, 160)
card.Position = HIDDEN
card.Size = UDim2.fromOffset(540, 112)
card.BackgroundColor3 = Color3.fromRGB(16, 14, 28)
card.BackgroundTransparency = 0.08
card.Visible = false
card.Parent = gui
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
local stroke = Instance.new("UIStroke")
stroke.Thickness = 3
stroke.Parent = card
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(540, 112)
limit.Parent = card

local icon = Instance.new("TextLabel")
icon.BackgroundColor3 = Color3.fromRGB(30, 26, 50)
icon.Position = UDim2.fromOffset(12, 12)
icon.Size = UDim2.fromOffset(88, 88)
icon.Font = Enum.Font.GothamBold
icon.TextScaled = true
icon.Parent = card
Instance.new("UICorner", icon).CornerRadius = UDim.new(0.5, 0)

local function label(pos: UDim2, size: UDim2, font: Enum.Font, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.Font = font
	t.TextColor3 = color
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.TextWrapped = true
	t.Parent = card
	return t
end
local nameLbl = label(UDim2.fromOffset(112, 10), UDim2.new(1, -160, 0, 24), Enum.Font.FredokaOne, Color3.new(1, 1, 1))
nameLbl.TextScaled = true
local lineLbl = label(UDim2.fromOffset(112, 36), UDim2.new(1, -128, 0, 22), Enum.Font.GothamBold, Color3.fromRGB(230, 225, 255))
lineLbl.TextSize = 16
local tipLbl = label(UDim2.fromOffset(112, 60), UDim2.new(1, -128, 0, 44), Enum.Font.Gotham, Color3.fromRGB(255, 235, 150))
tipLbl.TextSize = 15

local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -8, 0, 8)
close.Size = UDim2.fromOffset(28, 28)
close.BackgroundColor3 = Color3.fromRGB(200, 50, 60)
close.Font = Enum.Font.GothamBlack
close.TextScaled = true
close.TextColor3 = Color3.new(1, 1, 1)
close.Text = "X"
close.Parent = card
Instance.new("UICorner", close).CornerRadius = UDim.new(0.5, 0)

---------------------------------------------------------------- göstər / gizlət
local token = 0
local function hide()
	token += 1
	local my = token
	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = HIDDEN }):Play()
	task.delay(0.32, function()
		if token == my then card.Visible = false end
	end)
end
close.Activated:Connect(hide)
-- one card at a time: the guide starts talking = the mentor steps back
player:GetAttributeChangedSignal("GuideBusy"):Connect(function()
	if player:GetAttribute("GuideBusy") and card.Visible then hide() end
end)

local function show(tip)
	local m = M.Mentors[tip.by] or M.Mentors.Roshi
	token += 1
	local my = token
	icon.Text = m.icon
	stroke.Color = m.color
	nameLbl.Text = m.name
	nameLbl.TextColor3 = m.color
	lineLbl.Text = "\"" .. tip.line .. "\""
	tipLbl.Text = "💡 " .. tip.tip
	card.Position = HIDDEN
	card.Visible = true
	TweenService:Create(card, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = SHOWN }):Play()
	task.delay(M.ShowTime, function()
		if token == my then hide() end
	end)
end

---------------------------------------------------------------- vaxt
-- cutscene / dialoq / Scriptable kamera gedərkən göstərmə
local function busy(): boolean
	if player:GetAttribute("GuideBusy") then return true end -- GuideCoach / StarterTutorial is talking
	if player:GetAttribute("CutsceneWalk") == 0 or player:GetAttribute("LegendaryState") == "Intro" then return true end
	local story = playerGui:FindFirstChild("StoryDialog")
	if story and story:IsA("ScreenGui") and story.Enabled then return true end
	local cam = workspace.CurrentCamera
	return cam ~= nil and cam.CameraType == Enum.CameraType.Scriptable
end

local function waitFree()
	while busy() do task.wait(2) end
end

local rng = Random.new()
local lastIndex = 0
local function pickTip()
	local power = tonumber(player:GetAttribute("PowerLevel")) or 0
	local pool = {}
	for i, t in ipairs(M.Tips) do
		if i ~= lastIndex and M.Allowed(t.need, power) then table.insert(pool, i) end
	end
	if #pool == 0 then return M.Tips[1] end
	lastIndex = pool[rng:NextInteger(1, #pool)]
	return M.Tips[lastIndex]
end

-- admin / test: _G yox, atribut ilə (AdminButton "Mentor tip now")
player:GetAttributeChangedSignal("MentorTipTest"):Connect(function()
	if player:GetAttribute("MentorTipTest") then
		player:SetAttribute("MentorTipTest", nil)
		show(pickTip())
	end
end)

task.spawn(function()
	task.wait(M.FirstDelay)
	waitFree()
	if VisualSettings.Get("MentorTips") then
		show(M.Greetings[rng:NextInteger(1, #M.Greetings)])
	end
	while true do
		task.wait(M.Every)
		waitFree()
		if VisualSettings.Get("MentorTips") then show(pickTip()) end
	end
end)
