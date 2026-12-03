-- LocalScript: StarterPlayer/StarterPlayerScripts/InvasionUI
-- Frieza Force Invasion client (Invasion.server.lua): yuxarıda HUD (əsgər sayı / Frieza HP / vaxt),
-- Frieza Force yaxınlığında klik (telefon: 👊) = zərbə ("Hit"), "Blast" = bənövşəyi Ki şüası, "Hit" = zərbə parıltısı.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local E = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventConfig")).Invasion
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Invasion") :: RemoteEvent
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local PURPLE = Color3.fromRGB(200, 120, 255)

local gui = Instance.new("ScreenGui")
gui.Name = "InvasionUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 13
gui.Parent = player:WaitForChild("PlayerGui")

local hud = Instance.new("TextLabel")
hud.AnchorPoint = Vector2.new(0.5, 0)
hud.Position = UDim2.new(0.5, 0, 0, 120) -- BlessingUI zolağının (y 60, h 52) altında
hud.Size = UDim2.fromOffset(440, 30)
hud.BackgroundColor3 = Color3.fromRGB(30, 14, 44)
hud.BackgroundTransparency = 0.2
hud.Font = FONT
hud.TextScaled = true
hud.TextColor3 = PURPLE
hud.Visible = false
hud.Parent = gui
Instance.new("UICorner", hud).CornerRadius = UDim.new(0, 10)

local punchBtn = Instance.new("TextButton")
punchBtn.AnchorPoint = Vector2.new(1, 1)
punchBtn.Position = UDim2.new(1, -240, 1, -122)
punchBtn.Size = UDim2.fromOffset(80, 80)
punchBtn.BackgroundColor3 = Color3.fromRGB(150, 60, 210)
punchBtn.Font = FONT
punchBtn.TextScaled = true
punchBtn.TextColor3 = Color3.new(1, 1, 1)
punchBtn.Text = "👊"
punchBtn.Visible = false
punchBtn.Parent = gui
Instance.new("UICorner", punchBtn).CornerRadius = UDim.new(0.5, 0)

local function active(): boolean
	local s = workspace:GetAttribute("INV_State")
	return s == "Soldiers" or s == "Frieza"
end

-- yaxında Frieza Force varmı
local function nearEnemy(): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local f = workspace:FindFirstChild("FriezaForce")
	if not root or not f then return false end
	for _, m in ipairs(f:GetChildren()) do
		local r = m:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - root.Position).Magnitude <= E.hitRange + 8 then return true end
	end
	return false
end

local last, punchUntil = 0, 0
local function punch()
	if not active() or not nearEnemy() then return end
	local t = os.clock()
	if t - last < E.hitCooldown then return end
	last = t
	punchUntil = t + 0.2
	remote:FireServer("Hit")
end
punchBtn.Activated:Connect(punch)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and player:GetAttribute("ToP") ~= "Fight" then punch() end
end)

RunService.Stepped:Connect(function()
	local char = player.Character
	local m = char and (char:FindFirstChild("RightShoulder", true) or char:FindFirstChild("Right Shoulder", true))
	if not (m and m:IsA("Motor6D")) then return end
	if os.clock() < punchUntil then
		m.Transform = CFrame.Angles(math.rad(95), 0, 0)
		m:SetAttribute("InvPunch", true)
	elseif m:GetAttribute("InvPunch") then
		m.Transform = CFrame.new()
		m:SetAttribute("InvPunch", nil)
	end
end)

---------------------------------------------------------------- görüntü
local function neon(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	if shape then p.Shape = shape end
	p.Parent = workspace
	return p
end

remote.OnClientEvent:Connect(function(kind, a, b)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if kind == "Blast" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		if root and (root.Position - a).Magnitude > 300 then return end
		local orb = neon(Vector3.new(1.6, 1.6, 1.6), CFrame.new(a), PURPLE, Enum.PartType.Ball)
		TweenService:Create(orb, TweenInfo.new(0.35, Enum.EasingStyle.Linear), { CFrame = CFrame.new(b) }):Play()
		task.delay(0.35, function()
			orb:Destroy()
			local boom = neon(Vector3.new(2, 2, 2), CFrame.new(b), Color3.fromRGB(255, 160, 255), Enum.PartType.Ball)
			boom.Transparency = 0.2
			TweenService:Create(boom, TweenInfo.new(0.3), { Size = Vector3.new(7, 7, 7), Transparency = 1 }):Play()
			Debris:AddItem(boom, 0.35)
		end)
	elseif kind == "Hit" and typeof(a) == "Vector3" then
		if root and (root.Position - a).Magnitude > 200 then return end
		local p = neon(Vector3.new(2, 2, 2), CFrame.new(a), Color3.fromRGB(255, 240, 200), Enum.PartType.Ball)
		p.Transparency = 0.2
		TweenService:Create(p, TweenInfo.new(0.25), { Size = Vector3.new(6, 6, 6), Transparency = 1 }):Play()
		Debris:AddItem(p, 0.3)
	end
end)

RunService.RenderStepped:Connect(function()
	local on = active()
	-- boss döyüşündə (Broly / Goku Black HP barı) yazı göstərilmir
	if player:GetAttribute("LegendaryState") ~= nil or player:GetAttribute("BlackGokuState") ~= nil then on = false end
	hud.Visible = on
	punchBtn.Visible = on and UserInputService.TouchEnabled and nearEnemy()
	if on then
		local left = math.max(0, (tonumber(workspace:GetAttribute("INV_At")) or 0) - workspace:GetServerTimeNow())
		if workspace:GetAttribute("INV_State") == "Frieza" then
			local hp, mx = tonumber(workspace:GetAttribute("INV_HP")) or 0, math.max(1, tonumber(workspace:GetAttribute("INV_Max")) or 1)
			hud.Text = ("👑 GOLDEN FRIEZA  %d%%  •  %d:%02d  •  Plaza"):format(math.ceil(hp / mx * 100), left // 60, math.floor(left % 60))
			hud.TextColor3 = Color3.fromRGB(255, 215, 90)
		else
			hud.Text = ("🛸 FRIEZA FORCE INVASION  •  %d soldiers  •  %d:%02d  •  Plaza"):format(tonumber(workspace:GetAttribute("INV_Left")) or 0, left // 60, math.floor(left % 60))
			hud.TextColor3 = PURPLE
		end
	end
end)
