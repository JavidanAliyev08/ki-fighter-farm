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

---------------------------------------------------------------- refleks düymələri (kompüter)
-- Düşmənə yaxın olanda ekranın təsadüfi yerində kiçilən halqalı düymə çıxır; vaxtında kliklənsə server "Reflex" = güclü zərbə.
local reflexLayer = Instance.new("Frame")
reflexLayer.BackgroundTransparency = 1
reflexLayer.Size = UDim2.fromScale(1, 1)
reflexLayer.Parent = gui
local reflexLive = 0
local reflexFinish = {} -- [button] = finish()
local nextReflex = 0
local reflexRng = Random.new()

local function popText(pos: UDim2, txt: string, color: Color3)
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = pos
	t.Size = UDim2.fromOffset(160, 40)
	t.BackgroundTransparency = 1
	t.Font = FONT
	t.TextScaled = true
	t.Text = txt
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.3
	t.Parent = reflexLayer
	TweenService:Create(t, TweenInfo.new(0.6), { Position = pos - UDim2.fromOffset(0, 50), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(t, 0.65)
end

local function spawnReflex()
	local size = 74
	local pos = UDim2.fromScale(reflexRng:NextNumber(0.2, 0.8), reflexRng:NextNumber(0.28, 0.72))
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = Color3.fromRGB(150, 60, 210)
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = "👊"
	b.AutoButtonColor = false
	b.Parent = reflexLayer
	Instance.new("UICorner", b).CornerRadius = UDim.new(0.5, 0)
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(255, 220, 120); st.Thickness = 3; st.Parent = b
	-- vaxt halqası: kiçilir, düymənin ölçüsünə çatanda düymə yox olur
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(2.2, 2.2)
	ring.BackgroundTransparency = 1
	ring.Parent = b
	Instance.new("UICorner", ring).CornerRadius = UDim.new(0.5, 0)
	local rs = Instance.new("UIStroke"); rs.Color = Color3.fromRGB(255, 240, 200); rs.Thickness = 3; rs.Parent = ring
	local life = E.reflexLife or 1.3
	TweenService:Create(ring, TweenInfo.new(life, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()
	b.Size = UDim2.fromOffset(10, 10)
	TweenService:Create(b, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(size, size) }):Play()
	reflexLive += 1
	local done = false
	local finish
	finish = function()
		if done then return end
		done = true
		reflexLive -= 1
		reflexFinish[b] = nil
		b:Destroy()
	end
	reflexFinish[b] = finish
	b.Activated:Connect(function()
		if done then return end
		finish()
		punchUntil = os.clock() + 0.25
		remote:FireServer("Reflex")
		popText(pos, ("x%d!"):format(E.reflexMult or 4), Color3.fromRGB(255, 220, 90))
	end)
	task.delay(life, function()
		if not done then
			finish()
			popText(pos, "Miss", Color3.fromRGB(200, 200, 210))
		end
	end)
end

local function clearReflex()
	for _, f in pairs(reflexFinish) do f() end
end

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	local on = active() and not UserInputService.TouchEnabled and nearEnemy()
		and player:GetAttribute("LegendaryState") == nil and player:GetAttribute("BlackGokuState") == nil
	if not on then
		if reflexLive > 0 and not active() then clearReflex() end
		nextReflex = math.max(nextReflex, t + 0.4)
		return
	end
	if t >= nextReflex and reflexLive < (E.reflexMax or 3) then
		nextReflex = t + reflexRng:NextNumber(E.reflexEveryMin or 0.7, E.reflexEveryMax or 1.5)
		spawnReflex()
	end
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
