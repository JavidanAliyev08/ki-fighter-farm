-- LocalScript: StarterPlayer/StarterPlayerScripts/ToP
-- Tournament of Power client (ToPServer.server.lua): döyüşdə (Player.ToP == "Fight") HUD + klik / PUNCH = zərbə.
-- "Knock" = serverdən gələn itələmə sürəti (öz personajına tətbiq), "Fx" = zərbə parıltısı, "End" = nəticə kartı.
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GameConfig"))
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ToPConfig"))
local GameAudio = require(ReplicatedStorage.Shared:WaitForChild("GameAudio"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ToP") :: RemoteEvent
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local VIOLET = Color3.fromRGB(190, 150, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "ToPUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 16
gui.Parent = player:WaitForChild("PlayerGui")

local hud = Instance.new("TextLabel")
hud.AnchorPoint = Vector2.new(0.5, 0)
hud.Position = UDim2.new(0.5, 0, 0, 80)
hud.Size = UDim2.fromOffset(520, 40)
hud.BackgroundColor3 = Color3.fromRGB(20, 14, 40)
hud.BackgroundTransparency = 0.2
hud.Font = FONT
hud.TextScaled = true
hud.TextColor3 = VIOLET
hud.Visible = false
hud.Parent = gui
Instance.new("UICorner", hud).CornerRadius = UDim.new(0, 12)
local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.new(0.5, 0, 0, 124)
hint.Size = UDim2.fromOffset(520, 22)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamBold
hint.TextScaled = true
hint.TextColor3 = Color3.fromRGB(230, 225, 255)
hint.Text = "Click to punch • Q to dash • knock everyone off the stage!"
hint.Visible = false
hint.Parent = gui

local punchBtn = Instance.new("TextButton")
punchBtn.AnchorPoint = Vector2.new(1, 1)
punchBtn.Position = UDim2.new(1, -150, 1, -122)
punchBtn.Size = UDim2.fromOffset(84, 84)
punchBtn.BackgroundColor3 = Color3.fromRGB(120, 60, 200)
punchBtn.Font = FONT
punchBtn.TextScaled = true
punchBtn.TextColor3 = Color3.new(1, 1, 1)
punchBtn.Text = "👊"
punchBtn.Visible = false
punchBtn.Parent = gui
Instance.new("UICorner", punchBtn).CornerRadius = UDim.new(0.5, 0)

local result = Instance.new("TextLabel")
result.AnchorPoint = Vector2.new(0.5, 0.5)
result.Position = UDim2.fromScale(0.5, 0.42)
result.Size = UDim2.fromOffset(560, 120)
result.BackgroundColor3 = Color3.fromRGB(20, 14, 40)
result.BackgroundTransparency = 0.1
result.Font = FONT
result.TextScaled = true
result.TextColor3 = Color3.new(1, 1, 1)
result.Visible = false
result.Parent = gui
Instance.new("UICorner", result).CornerRadius = UDim.new(0, 16)

local function inFight(): boolean
	return player:GetAttribute("ToP") == "Fight"
end

---------------------------------------------------------------- zərbə
local lastPunch = 0
local punchUntil = 0
local function punch()
	if not inFight() then return end
	local t = os.clock()
	if t - lastPunch < C.Hit.cooldown then return end
	lastPunch = t
	punchUntil = t + 0.22
	local cam = workspace.CurrentCamera
	remote:FireServer("Hit", cam.CFrame.LookVector)
end
punchBtn.Activated:Connect(punch)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then punch() end
end)

-- yumruq pozası (sağ çiyin irəli)
RunService.Stepped:Connect(function()
	local char = player.Character
	local m = char and (char:FindFirstChild("RightShoulder", true) or char:FindFirstChild("Right Shoulder", true))
	if not (m and m:IsA("Motor6D")) then return end
	if os.clock() < punchUntil then
		m.Transform = CFrame.Angles(math.rad(95), 0, 0)
		m:SetAttribute("ToPPunch", true)
	elseif m:GetAttribute("ToPPunch") then
		m.Transform = CFrame.new()
		m:SetAttribute("ToPPunch", nil)
	end
end)

---------------------------------------------------------------- server hadisələri
local function fx(pos: Vector3)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 240, 200)
	p.Size = Vector3.new(2, 2, 2)
	p.CFrame = CFrame.new(pos)
	p.Transparency = 0.2
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(0.25), { Size = Vector3.new(7, 7, 7), Transparency = 1 }):Play()
	Debris:AddItem(p, 0.3)
end

remote.OnClientEvent:Connect(function(kind, d)
	if kind == "Knock" and typeof(d) == "Vector3" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if root and hum then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			GameAudio.sfx("heavyPunch")
			root.AssemblyLinearVelocity = d
		end
	elseif kind == "Fx" and typeof(d) == "Vector3" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - d).Magnitude < 250 then fx(d) GameAudio.sfx("punch", { pos = d }) end
	elseif kind == "End" and type(d) == "table" then
		result.Text = d.won and ("🏆 SURVIVOR!\n+" .. GameConfig.FormatKi(tonumber(d.ki) or 0) .. " Ki  •  +" .. tostring(d.shards) .. " Trait Shards  •  " .. tostring(d.kos) .. " KOs")
			or ("Tournament over\n+" .. GameConfig.FormatKi(tonumber(d.ki) or 0) .. " Ki  •  " .. tostring(d.kos) .. " KOs")
		result.TextColor3 = d.won and Color3.fromRGB(255, 220, 90) or Color3.new(1, 1, 1)
		result.Visible = true
		GameAudio.sfx("gong")
		if d.won then GameAudio.sfx("crowd") GameAudio.sfx("victory") end
		task.delay(5, function() result.Visible = false end)
	end
end)

RunService.RenderStepped:Connect(function()
	local on = inFight()
	hud.Visible = on
	hint.Visible = on
	punchBtn.Visible = on and UserInputService.TouchEnabled
	if on then
		local left = math.max(0, (tonumber(workspace:GetAttribute("ToP_Ends")) or 0) - workspace:GetServerTimeNow())
		hud.Text = ("⚔ TOURNAMENT OF POWER  •  %d left  •  %d:%02d"):format(tonumber(workspace:GetAttribute("ToP_Alive")) or 0, left // 60, math.floor(left % 60))
	end
end)
