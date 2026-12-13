-- LocalScript: StarterPlayer/StarterPlayerScripts/Scouter
-- Scouter (Vegeta / Raditz): T (telefon: SCOUTER düyməsi) = baxdığın oyunçunun güc səviyyəsini ölç.
-- Hədəf: siçanın altındakı oyunçu -> kameranın önündəki ən yaxın oyunçu -> özün.
-- Güc = server atributu Player.PowerLevel (GameServer, pad komandasının gücü, 5 saniyədən bir).
-- Hədəf səndən çox güclüdürsə (EXPLODE_RATIO dəfə və 9000-dən çox) Scouter partlayır: çat, qırmızı parıltı, silkələnmə, təmir gözləməsi.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local player = Players.LocalPlayer
local KEY = Enum.KeyCode.T
local RANGE = 250
local SCAN_TIME = 1.4
local COOLDOWN = 2
local EXPLODE_RATIO = 10
local REPAIR_TIME = 8
local GREEN = Color3.fromRGB(80, 255, 120)
local RED = Color3.fromRGB(255, 60, 60)

local busyUntil = 0
local brokenUntil = 0

---------------------------------------------------------------- UI (sağ yuxarıda yaşıl şüşə)
local gui = Instance.new("ScreenGui")
gui.Name = "ScouterUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 25
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local lens = Instance.new("Frame")
lens.Name = "Lens"
-- sol tərəfdə Admin düyməsi ilə Menu arasında (sağda Contract / Events paneli var)
local LENS_POS = UDim2.new(0, 24, 0, 292)
lens.AnchorPoint = Vector2.new(0, 0)
lens.Position = LENS_POS
lens.Size = UDim2.fromOffset(340, 190)
lens.BackgroundColor3 = Color3.fromRGB(40, 200, 80)
lens.BackgroundTransparency = 0.55
lens.ClipsDescendants = true
lens.Parent = gui
Instance.new("UICorner", lens).CornerRadius = UDim.new(0, 18)
local lensStroke = Instance.new("UIStroke")
lensStroke.Color = GREEN
lensStroke.Thickness = 3
lensStroke.Parent = lens

-- tarama xətləri
for i = 0, 18 do
	local l = Instance.new("Frame")
	l.BorderSizePixel = 0
	l.BackgroundColor3 = GREEN
	l.BackgroundTransparency = 0.85
	l.Size = UDim2.new(1, 0, 0, 1)
	l.Position = UDim2.new(0, 0, i / 18, 0)
	l.Parent = lens
end
local sweep = Instance.new("Frame")
sweep.BorderSizePixel = 0
sweep.BackgroundColor3 = GREEN
sweep.BackgroundTransparency = 0.5
sweep.Size = UDim2.new(1, 0, 0, 3)
sweep.Parent = lens

local function text(name: string, pos: UDim2, size: UDim2, font: Enum.Font): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.Font = font
	t.TextScaled = true
	t.TextColor3 = GREEN
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = ""
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(0, 40, 10)
	s.Thickness = 1.5
	s.Parent = t
	t.Parent = lens
	return t
end
local nameLbl = text("Target", UDim2.new(0, 16, 0, 12), UDim2.new(1, -32, 0, 26), Enum.Font.Code)
local capLbl = text("Caption", UDim2.new(0, 16, 0, 44), UDim2.new(1, -32, 0, 20), Enum.Font.Code)
local numLbl = text("Number", UDim2.new(0, 16, 0, 68), UDim2.new(1, -32, 0, 64), Enum.Font.Code)
local subLbl = text("Sub", UDim2.new(0, 16, 0, 140), UDim2.new(1, -32, 0, 34), Enum.Font.Code)
subLbl.TextWrapped = true

-- partlayış çatları
local cracks = {}
for i = 1, 7 do
	local c = Instance.new("Frame")
	c.BorderSizePixel = 0
	c.BackgroundColor3 = Color3.new(1, 1, 1)
	c.AnchorPoint = Vector2.new(0, 0.5)
	c.Position = UDim2.fromScale(0.55, 0.45)
	c.Size = UDim2.new(0, 60 + i * 22, 0, 3)
	c.Rotation = i * 51 + 13
	c.Visible = false
	c.ZIndex = 5
	c.Parent = lens
	cracks[i] = c
end
local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = RED
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 4
flash.Parent = lens

-- hədəfin başı üstündə künc mötərizələri
local marker = Instance.new("BillboardGui")
marker.Name = "ScouterLock"
marker.Size = UDim2.fromOffset(120, 120)
marker.AlwaysOnTop = true
marker.LightInfluence = 0
marker.Enabled = false
marker.Parent = gui
for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
	for _, horiz in ipairs({ true, false }) do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = GREEN
		f.AnchorPoint = Vector2.new(c[1], c[2])
		f.Position = UDim2.fromScale(c[1], c[2])
		f.Size = horiz and UDim2.fromOffset(26, 4) or UDim2.fromOffset(4, 26)
		f.Parent = marker
	end
end

---------------------------------------------------------------- hədəf
local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function pickTarget(): Player
	local myRoot = rootOf(player)
	-- 1) siçanın altındakı personaj
	local mouse = player:GetMouse()
	local hit = mouse.Target
	if hit then
		local model = hit:FindFirstAncestorOfClass("Model")
		local p = model and Players:GetPlayerFromCharacter(model)
		if p and p ~= player then return p end
	end
	-- 2) kameranın önündəki ən yaxın oyunçu
	local cam = workspace.CurrentCamera
	local best, bestScore = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p ~= player and rootOf(p)
		if r and myRoot then
			local d = (r.Position - myRoot.Position).Magnitude
			local dir = (r.Position - cam.CFrame.Position).Unit
			local dot = dir:Dot(cam.CFrame.LookVector)
			if d <= RANGE and dot > 0.75 then
				local score = d * (2 - dot)
				if score < bestScore then best, bestScore = p, score end
			end
		end
	end
	return best or player
end

---------------------------------------------------------------- ölçmə
local function fmt(n: number): string
	return Config.FormatNumber(math.floor(n))
end

local function reset()
	for _, c in ipairs(cracks) do c.Visible = false end
	flash.BackgroundTransparency = 1
	lens.BackgroundColor3 = Color3.fromRGB(40, 200, 80)
	lensStroke.Color = GREEN
	for _, t in ipairs({ nameLbl, capLbl, numLbl, subLbl }) do t.TextColor3 = GREEN end
	lens.Position = LENS_POS
end

local function shakeCam(t: number, power: number)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = os.clock() - t0
		if k > t then conn:Disconnect() return end
		local a = power * (1 - k / t)
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
	end)
end

local function explode(target: Player)
	brokenUntil = os.clock() + REPAIR_TIME
	lens.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
	lensStroke.Color = RED
	for _, t in ipairs({ nameLbl, capLbl, numLbl, subLbl }) do t.TextColor3 = RED end
	numLbl.Text = "IT'S OVER 9000!!!"
	subLbl.Text = "Scouter overloaded by " .. target.DisplayName .. "'s power!"
	flash.BackgroundTransparency = 0.1
	TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 0.7 }):Play()
	for i, c in ipairs(cracks) do
		task.delay(i * 0.03, function() c.Visible = true end)
	end
	shakeCam(0.6, 1.4)
	-- şüşə titrəyir
	task.spawn(function()
		for _ = 1, 12 do
			lens.Position = LENS_POS + UDim2.fromOffset(math.random(-8, 8), math.random(-6, 6))
			task.wait(0.03)
		end
		lens.Position = LENS_POS
	end)
end

local scanTok = 0
local function scan()
	local now = os.clock()
	-- Upgrades > Scouter alınmayıbsa (server attr HasScouter) yalnız xəbərdarlıq
	if not player:GetAttribute("HasScouter") then
		gui.Enabled = true
		reset()
		nameLbl.Text = "NO SCOUTER"
		capLbl.Text = ""
		numLbl.Text = "LOCKED"
		subLbl.Text = "Buy it in ⬆ Upgrades, then press T"
		marker.Enabled = false
		scanTok += 1
		local my = scanTok
		task.delay(2, function() if scanTok == my then gui.Enabled = false end end)
		return
	end
	if now < brokenUntil then
		gui.Enabled = true
		reset()
		nameLbl.Text = "SCOUTER BROKEN"
		capLbl.Text = ""
		numLbl.Text = "REPAIRING..."
		subLbl.Text = ("Ready in %ds"):format(math.ceil(brokenUntil - now))
		scanTok += 1
		local my = scanTok
		task.delay(1.5, function() if scanTok == my then gui.Enabled = false end end)
		return
	end
	if now < busyUntil then return end
	busyUntil = now + COOLDOWN
	scanTok += 1
	local my = scanTok
	local target = pickTarget()
	local power = tonumber(target:GetAttribute("PowerLevel")) or 0
	local mine = tonumber(player:GetAttribute("PowerLevel")) or 0
	local boom = target ~= player and power > 9000 and power >= math.max(1, mine) * EXPLODE_RATIO
	-- admin testi (AdminButton "Scouter boom test"): özünü ölçəndə də partlayır, bir dəfəlik
	if player:GetAttribute("ScouterTestBoom") then
		player:SetAttribute("ScouterTestBoom", nil)
		boom = true
		power = math.max(power, 9001) * 50
	end

	reset()
	gui.Enabled = true
	nameLbl.Text = "TARGET: " .. (target == player and "YOU" or target.DisplayName)
	capLbl.Text = "POWER LEVEL"
	subLbl.Text = "Scanning..."
	local head = target.Character and target.Character:FindFirstChild("Head")
	marker.Adornee = head
	marker.Enabled = head ~= nil

	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if scanTok ~= my then conn:Disconnect() return end
		local k = math.clamp((os.clock() - t0) / SCAN_TIME, 0, 1)
		sweep.Position = UDim2.new(0, 0, (os.clock() * 1.3) % 1, 0)
		-- partlayacaqsa rəqəm sürətlə hədsiz böyüyür
		local shown = boom and power * (k ^ 3) * (1 + k * 3) or power * (1 - (1 - k) ^ 3)
		numLbl.Text = fmt(shown + (k < 1 and math.random(0, 9) or 0))
		if k >= 1 then
			conn:Disconnect()
			if boom then
				explode(target)
			else
				numLbl.Text = fmt(power)
				if target == player then
					subLbl.Text = power > 9000 and "Your power is over 9000!" or "Keep training!"
				elseif power > mine then
					subLbl.Text = ("%.1fx stronger than you"):format(power / math.max(1, mine))
				else
					subLbl.Text = "Weaker than you"
				end
			end
			task.delay(boom and 3 or 2.5, function()
				if scanTok == my then
					gui.Enabled = false
					marker.Enabled = false
				end
			end)
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == KEY then scan() end
end)

-- düymə: ✨ Extras sırasında (ExtrasUI "ExtrasTray"), yalnız Scouter alınıbsa
task.spawn(function()
	local ui = player:WaitForChild("PlayerGui"):WaitForChild("ExtrasUI", 30)
	local tray = ui and ui:WaitForChild("ExtrasTray", 10)
	if not tray then return end
	local b = Instance.new("TextButton")
	b.Name = "ScouterButton"
	b.LayoutOrder = 4
	b.Size = UDim2.fromOffset(60, 60)
	b.BackgroundColor3 = Color3.fromRGB(30, 90, 50)
	b.Text = ""
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 14)
	do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(20, 18, 30); s.Thickness = 2.5; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = b end
	for _, t in ipairs({ { "🥽", UDim2.new(1, -8, 0, 34), UDim2.fromOffset(4, 4), Color3.new(1, 1, 1) },
		{ UserInputService.KeyboardEnabled and "Scouter [T]" or "Scouter", UDim2.new(1, -6, 0, 16), UDim2.new(0, 3, 1, -19), GREEN } }) do
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text, l.Size, l.Position, l.TextColor3 = t[1], t[2], t[3], t[4]
		local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.Parent = l
		l.Parent = b
	end
	local function vis() b.Visible = player:GetAttribute("HasScouter") == true end
	vis()
	player:GetAttributeChangedSignal("HasScouter"):Connect(vis)
	b.Parent = tray
	b.Activated:Connect(scan)
end)
