-- LocalScript: StarterPlayerScripts/StoryDialog
-- Hekaye dialoqu: ekranın aşağısında böyük mətn paneli, hərf-hərf yazılır.
-- Server: ReplicatedStorage.Remotes.StoryDialog:FireClient(player, speaker, lines)
-- Davam etmək: klik / Space / Enter (və ya 10 saniyə sonra avtomatik).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local event = remotes:FindFirstChild("StoryDialog")
if not event then
	event = Instance.new("RemoteEvent")
	event.Name = "StoryDialog"
	event.Parent = remotes
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(255, 200, 60)
local TYPE_DELAY = 0.03
local AUTO_NEXT = 10

local gui = Instance.new("ScreenGui")
gui.Name = "StoryDialog"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.Enabled = false
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -40)
panel.Size = UDim2.new(0.8, 0, 0, 190)
panel.BackgroundColor3 = Color3.fromRGB(12, 10, 22)
panel.BackgroundTransparency = 0.12
panel.BorderSizePixel = 0
panel.Parent = gui

local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(1000, 230)
sizeLimit.MinSize = Vector2.new(320, 150)
sizeLimit.Parent = panel

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = GOLD
stroke.Thickness = 3
stroke.Parent = panel

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 24)
padding.PaddingRight = UDim.new(0, 24)
padding.PaddingTop = UDim.new(0, 14)
padding.PaddingBottom = UDim.new(0, 14)
padding.Parent = panel

local speakerLabel = Instance.new("TextLabel")
speakerLabel.Name = "Speaker"
speakerLabel.BackgroundTransparency = 1
speakerLabel.Size = UDim2.new(1, 0, 0, 36)
speakerLabel.Font = Enum.Font.FredokaOne
speakerLabel.TextScaled = true
speakerLabel.TextXAlignment = Enum.TextXAlignment.Left
speakerLabel.TextColor3 = GOLD
speakerLabel.Text = ""
speakerLabel.Parent = panel

local textLabel = Instance.new("TextLabel")
textLabel.Name = "Body"
textLabel.BackgroundTransparency = 1
textLabel.Position = UDim2.new(0, 0, 0, 44)
textLabel.Size = UDim2.new(1, 0, 1, -70)
textLabel.Font = Enum.Font.GothamBold
textLabel.TextSize = 26
textLabel.TextWrapped = true
textLabel.TextXAlignment = Enum.TextXAlignment.Left
textLabel.TextYAlignment = Enum.TextYAlignment.Top
textLabel.TextColor3 = Color3.new(1, 1, 1)
textLabel.Text = ""
textLabel.Parent = panel

local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.BackgroundTransparency = 1
hint.AnchorPoint = Vector2.new(1, 1)
hint.Position = UDim2.new(1, 0, 1, 0)
hint.Size = UDim2.new(0, 220, 0, 22)
hint.Font = Enum.Font.GothamBold
hint.TextSize = 16
hint.TextXAlignment = Enum.TextXAlignment.Right
hint.TextColor3 = Color3.fromRGB(190, 190, 200)
hint.Text = "Click or press Space ▶"
hint.Parent = panel

-- Növbəti mesaja keçid siqnalı
local advance = nil
local function requestAdvance()
	if advance then advance() end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not gui.Enabled then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return then
		requestAdvance()
	end
end)

-- Hərfləri yavaş-yavaş yaz; yazılma bitəndə və ya klik olanda true qaytar (skip)
local function typeText(text: string)
	textLabel.Text = ""
	local skipped = false
	advance = function() skipped = true end -- yazılma zamanı klik: bütün mətni bir dəfəyə göstər
	for i = 1, #text do
		if skipped then break end
		textLabel.Text = string.sub(text, 1, i)
		task.wait(TYPE_DELAY)
	end
	textLabel.Text = text
	advance = nil
end

-- Mesajı bitməyənə qədər göstər; klik/Space ilə növbəti, ya da AUTO_NEXT saniyə sonra
local function waitForAdvance(timeout: number)
	local signal = false
	advance = function() signal = true end
	local start = os.clock()
	while not signal and os.clock() - start < timeout do
		task.wait(0.05)
	end
	advance = nil
end

local running = false
event.OnClientEvent:Connect(function(speaker: string, lines: { string })
	if running then return end
	running = true
	gui.Enabled = true
	speakerLabel.Text = speaker
	for _, line in ipairs(lines) do
		typeText(line)
		waitForAdvance(AUTO_NEXT)
	end
	gui.Enabled = false
	running = false
end)
