-- LocalScript: StarterPlayer/StarterPlayerScripts/BossCards (yalnız client)
-- Events panelində (Studio-dakı EventsUI) "Gravity Dome" sətrinin altına BOSSES bölməsi: iki portret kart
-- (anime sim üslubu): canlı 3D boss portreti (ViewportFrame), rəngli fon + kanji + sürət xətləri, üst aksent zolaq,
-- altda böyük başlıq, status çipi (countdown / LIVE). Kart klik -> arenaya giriş.
--   Broly      -> Remotes.LegendaryEnter (LegendaryBossService), countdown workspace.NextBossAt
--   Goku Black -> Remotes.BlackGokuEnter (BlackGokuService), status BlackGokuArena.AltarState
-- Köhnə LegendaryEventButton / BlackGokuEventButton sətirlərini əvəz edir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Rig = require(Shared:WaitForChild("LegendaryBossRig"))
local Models = require(Shared:WaitForChild("CalamityModels"))
local UIFx = require(Shared:WaitForChild("UIFx"))

local TEMPLATE_TEXT = "Gravity Dome" -- bu sətrin altına qoyulur
local NEIGHBOR_TEXT = "Time Chamber" -- sətirlərin konteynerini tapmaq üçün
local STRIP_NAME = "BossCards"
local OLD_ROWS = { "LegendarySSJEvent", "BlackGokuEvent" }
local HEADER_H, GAP, CARD_ASPECT = 18, 6, 0.74 -- kart en/hündürlük
local RGB = Color3.fromRGB
local V = Vector3.new
local LIVE_RED = RGB(255, 60, 70)

local function tw(o: Instance, t: number, props, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, rep: number?, rev: boolean?)
	local tween = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out, rep or 0, rev or false), props)
	tween:Play()
	return tween
end

local function new(class: string, props: { [string]: any }, parent: Instance?)
	local o = Instance.new(class)
	for k, v in pairs(props) do (o :: any)[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function fmt(sec: number): string
	sec = math.max(0, math.floor(sec))
	return ("%02d:%02d"):format(sec // 60, sec % 60)
end

---------------------------------------------------------------- portretlər
-- hər biri: model qur, (fokus mərkəzi, kadr hündürlüyü) qaytar. Model +Z-yə (kameraya) 3/4 bucaqla baxır.
local function brolyPortrait(vp: ViewportFrame): (Vector3, number)
	local rig = Rig.new(vp, CFrame.lookAt(Vector3.zero, V(0.5, 0, 1)), { name = "BrolyCard" })
	rig:SetPose(Rig.Poses.Berserk)
	rig:SetState({ s = 1, b = 1.1, hair = 1, eyeOpen = 1, eyeGlow = 0.55, mouth = 0.2, aura = 0 })
	rig:Update()
	local head = rig:HeadCenter()
	return head - V(0, 2.3, 0), 8.6
end

local function blackPortrait(vp: ViewportFrame): (Vector3, number)
	local m = Models.GokuBlack(CFrame.lookAt(Vector3.zero, V(-0.5, 0, 1)))
	m.Parent = vp
	local head = m:FindFirstChild("Head", true) :: BasePart?
	local c = head and head.Position or (m:GetPivot().Position + V(0, 6, 0))
	return c - V(0, 0.7, 0), 5 -- üz nişanla yazının arasında qalsın
end

---------------------------------------------------------------- bosslar
local BOSSES = {
	{
		key = "Broly",
		title = "LEGENDARY\nSUPER SAIYAN",
		tag = "BROLY",
		glyph = "伝説",
		accent = RGB(80, 255, 110), glow = RGB(200, 255, 170), deep = RGB(6, 52, 20),
		remote = "LegendaryEnter",
		entering = "Entering the wasteland...",
		portrait = brolyPortrait,
		state = function(): (string, boolean)
			local arena = workspace:FindFirstChild("LegendaryArena")
			if arena and arena:FindFirstChild("LegendaryBoss") then return "LIVE", true end
			local nextAt = workspace:GetAttribute("NextBossAt")
			if type(nextAt) ~= "number" then return "--:--", false end
			local left = nextAt - workspace:GetServerTimeNow()
			if left <= 0 then return "AWAKE", true end
			return fmt(left), false
		end,
	},
	{
		key = "Black",
		title = "SOS FROM\nTHE FUTURE",
		tag = "GOKU BLACK",
		glyph = "未来",
		accent = RGB(255, 80, 210), glow = RGB(255, 190, 240), deep = RGB(52, 8, 50),
		remote = "BlackGokuEnter",
		entering = "Opening the time gate...",
		portrait = blackPortrait,
		state = function(): (string, boolean)
			local arena = workspace:FindFirstChild("BlackGokuArena")
			local st = arena and arena:GetAttribute("AltarState")
			if st == "Fight" then return "LIVE", true end
			if st == "Placing" or st == "Summoned" then return "SUMMONING", true end
			return "7 BALLS", false
		end,
	},
}

---------------------------------------------------------------- panel axtarışı
local function textOf(inst: Instance): string?
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then return (inst :: TextLabel).Text end
	return nil
end

local function hasText(root: Instance, s: string): boolean
	for _, d in ipairs(root:GetDescendants()) do
		local t = textOf(d)
		if t and string.find(t, s, 1, true) then return true end
	end
	return false
end

-- "Gravity Dome" başlığından yuxarı qalxıb, qonşusu "Time Chamber" sətri olan elementi tapır
local function findTemplateRow(): GuiObject?
	for _, title in ipairs(playerGui:GetDescendants()) do
		local t = textOf(title)
		if t and string.find(t, TEMPLATE_TEXT, 1, true) and not title:FindFirstAncestor(STRIP_NAME) then
			local node: Instance = title
			while node.Parent and node.Parent ~= playerGui do
				local parent = node.Parent :: Instance
				for _, sib in ipairs(parent:GetChildren()) do
					if sib ~= node and sib.Name ~= STRIP_NAME and hasText(sib, NEIGHBOR_TEXT) then
						return node :: GuiObject
					end
				end
				node = parent
			end
		end
	end
	return nil
end

local function bottomOf(g: GuiObject): number
	return g.AbsolutePosition.Y + g.AbsoluteSize.Y
end

-- panel (konteyner və valideynləri) yeni bölməni tutmursa hündürlüyü artırılır
local function growToFit(container: Instance, strip: GuiObject, margin: number)
	local need = bottomOf(strip) + margin
	local node: Instance? = container
	while node and node:IsA("GuiObject") do
		local g = node :: GuiObject
		if g:IsA("ScrollingFrame") then
			local sf = g :: ScrollingFrame
			if sf.AutomaticCanvasSize == Enum.AutomaticSize.None then
				local canvasBottom = sf.AbsolutePosition.Y - sf.CanvasPosition.Y + sf.AbsoluteCanvasSize.Y
				if canvasBottom < need then sf.CanvasSize += UDim2.fromOffset(0, math.ceil(need - canvasBottom)) end
			end
			return
		end
		if g.AutomaticSize ~= Enum.AutomaticSize.Y and g.AutomaticSize ~= Enum.AutomaticSize.XY then
			local short = need - bottomOf(g)
			if short > 0 then g.Size += UDim2.fromOffset(0, math.ceil(short)) end
		end
		node = g.Parent
	end
end

---------------------------------------------------------------- kart
type Card = { boss: any, root: TextButton, status: TextLabel, dot: Frame, chip: Frame, stroke: UIStroke,
	scale: UIScale, cam: Camera, focus: Vector3, frameH: number, hover: boolean, live: boolean?, flashUntil: number,
	lines: { Frame }, glyph: TextLabel }

local cards: { Card } = {}

local function makeCard(boss, parent: GuiObject, z: number, order: number): Card
	local root = new("TextButton", {
		Name = boss.key, Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.new(0.5, -GAP / 2, 1, 0), LayoutOrder = order, ZIndex = z, Selectable = true,
	}, parent) :: TextButton
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, root)
	local stroke = new("UIStroke", { Color = boss.accent, Thickness = 1.5, Transparency = 0.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, root) :: UIStroke
	local scale = new("UIScale", {}, root) :: UIScale

	-- şəkil qatı: CanvasGroup künclərdən kəsir
	local art = new("CanvasGroup", { Name = "Art", Size = UDim2.fromScale(1, 1), BackgroundColor3 = boss.deep,
		BorderSizePixel = 0, ZIndex = z }, root) :: CanvasGroup
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, art)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, boss.accent:Lerp(boss.deep, 0.35)),
		ColorSequenceKeypoint.new(0.5, boss.deep),
		ColorSequenceKeypoint.new(1, RGB(6, 6, 10)),
	}) }, art)

	-- arxa fon: böyük kanji + sürət xətləri
	local glyph = new("TextLabel", { Name = "Glyph", Text = boss.glyph, Font = Enum.Font.GothamBlack, TextScaled = true,
		TextColor3 = boss.glow, TextTransparency = 0.82, BackgroundTransparency = 1, Rotation = -8,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(1.15, 0.5),
		ZIndex = z + 1 }, art) :: TextLabel
	local lines = {}
	for i = 1, 7 do
		local l = new("Frame", { Name = "Line", BorderSizePixel = 0, BackgroundColor3 = boss.glow,
			BackgroundTransparency = 0.8 + (i % 3) * 0.05, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 62,
			Size = UDim2.new(0, 1 + (i % 2), 1.6, 0), Position = UDim2.fromScale((i - 1) / 6, 0.5), ZIndex = z + 1 }, art) :: Frame
		l:SetAttribute("X", (i - 1) / 6)
		table.insert(lines, l)
	end

	-- 3D portret
	local vp = new("ViewportFrame", { Name = "Portrait", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		Ambient = RGB(150, 150, 160), LightColor = RGB(255, 250, 245), LightDirection = V(-0.5, -0.35, -1),
		ZIndex = z + 2 }, art) :: ViewportFrame
	local cam = new("Camera", { FieldOfView = 30 }, vp) :: Camera
	vp.CurrentCamera = cam
	local ok, focus, frameH = pcall(boss.portrait, vp)
	if not ok then
		warn("[BossCards] portrait", boss.key, focus)
		focus, frameH = V(0, 5, 0), 5
	end

	-- alt kölgə + başlıq
	local shade = new("Frame", { Name = "Shade", BorderSizePixel = 0, BackgroundColor3 = RGB(0, 0, 0),
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.48), ZIndex = z + 3 }, art)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.25), NumberSequenceKeypoint.new(1, 0.05),
	}) }, shade)
	-- başlıq: hər sətir ayrı label (TextScaled bir sətri bölməsin)
	local titleLines = string.split(boss.title, "\n")
	for i, txt in ipairs(titleLines) do
		local fromBottom = #titleLines - i
		local title = new("TextLabel", { Name = "Title" .. i, Text = txt, Font = Enum.Font.FredokaOne, TextScaled = true,
			TextColor3 = i == 1 and RGB(255, 255, 255) or boss.glow, BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 7, 1 - 0.1 * fromBottom, -6), Size = UDim2.new(1, -14, 0.1, 0), ZIndex = z + 5 }, art)
		new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 7 }, title)
		new("UIStroke", { Color = RGB(0, 0, 0), Thickness = 1.6, Transparency = 0.1 }, title)
	end
	local tag = new("TextLabel", { Name = "Tag", Text = boss.tag, Font = Enum.Font.GothamBlack, TextScaled = true,
		TextColor3 = boss.accent, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 0.78, -6), Size = UDim2.new(1, -16, 0.07, 0), ZIndex = z + 5 }, art)
	new("UITextSizeConstraint", { MaxTextSize = 11, MinTextSize = 6 }, tag)
	new("UIStroke", { Color = RGB(0, 0, 0), Thickness = 1, Transparency = 0.3 }, tag)

	-- üst aksent zolaq
	local bar = new("Frame", { Name = "TopBar", BorderSizePixel = 0, BackgroundColor3 = RGB(255, 255, 255),
		Size = UDim2.new(1, 0, 0, 4), ZIndex = z + 5 }, art)
	new("UIGradient", { Color = ColorSequence.new(boss.accent, boss.glow) }, bar)

	-- status çipi (sol yuxarı)
	local chip = new("Frame", { Name = "Status", BackgroundColor3 = RGB(8, 8, 12), BackgroundTransparency = 0.3,
		Position = UDim2.fromOffset(6, 10), Size = UDim2.new(0.62, 0, 0, 16), ZIndex = z + 5 }, art) :: Frame
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, chip)
	local dot = new("Frame", { Name = "Dot", BackgroundColor3 = boss.accent, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(6, 6), ZIndex = z + 6 }, chip) :: Frame
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	local status = new("TextLabel", { Name = "Text", Text = "", Font = Enum.Font.GothamBold, TextScaled = true,
		TextColor3 = RGB(255, 255, 255), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.new(0, 16, 0, 2), Size = UDim2.new(1, -20, 1, -4), ZIndex = z + 6 }, chip) :: TextLabel
	new("UITextSizeConstraint", { MaxTextSize = 11 }, status)

	-- GO nişanı (sağ yuxarı)
	local go = new("TextLabel", { Name = "Go", Text = "▶", Font = Enum.Font.GothamBlack, TextScaled = true,
		TextColor3 = RGB(10, 10, 14), BackgroundColor3 = boss.accent, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 10), Size = UDim2.fromOffset(16, 16), ZIndex = z + 5 }, art)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, go)
	new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 2) }, go)

	local card: Card = { boss = boss, root = root, status = status, dot = dot, chip = chip, stroke = stroke, scale = scale,
		cam = cam, focus = focus, frameH = frameH, hover = false, live = nil, flashUntil = 0, lines = lines, glyph = glyph }

	-- hover / press / klik
	local function setHover(on: boolean)
		card.hover = on
		tw(scale, 0.18, { Scale = on and 1.04 or 1 }, Enum.EasingStyle.Back)
		tw(stroke, 0.18, { Thickness = on and 3 or 1.5, Transparency = on and 0 or 0.15 })
		tw(glyph, 0.25, { TextTransparency = on and 0.7 or 0.82 })
	end
	root.MouseEnter:Connect(function() setHover(true) end)
	root.MouseLeave:Connect(function() setHover(false) end)
	root.SelectionGained:Connect(function() setHover(true) end)
	root.SelectionLost:Connect(function() setHover(false) end)
	root.MouseButton1Down:Connect(function() tw(scale, 0.08, { Scale = 0.97 }) end)
	root.MouseButton1Up:Connect(function() tw(scale, 0.15, { Scale = card.hover and 1.04 or 1 }, Enum.EasingStyle.Back) end)
	local last = 0
	root.Activated:Connect(function()
		if os.clock() - last < 1 then return end
		last = os.clock()
		UIFx.sound("pop")
		pcall(UIFx.ring, art :: any, boss.accent, UDim2.fromScale(0.5, 0.45), 260, z + 7)
		status.Text = boss.entering
		card.flashUntil = os.clock() + 2
		local remote = Remotes:FindFirstChild(boss.remote)
		if remote and remote:IsA("RemoteEvent") then remote:FireServer() end
	end)
	return card
end

local function refreshStatus(card: Card)
	if os.clock() < card.flashUntil then return end
	local text, live = card.boss.state()
	card.status.Text = text
	if live ~= card.live then
		card.live = live
		local c = live and LIVE_RED or card.boss.accent
		card.dot.BackgroundColor3 = c
		card.dot.BackgroundTransparency = 0
		if (card :: any).pulse then (card :: any).pulse:Cancel() end
		if live then
			(card :: any).pulse = tw(card.dot, 0.5, { BackgroundTransparency = 0.7 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		end
		card.stroke.Color = live and LIVE_RED:Lerp(card.boss.accent, 0.35) or card.boss.accent
	end
end

---------------------------------------------------------------- qurma
local strip: Frame? = nil

local function build()
	if strip and strip.Parent then return end
	local template = findTemplateRow()
	if not template then return end
	local container = template.Parent :: Instance
	if container:FindFirstChild(STRIP_NAME) then return end
	for _, n in ipairs(OLD_ROWS) do
		local old = container:FindFirstChild(n)
		if old then old:Destroy() end
	end

	local margin = math.max(8, bottomOf(container :: GuiObject) - bottomOf(template))
	-- ölçü: şablonun eni, hündürlük kartların nisbətindən (UIScale-ləri nəzərə almaq üçün k)
	local function heightFor(): number
		local k = (template.Size.Y.Offset > 0) and (template.AbsoluteSize.Y / template.Size.Y.Offset) or 1
		if k <= 0 then k = 1 end
		local w = template.AbsoluteSize.X / k
		return math.floor(HEADER_H + 4 + ((w - GAP) / 2) / CARD_ASPECT)
	end
	local z = template.ZIndex
	local s = new("Frame", { Name = STRIP_NAME, BackgroundTransparency = 1, ZIndex = z,
		Size = UDim2.new(template.Size.X.Scale, template.Size.X.Offset, 0, heightFor()) }) :: Frame
	strip = s

	local header = new("TextLabel", { Name = "Header", Text = "⚔  BOSSES", Font = Enum.Font.FredokaOne, TextSize = 16,
		TextColor3 = RGB(255, 225, 140), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, HEADER_H), ZIndex = z }, s)
	new("UIStroke", { Color = RGB(0, 0, 0), Thickness = 1, Transparency = 0.3 }, header)
	local line = new("Frame", { Name = "Rule", BorderSizePixel = 0, BackgroundColor3 = RGB(255, 225, 140),
		BackgroundTransparency = 0.6, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0.62, 0, 0, 1), ZIndex = z }, header)
	new("UIGradient", { Transparency = NumberSequence.new(1, 0) }, line)

	local row = new("Frame", { Name = "Cards", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, HEADER_H + 4),
		Size = UDim2.new(1, 0, 1, -(HEADER_H + 4)), ZIndex = z }, s)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder }, row)

	table.clear(cards)
	for i, boss in ipairs(BOSSES) do
		table.insert(cards, makeCard(boss, row, z + 1, i))
	end

	-- yerləşmə: Gravity Dome-un düz altı
	local layout = container:FindFirstChildWhichIsA("UIGridStyleLayout")
	if layout then
		for _, sib in ipairs(container:GetChildren()) do
			if sib ~= template and sib:IsA("GuiObject") and sib.LayoutOrder > template.LayoutOrder then
				sib.LayoutOrder += 1
			end
		end
		s.LayoutOrder = template.LayoutOrder + 1
	else
		local neighbor: GuiObject? = nil
		for _, sib in ipairs(container:GetChildren()) do
			if sib ~= template and sib:IsA("GuiObject") and hasText(sib, NEIGHBOR_TEXT) then neighbor = sib end
		end
		local step = neighbor and (template.Position - neighbor.Position) or UDim2.fromOffset(0, template.Size.Y.Offset + 6)
		s.Position = template.Position + step
	end
	s.Parent = container

	-- ekran ölçüsü dəyişəndə kart nisbəti qalsın
	template:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if s.Parent then s.Size = UDim2.new(s.Size.X, UDim.new(0, heightFor())) end
	end)
	task.defer(function()
		task.wait()
		if s.Parent then growToFit(container, s, margin) end
	end)
	for _, c in ipairs(cards) do refreshStatus(c) end
end

-- status (0.5s)
task.spawn(function()
	while true do
		if strip and strip.Parent then
			for _, c in ipairs(cards) do pcall(refreshStatus, c) end
		end
		task.wait(0.5)
	end
end)

-- portret kamerası: yavaş yellənmə + hover-də yaxınlaşma; sürət xətləri sürüşür (görünəndə, ~30 fps)
local acc = 0
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then return end
	local step = acc
	acc = 0
	local s = strip
	if not (s and s.Parent and s.AbsoluteSize.X > 0) then return end
	local sg = s:FindFirstAncestorWhichIsA("ScreenGui")
	if sg and not sg.Enabled then return end
	local t = os.clock()
	for i, c in ipairs(cards) do
		local zoom = (c :: any).zoom or 1
		zoom += ((c.hover and 0.9 or 1) - zoom) * math.min(1, step * 8)
		;(c :: any).zoom = zoom
		local yaw = math.rad(math.sin(t * 0.5 + i * 1.7) * 7)
		local dist = (c.frameH * zoom / 2) / math.tan(math.rad(c.cam.FieldOfView / 2))
		local off = CFrame.Angles(0, yaw, 0) * V(0, c.frameH * 0.06, dist)
		c.cam.CFrame = CFrame.lookAt(c.focus + off, c.focus + V(0, math.sin(t * 1.3 + i) * 0.05, 0))
		local speed = c.live and 0.5 or 0.12
		for j, l in ipairs(c.lines) do
			local x = ((l:GetAttribute("X") :: number) + t * speed * (0.8 + (j % 3) * 0.2)) % 1.2 - 0.1
			l.Position = UDim2.fromScale(x, 0.5)
		end
	end
end)

-- EventsUI gec yarana və ya respawn-da yenidən qurula bilər -> mütəmadi yoxla
while true do
	pcall(build)
	task.wait(2)
end
