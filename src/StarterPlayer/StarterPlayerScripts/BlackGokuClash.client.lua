-- LocalScript: StarterPlayer/StarterPlayerScripts/BlackGokuClash (yalnız client)
-- Goku Black "Clash" (boğma) səhnəsi: Black oyunçunu boğazından tutub qaldırır.
--   * tutulan oyunçu: sinematik kamera (yan plan, yavaş yaxınlaşma, titrəmə), qara-bənövşəyi vinyet + letterbox,
--     aşağıda bar: SOL = göy (biz), SAĞ = bənövşəyi (Goku Black). Klikləyirik (siçan / toxunma / gamepad) -> göy irəli itələyir,
--     Black geri basır. Toqquşma nöqtəsində qığılcımlar, hər klikdə bar sıçrayır. Göy dolarsa qurtuluruq, bənövşəyi dolarsa ölürük.
--   * digər oyunçular: yuxarıda "GOKU BLACK IS CHOKING <ad>!" + kiçik bar
--   * Black-in replikaları (Remotes.BlackGokuFX "ClashQuote") sinematik altyazı kimi
-- Server: Modules/BlackGokuFight (Anchor atributları ClashTarget / ClashV, klik: Remotes.BlackGokuClash "Click").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BlackGokuBossConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FX = Remotes:WaitForChild("BlackGokuFX") :: RemoteEvent
local ClickRemote = Remotes:WaitForChild("BlackGokuClash") :: RemoteEvent

local RGB = Color3.fromRGB
local BLUE, BLUE_L, BLUE_D = RGB(60, 150, 255), RGB(150, 225, 255), RGB(20, 60, 170)
local PURPLE, PURPLE_L, PURPLE_D = RGB(160, 60, 230), RGB(255, 110, 210), RGB(55, 12, 75)
local WHITE = Color3.new(1, 1, 1)

local function now(): number return workspace:GetServerTimeNow() end
local function clamp01(x: number): number return math.clamp(x, 0, 1) end

local function findAnchor(): BasePart?
	local a = workspace:FindFirstChild("BlackGokuArena")
	local b = a and a:FindFirstChild("BlackGokuBoss")
	local p = b and b:FindFirstChild("Anchor")
	return p and p:IsA("BasePart") and p or nil
end

---------------------------------------------------------------- UI köməkçiləri
local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in pairs(props) do (o :: any)[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(p: Instance, r: number) new("UICorner", { CornerRadius = UDim.new(0, r) }, p) end
local function grad(p: Instance, c0: Color3, c1: Color3, rot: number?): UIGradient
	return new("UIGradient", { Color = ColorSequence.new(c0, c1), Rotation = rot or 0 }, p)
end
local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Enum.Font.GothamBlack, TextColor3 = WHITE }, parent)
	for k, v in pairs(props) do (l :: any)[k] = v end
	new("UIStroke", { Thickness = 2, Color = RGB(8, 4, 14) }, l)
	return l
end

local gui = new("ScreenGui", { Name = "BlackGokuClash", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 70, Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

-- tutulan oyunçu üçün: vinyet (kənarlarda qara-bənövşəyi qaralma) + təhlükə qırmızısı + letterbox
local cine = new("Frame", { Name = "Cinematic", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, gui)
local vignette = {}
for i, spec in ipairs({
	{ UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 0), 90 },
	{ UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 0.68), -90 },
	{ UDim2.fromScale(0.28, 1), UDim2.fromScale(0, 0), 0 },
	{ UDim2.fromScale(0.28, 1), UDim2.fromScale(0.72, 0), 180 },
}) do
	local f = new("Frame", { Size = spec[1], Position = spec[2], BackgroundColor3 = PURPLE_D, BorderSizePixel = 0, ZIndex = 1 }, cine)
	new("UIGradient", { Rotation = spec[3], Transparency = NumberSequence.new(0.15, 1) }, f)
	vignette[i] = f
end
local danger = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RGB(120, 0, 30), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2 }, cine)
local topBar = new("Frame", { Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 3 }, cine)
local botBar = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0),
	BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 3 }, cine)
local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 30 }, gui)

-- Black-in replikası (sinematik altyazı)
-- boss barının altında (barın üstünə düşmür): y = 150px ofset, boss HUD ~120px-də bitir
local quoteHolder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromScale(0.7, 0.1),
	BackgroundTransparency = 1, ZIndex = 10 }, gui)
local quoteWho = text(quoteHolder, { Size = UDim2.fromScale(1, 0.32), Font = Enum.Font.Oswald, TextColor3 = PURPLE_L, Text = "GOKU BLACK", ZIndex = 10, TextTransparency = 1 })
local quoteTxt = text(quoteHolder, { Position = UDim2.fromScale(0, 0.36), Size = UDim2.fromScale(1, 0.64), Font = Enum.Font.Merriweather,
	TextColor3 = RGB(246, 238, 250), ZIndex = 10, TextTransparency = 1 })
new("UITextSizeConstraint", { MaxTextSize = 30 }, quoteTxt)
local quoteWhoStroke = quoteWho:FindFirstChildOfClass("UIStroke") :: UIStroke
local quoteStroke = quoteTxt:FindFirstChildOfClass("UIStroke") :: UIStroke

---------------------------------------------------------------- əsas bar (tutulan oyunçu)
local panel = new("Frame", { Name = "ClashPanel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.new(0.72, 0, 0, 150),
	BackgroundTransparency = 1, ZIndex = 12, Visible = false }, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(980, 150), MinSize = Vector2.new(360, 150) }, panel)
local panelScale = new("UIScale", {}, panel)

local title = text(panel, { Size = UDim2.new(1, 0, 0, 40), Text = "BREAK FREE!", ZIndex = 13 })
local titleGrad = grad(title, BLUE_L, WHITE, 90)
local leftName = text(panel, { Position = UDim2.new(0, 0, 0, 44), Size = UDim2.new(0.45, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = BLUE_L, Text = "YOU", ZIndex = 13 })
local rightName = text(panel, { Position = UDim2.new(0.55, 0, 0, 44), Size = UDim2.new(0.45, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = PURPLE_L, Text = "GOKU BLACK", ZIndex = 13 })

-- trek: qara əsas + parlaq çərçivə
local track = new("Frame", { Position = UDim2.new(0, 0, 0, 68), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = RGB(10, 6, 16), ClipsDescendants = true, ZIndex = 13 }, panel)
corner(track, 12)
local trackStroke = new("UIStroke", { Thickness = 3, Color = WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, track)
local strokeGrad = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, BLUE), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, PURPLE) }) }, trackStroke)

local blueFill = new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 14 }, track)
grad(blueFill, BLUE_D, BLUE_L)
local purpleFill = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = WHITE,
	BorderSizePixel = 0, ZIndex = 14 }, track)
grad(purpleFill, PURPLE_L, PURPLE_D)
-- axan enerji zolaqları (hər iki tərəfdə)
local function flowStripes(parent: Frame, dir: number): UIGradient
	local s = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 15 }, parent)
	local kp = {}
	for i = 0, 10 do
		table.insert(kp, NumberSequenceKeypoint.new(i / 10, i % 2 == 0 and 1 or 0.45))
	end
	local g = new("UIGradient", { Transparency = NumberSequence.new(kp), Rotation = dir > 0 and 0 or 180 }, s)
	return g
end
local blueFlow = flowStripes(blueFill, 1)
local purpleFlow = flowStripes(purpleFill, -1)
-- üst parıltı
local gloss = new("Frame", { Size = UDim2.new(1, 0, 0.45, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 16 }, track)
new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.2, 1) }, gloss)
-- mərkəz xətti (50%)
new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 16 }, track)

-- toqquşma nöqtəsi: ağ nüvə + parıltı + fırlanan almaz
local clashPoint = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 70, 0, 70),
	BackgroundTransparency = 1, ZIndex = 17 }, track.Parent)
local glow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 17 }, clashPoint)
corner(glow, 999)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 1) }) }, glow)
local core = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 8, 0, 52), BackgroundColor3 = WHITE,
	BorderSizePixel = 0, ZIndex = 19 }, clashPoint)
corner(core, 4)
local diamond = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 26, 0, 26), BackgroundColor3 = WHITE,
	BorderSizePixel = 0, Rotation = 45, ZIndex = 18 }, clashPoint)
new("UIStroke", { Thickness = 2, Color = PURPLE_L }, diamond)
local diamondGrad = grad(diamond, BLUE_L, PURPLE_L, 45)

local leftPct = text(panel, { Position = UDim2.new(0, 0, 0, 112), Size = UDim2.new(0.2, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = BLUE_L, Text = "50%", Font = Enum.Font.GothamBold, ZIndex = 13 })
local rightPct = text(panel, { Position = UDim2.new(0.8, 0, 0, 112), Size = UDim2.new(0.2, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = PURPLE_L, Text = "50%", Font = Enum.Font.GothamBold, ZIndex = 13 })
local clickTxt = text(panel, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.new(0.55, 0, 0, 26),
	Text = "CLICK!  CLICK!  CLICK!", TextColor3 = BLUE_L, ZIndex = 13 })
local clickScale = new("UIScale", {}, clickTxt)
-- vaxt zolağı
local timeBack = new("Frame", { Position = UDim2.new(0.2, 0, 1, -6), Size = UDim2.new(0.6, 0, 0, 4), BackgroundColor3 = RGB(30, 20, 40), BorderSizePixel = 0, ZIndex = 13 }, panel)
corner(timeBack, 2)
local timeFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 14 }, timeBack)
corner(timeFill, 2)
grad(timeFill, BLUE_L, PURPLE_L)

-- nəticə yazısı
local result = text(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.7, 0.12), Text = "",
	TextTransparency = 1, ZIndex = 31 })
local resultStroke = result:FindFirstChildOfClass("UIStroke") :: UIStroke
resultStroke.Thickness = 4
resultStroke.Transparency = 1
local resultScale = new("UIScale", {}, result)

---------------------------------------------------------------- kiçik bar (digər oyunçular)
local mini = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 252), Size = UDim2.new(0, 380, 0, 46), BackgroundTransparency = 1,
	Visible = false, ZIndex = 12 }, gui)
local miniTitle = text(mini, { Size = UDim2.new(1, 0, 0, 22), TextColor3 = PURPLE_L, Text = "", ZIndex = 12 })
local miniTrack = new("Frame", { Position = UDim2.new(0, 0, 0, 28), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = RGB(10, 6, 16), ClipsDescendants = true, ZIndex = 12 }, mini)
corner(miniTrack, 7)
new("UIStroke", { Thickness = 1.5, Color = PURPLE_L }, miniTrack)
local miniBlue = new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 13 }, miniTrack)
grad(miniBlue, BLUE_D, BLUE_L)
local miniPurple = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = WHITE,
	BorderSizePixel = 0, ZIndex = 13 }, miniTrack)
grad(miniPurple, PURPLE_L, PURPLE_D)

---------------------------------------------------------------- qığılcımlar (toqquşma nöqtəsindən)
local function sparks(count: number, color: Color3, dirSign: number)
	local x = clashPoint.Position
	for _ = 1, count do
		local s = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = x, Size = UDim2.new(0, math.random(4, 9), 0, math.random(3, 6)),
			BackgroundColor3 = math.random() < 0.35 and WHITE or color, BorderSizePixel = 0, ZIndex = 20, Rotation = math.random(0, 360) }, panel)
		corner(s, 3)
		local ang = math.rad(math.random(-70, 70)) + (dirSign < 0 and math.pi or 0)
		local dist = math.random(40, 110)
		local goal = UDim2.new(x.X.Scale, x.X.Offset + math.cos(ang) * dist, x.Y.Scale, x.Y.Offset + math.sin(ang) * dist * 0.8)
		TweenService:Create(s, TweenInfo.new(math.random(25, 45) / 100, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = goal, BackgroundTransparency = 1, Size = UDim2.new(0, 2, 0, 2) }):Play()
		Debris:AddItem(s, 0.5)
	end
end

local function showQuote(s: string)
	quoteTxt.Text = "“" .. s .. "”"
	quoteTxt.MaxVisibleGraphemes = 0
	local t0 = os.clock()
	quoteHolder:SetAttribute("T0", t0)
	quoteHolder:SetAttribute("Until", t0 + 2.6)
end

---------------------------------------------------------------- vəziyyət
local active = nil -- { uid, isMe, name, t0, duration, shownV, bump, lastSend, fov0, guis }

local function restoreCamera()
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end
	if active and active.fov0 then cam.FieldOfView = active.fov0 end
end

local function open(data)
	if active then return end
	local isMe = data.uid == player.UserId
	active = {
		uid = data.uid, isMe = isMe, name = tostring(data.name or "?"), t0 = data.t0 or now(), duration = data.duration or C.Clash.duration,
		shownV = C.Clash.start, bump = 0, lastSend = 0, fov0 = workspace.CurrentCamera.FieldOfView, guis = {},
	}
	gui.Enabled = true
	if isMe then
		-- başqa UI-ları gizlət (sinematik)
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
				g.Enabled = false
				table.insert(active.guis, g)
			end
		end
		cine.Visible = true
		panel.Visible = true
		mini.Visible = false
		leftName.Text = "YOU  •  " .. string.upper(player.DisplayName)
		local mobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		clickTxt.Text = mobile and "TAP!  TAP!  TAP!" or "CLICK!  CLICK!  CLICK!"
		TweenService:Create(topBar, TweenInfo.new(0.35), { Size = UDim2.fromScale(1, 0.09) }):Play()
		TweenService:Create(botBar, TweenInfo.new(0.35), { Size = UDim2.fromScale(1, 0.07) }):Play()
		panelScale.Scale = 0.4
		TweenService:Create(panelScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		flash.BackgroundColor3 = PURPLE_L
		flash.BackgroundTransparency = 0.35
		TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	else
		cine.Visible = false
		panel.Visible = false
		mini.Visible = true
		miniTitle.Text = "⚠ GOKU BLACK IS CHOKING " .. string.upper(active.name) .. "!"
	end
end

local function showResult(txt: string, color: Color3, strokeColor: Color3)
	result.Text = txt
	result.TextColor3 = color
	resultStroke.Color = strokeColor
	result.TextTransparency = 0
	resultStroke.Transparency = 0
	resultScale.Scale = 0.4
	TweenService:Create(resultScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.8, function()
		TweenService:Create(result, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		TweenService:Create(resultStroke, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	end)
end

local function close(state: string)
	local a = active
	if not a then return end
	active = nil
	if a.isMe then
		for _, g in ipairs(a.guis) do
			if g.Parent then g.Enabled = true end
		end
		restoreCamera()
		workspace.CurrentCamera.FieldOfView = a.fov0
		if state == "Escape" then
			flash.BackgroundColor3 = BLUE_L
			flash.BackgroundTransparency = 0.15
			TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
			showResult("YOU BROKE FREE!", BLUE_L, BLUE_D)
		elseif state == "Kill" then
			flash.BackgroundColor3 = RGB(80, 0, 20)
			flash.BackgroundTransparency = 0.05
			TweenService:Create(flash, TweenInfo.new(1.4), { BackgroundTransparency = 1 }):Play()
			showResult("WORTHLESS...", PURPLE_L, PURPLE_D)
		end
	else
		if state == "Escape" then
			showResult(string.upper(a.name) .. " BROKE FREE!", BLUE_L, BLUE_D)
		elseif state == "Kill" then
			showResult(string.upper(a.name) .. " WAS CHOKED...", PURPLE_L, PURPLE_D)
		end
	end
	cine.Visible = false
	panel.Visible = false
	mini.Visible = false
	topBar.Size = UDim2.fromScale(1, 0)
	botBar.Size = UDim2.fromScale(1, 0)
	danger.BackgroundTransparency = 1
	task.delay(2.6, function()
		if not active then gui.Enabled = false end
	end)
end

FX.OnClientEvent:Connect(function(kind: string, data)
	if kind == "Clash" and type(data) == "table" then
		local inFight = player:GetAttribute("BlackGokuState") == "Fight" or data.uid == player.UserId
		if data.state == "Start" then
			if inFight then open(data) end
		else
			close(data.state)
		end
	elseif kind == "ClashQuote" and active then
		showQuote(tostring(data))
	end
end)

---------------------------------------------------------------- klik
UserInputService.InputBegan:Connect(function(input)
	local a = active
	if not a or not a.isMe then return end
	local t = input.UserInputType
	local ok = t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonR2
	if not ok then return end
	local c = os.clock()
	if c - a.lastSend < 1 / 20 then return end
	a.lastSend = c
	ClickRemote:FireServer("Click")
	a.bump = math.min(0.12, a.bump + C.Clash.click * 0.9)
	panelScale.Scale = 1.05
	TweenService:Create(panelScale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	clickScale.Scale = 1.25
	TweenService:Create(clickScale, TweenInfo.new(0.15), { Scale = 1 }):Play()
	sparks(5, BLUE_L, -1)
	a.kick = 1
end)

---------------------------------------------------------------- hər kadr
local lastPurpleSpark = 0
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	-- replika (hərf-hərf)
	local qUntil = quoteHolder:GetAttribute("Until") or 0
	if t < qUntil + 0.5 then
		local q0 = quoteHolder:GetAttribute("T0") or t
		quoteTxt.MaxVisibleGraphemes = math.floor((t - q0) * 45)
		local fade = clamp01((t - qUntil) / 0.5)
		quoteTxt.TextTransparency, quoteWho.TextTransparency = fade, fade
		quoteStroke.Transparency, quoteWhoStroke.Transparency = 0.3 + 0.7 * fade, 0.3 + 0.7 * fade
	else
		quoteTxt.TextTransparency, quoteWho.TextTransparency = 1, 1
		quoteStroke.Transparency, quoteWhoStroke.Transparency = 1, 1
	end

	local a = active
	if not a then return end
	local anchor = findAnchor()
	if not anchor or anchor:GetAttribute("ClashTarget") ~= a.uid then
		-- server bitirib (hadisə gəlməsə də)
		if anchor == nil or (now() - a.t0 > 1 and anchor:GetAttribute("ClashTarget") == nil) then close("Cancel") end
		return
	end
	local v = anchor:GetAttribute("ClashV") or 0.5
	a.bump = math.max(0, a.bump - dt * 0.35)
	local target = clamp01(v + a.bump)
	a.shownV += (target - a.shownV) * (1 - math.exp(-18 * dt))
	local sv = a.shownV
	local danger01 = clamp01((0.5 - sv) / 0.5)

	if a.isMe then
		blueFill.Size = UDim2.fromScale(sv, 1)
		purpleFill.Size = UDim2.fromScale(1 - sv, 1)
		clashPoint.Position = UDim2.new(sv, 0, 0, 88)
		local pulse = 1 + math.sin(t * 22) * 0.12
		glow.Size = UDim2.fromScale(pulse, pulse)
		core.Size = UDim2.new(0, 8, 0, 48 + math.sin(t * 30) * 6)
		diamond.Rotation = 45 + t * 240
		diamondGrad.Rotation = t * 180
		blueFlow.Offset = Vector2.new((t * 1.6) % 2 - 1, 0)
		purpleFlow.Offset = Vector2.new(-((t * 1.6) % 2 - 1), 0)
		strokeGrad.Offset = Vector2.new(sv - 0.5, 0)
		leftPct.Text = ("%d%%"):format(math.floor(sv * 100 + 0.5))
		rightPct.Text = ("%d%%"):format(math.floor((1 - sv) * 100 + 0.5))
		titleGrad.Color = ColorSequence.new(danger01 > 0.4 and PURPLE_L or BLUE_L, WHITE)
		title.Text = danger01 > 0.6 and "HE'S CHOKING YOU — CLICK!!" or "BREAK FREE!"
		clickTxt.TextColor3 = BLUE_L:Lerp(RGB(255, 90, 120), danger01)
		clickTxt.Rotation = math.sin(t * 18) * 2 * (0.5 + danger01)
		local left = math.max(0, a.duration - (now() - a.t0))
		timeFill.Size = UDim2.fromScale(clamp01(left / a.duration), 1)
		-- titrəmə: təhlükə artdıqca güclü
		local amp = 2 + danger01 * 7 + (a.kick or 0) * 4
		a.kick = math.max(0, (a.kick or 0) - dt * 6)
		panel.Position = UDim2.new(0.5, math.noise(t * 30, 1) * amp, 1, -110 + math.noise(t * 30, 2) * amp)
		for _, f in ipairs(vignette) do
			f.BackgroundColor3 = PURPLE_D:Lerp(RGB(90, 0, 30), danger01)
		end
		danger.BackgroundTransparency = 1 - (0.08 + 0.3 * danger01 * (0.6 + 0.4 * math.sin(t * 9)))
		if t - lastPurpleSpark > 0.09 then
			lastPurpleSpark = t
			sparks(2, PURPLE_L, 1)
		end

		-- sinematik kamera: yan plan (Black + boğazından tutulmuş biz), yavaş yaxınlaşma, titrəmə
		local cam = workspace.CurrentCamera
		local s = C.ModelScale * (anchor:GetAttribute("Size") or 1)
		local feet = anchor.CFrame * CFrame.new(0, -7 + 0.35 * s, 0)
		local head = (feet * CFrame.new(0, 5.9 * s, 0)).Position
		local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local victim = myRoot and (myRoot.Position + Vector3.new(0, 1.5, 0)) or (feet * CFrame.new(1.3 * s, 5 * s, -1.95 * s)).Position
		local mid = head:Lerp(victim, 0.5)
		local k = clamp01((now() - a.t0) / a.duration)
		local dist = (10 + 2.2 * s) * (1 - 0.22 * k)
		local yaw = math.rad(112 + math.sin(t * 0.35) * 8) -- Black-in sağ-qabağı: üzü, uzadılmış qolu və boğazdakı barmaqlar görünür
		local side = (feet * CFrame.Angles(0, yaw, 0)).LookVector
		local camPos = mid - side * dist + Vector3.new(0, 1 + s * 0.25, 0)
		local nz = math.noise
		local shakeAmp = 0.08 + danger01 * 0.35 + (a.kick or 0) * 0.25
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(camPos, mid - Vector3.new(0, 0.6 * s, 0)) * CFrame.new(nz(t * 20, 4) * shakeAmp, nz(t * 20, 5) * shakeAmp, 0)
			* CFrame.Angles(0, 0, nz(t * 15, 6) * shakeAmp * 0.04)
		cam.FieldOfView = 52 - 8 * k
	else
		miniBlue.Size = UDim2.fromScale(sv, 1)
		miniPurple.Size = UDim2.fromScale(1 - sv, 1)
	end
end)
