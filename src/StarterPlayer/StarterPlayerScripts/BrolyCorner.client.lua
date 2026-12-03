-- LocalScript: StarterPlayerScripts/BrolyCorner (yalnız client, dekor + UI)
-- 1) Arena girişinə görə sağ alt küncdə Broly (LegendaryBossRig) durur; üstündə countdown (workspace.NextBossAt).
-- 2) Ekranın sağ alt küncündə Broly's Wrath HUD-u (oyunçu atributu WrathUntil, os.time ilə).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LegendaryBossRig"))

local player = Players.LocalPlayer
local CORNER_OFFSET = 40 -- arena mərkəzindən sağa və girişə doğru (studs)
local GREEN = Color3.fromRGB(80, 255, 110)

local function fmt(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%02d:%02d", sec // 60, sec % 60)
end

---------------------------------------------------------------- Broly (sağ alt künc)
task.spawn(function()
	local arena = workspace:WaitForChild("LegendaryArena")
	local origin = arena:WaitForChild("Origin") :: BasePart
	local entry = arena:WaitForChild("Entry") :: BasePart
	local o = origin.Position
	local look = CFrame.lookAt(entry.Position, Vector3.new(o.X, entry.Position.Y, o.Z))
	local c = o + look.RightVector * CORNER_OFFSET - look.LookVector * CORNER_OFFSET
	local corner = Vector3.new(c.X, o.Y, c.Z)

	local model = Instance.new("Model")
	model.Name = "BrolyCorner"
	model.Parent = nil -- yalnız Broly's Wrath aktiv olanda görünür
	local rig = Rig.new(model, CFrame.lookAt(corner, Vector3.new(o.X, corner.Y, o.Z)), { name = "BrolyCorner" })
	rig:SetState({ s = 1, b = 1, hair = 1, eyeOpen = 1, eyeGlow = 0, mouth = 0, aura = 0 })
	rig:Update()

	-- countdown etiketi (görünməz part + BillboardGui)
	local headPos = rig:BoneCFrame("Head").Position
	local tag = Instance.new("Part")
	tag.Name = "CountdownAnchor"
	tag.Size = Vector3.new(1, 1, 1)
	tag.Transparency = 1
	tag.Anchored = true
	tag.CanCollide = false
	tag.CanQuery = false
	tag.CanTouch = false
	tag.CFrame = CFrame.new(headPos + Vector3.new(0, 2.5, 0))
	tag.Parent = model

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 46)
	bb.AlwaysOnTop = true
	bb.Adornee = tag
	bb.Parent = tag
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundColor3 = Color3.fromRGB(10, 20, 12)
	text.BackgroundTransparency = 0.25
	text.TextColor3 = GREEN
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Parent = bb
	local corner8 = Instance.new("UICorner")
	corner8.CornerRadius = UDim.new(0, 10)
	corner8.Parent = text

	while true do
		local left = (tonumber(player:GetAttribute("WrathUntil")) or 0) - os.time()
		if left > 0 then
			model.Parent = workspace
			text.Text = "BROLY'S WRATH  " .. fmt(left)
		else
			model.Parent = nil -- müddət bitdi: Broly yox olur
		end
		task.wait(0.5)
	end
end)

---------------------------------------------------------------- Broly's Wrath HUD (sağ alt künc)
task.spawn(function()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BrolyWrathHUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(1, 1)
	label.Position = UDim2.new(1, -16, 1, -150)
	label.Size = UDim2.fromOffset(260, 40)
	label.BackgroundColor3 = Color3.fromRGB(10, 20, 12)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = GREEN
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.Visible = false
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label

	while true do
		local untilT = tonumber(player:GetAttribute("WrathUntil")) or 0
		local left = untilT - os.time()
		if left > 0 then
			label.Visible = true
			label.Text = "Broly's Wrath 2x  " .. fmt(left)
		else
			label.Visible = false
		end
		task.wait(0.5)
	end
end)
