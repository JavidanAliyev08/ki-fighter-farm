--!strict
-- Ki Fighter Farm - shared look for panels, windows, cards and toasts.
local TweenService = game:GetService("TweenService")
local UIFx = require(script.Parent:WaitForChild("UIFx"))

local P = {}
P.DARK = Color3.fromRGB(24, 20, 38)
P.PANEL = Color3.fromRGB(44, 34, 70)

local function darker(c: Color3, a: number): Color3 return c:Lerp(Color3.new(0, 0, 0), a) end
function P.darker(c: Color3, a: number): Color3 return darker(c, a) end
function P.lighter(c: Color3, a: number): Color3 return c:Lerp(Color3.new(1, 1, 1), a) end

local function strip(f: GuiObject)
	for _, d in ipairs(f:GetChildren()) do
		if d:IsA("UICorner") or (d:IsA("UIStroke") and d.ApplyStrokeMode == Enum.ApplyStrokeMode.Border) or (d:IsA("UIGradient") and d.Name ~= "Rainbow" and d.Name ~= "Sweep") then d:Destroy() end
	end
end

function P.corner(f: GuiObject, r: number)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = f; return c
end
function P.stroke(f: GuiObject, color: Color3, t: number)
	local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = t; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = f; return s
end
function P.gradient(f: GuiObject, top: Color3, bottom: Color3, rotation: number?)
	local g = Instance.new("UIGradient"); g.Rotation = rotation or 90; g.Color = ColorSequence.new(top, bottom); g.Parent = f; return g
end

-- A soft drop shadow: a sibling frame that follows the panel around.
function P.shadow(f: GuiObject, offset: number?, transparency: number?)
	local parent = f.Parent
	if not parent then return end
	local o = offset or 8
	local baseT = transparency or 0.55
	local s = Instance.new("Frame")
	s.Name = f.Name .. "Shadow"
	s.BackgroundColor3 = Color3.new(0, 0, 0)
	s.BackgroundTransparency = baseT
	s.BorderSizePixel = 0
	s.ZIndex = math.max(0, f.ZIndex - 1)
	local cr = f:FindFirstChildOfClass("UICorner")
	P.corner(s, cr and cr.CornerRadius.Offset + 4 or 16)
	for _, child in ipairs(f:GetChildren()) do
		if child:IsA("UISizeConstraint") then child:Clone().Parent = s end
	end
	-- the shadow scales with the panel's pop animation
	local ss = Instance.new("UIScale"); ss.Parent = s
	local pop = f:FindFirstChild("PopScale") :: UIScale?
	local function syncScale()
		local p = f:FindFirstChild("PopScale") :: UIScale?
		ss.Scale = p and p.Scale or 1
	end
	local function sync()
		s.AnchorPoint = f.AnchorPoint
		s.Size = f.Size
		s.Position = f.Position + UDim2.fromOffset(0, o)
		s.Visible = f.Visible
	end
	sync()
	for _, prop in ipairs({ "Position", "Size", "AnchorPoint" }) do f:GetPropertyChangedSignal(prop):Connect(sync) end
	f:GetPropertyChangedSignal("Visible"):Connect(function()
		sync()
		if f.Visible then
			s.BackgroundTransparency = 1
			TweenService:Create(s, TweenInfo.new(0.3), { BackgroundTransparency = baseT }):Play()
		end
	end)
	if pop then pop:GetPropertyChangedSignal("Scale"):Connect(syncScale) end
	f.ChildAdded:Connect(function(c)
		if c.Name == "PopScale" and c:IsA("UIScale") then c:GetPropertyChangedSignal("Scale"):Connect(syncScale) end
	end)
	f.AncestryChanged:Connect(function() if not f.Parent then s:Destroy() end end)
	s.Parent = parent
	return s
end

-- Pops a panel in whenever it becomes visible: scale overshoot + outline flash.
function P.popIn(f: GuiObject, from: number?)
	local scale = f:FindFirstChild("PopScale") :: UIScale? or Instance.new("UIScale")
	scale.Name = "PopScale"
	scale.Parent = f
	f:GetPropertyChangedSignal("Visible"):Connect(function()
		if f.Visible then
			scale.Scale = from or 0.82
			TweenService:Create(scale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			local st = f:FindFirstChildOfClass("UIStroke")
			if st and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
				local base = st:GetAttribute("BaseThickness") or st.Thickness
				st:SetAttribute("BaseThickness", base)
				st.Thickness = base + 4
				TweenService:Create(st, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Thickness = base }):Play()
			end
		end
	end)
end

-- Header contents slide in a beat after the window pops.
local function headerIntro(w: GuiObject, header: Frame, title: TextLabel)
	local basePos = title.Position
	w:GetPropertyChangedSignal("Visible"):Connect(function()
		if not w.Visible then return end
		title.Position = basePos + UDim2.fromOffset(-24, 0)
		title.TextTransparency = 1
		TweenService:Create(title, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0, false, 0.08), { Position = basePos, TextTransparency = 0 }):Play()
		local sweep = header:FindFirstChild("Sweep") :: UIGradient?
		if sweep then
			sweep.Offset = Vector2.new(-1, 0)
			TweenService:Create(sweep, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.12), { Offset = Vector2.new(1, 0) }):Play()
		end
	end)
end

-- Big window: gradient body, accent outline, header ribbon with icon + title.
-- Returns the header frame and the title label so callers can add buttons.
function P.window(w: Frame, accent: Color3, title: string, icon: string?)
	strip(w)
	w.BackgroundColor3 = Color3.new(1, 1, 1)
	P.corner(w, 18)
	P.gradient(w, Color3.fromRGB(52, 40, 84), P.DARK)
	P.stroke(w, accent, 4)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.ZIndex = w.ZIndex + 1
	header.Size = UDim2.new(1, -16, 0, 50)
	header.Position = UDim2.fromOffset(8, 8)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.BorderSizePixel = 0
	header.ClipsDescendants = true
	header.Parent = w
	P.corner(header, 14)
	P.gradient(header, P.lighter(accent, 0.1), darker(accent, 0.25))
	P.stroke(header, darker(accent, 0.55), 2.5)
	local gloss = Instance.new("Frame")
	gloss.Size = UDim2.new(1, -16, 0.42, 0); gloss.Position = UDim2.fromOffset(8, 3)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1); gloss.BackgroundTransparency = 0.75; gloss.BorderSizePixel = 0
	gloss.Parent = header
	P.corner(gloss, 10)
	-- light sweep that runs across the header when the window opens
	local sweepF = Instance.new("Frame")
	sweepF.Name = "SweepFrame"
	sweepF.Size = UDim2.fromScale(1, 1)
	sweepF.BackgroundColor3 = Color3.new(1, 1, 1)
	sweepF.BackgroundTransparency = 0
	sweepF.BorderSizePixel = 0
	sweepF.ZIndex = header.ZIndex
	sweepF.Parent = header
	local sweep = Instance.new("UIGradient")
	sweep.Name = "Sweep"
	sweep.Rotation = 20
	sweep.Offset = Vector2.new(1, 0)
	sweep.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
	})
	sweep.Parent = sweepF
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(14, 4)
	t.Size = UDim2.new(1, -80, 1, -8)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = (icon and (icon .. "  ") or "") .. title
	t.ZIndex = header.ZIndex + 1
	t.Parent = header
	local ts = Instance.new("UIStroke"); ts.Thickness = 2.5; ts.Color = darker(accent, 0.65); ts.Parent = t
	P.stripes(w)
	P.shimmer(w)
	P.popIn(w)
	headerIntro(w, header, t)
	UIFx.trackWindow(w)
	UIFx.nameWindow(w, title)
	return header, t
end

-- Card: tinted gradient, coloured outline, bright accent line on top.
function P.card(card: GuiObject, color: Color3, thickness: number?)
	strip(card)
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	P.corner(card, 14)
	P.gradient(card, color:Lerp(P.DARK, 0.72), P.DARK)
	P.stroke(card, color, thickness or 3)
	local line = card:FindFirstChild("AccentLine") :: Frame? or Instance.new("Frame")
	line.Name = "AccentLine"
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0, 0)
	line.Size = UDim2.new(1, -28, 0, 4)
	line.BackgroundColor3 = P.lighter(color, 0.25)
	line.BorderSizePixel = 0
	line.Parent = card
	if not line:FindFirstChildOfClass("UICorner") then P.corner(line, 2) end
	return card
end

-- Dark rounded panel with a coloured outline (top bar, events panel).
function P.panel(f: GuiObject, accent: Color3, radius: number?)
	strip(f)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 0.04
	P.corner(f, radius or 16)
	P.gradient(f, Color3.fromRGB(56, 42, 92), P.DARK)
	P.stroke(f, accent, 3)
	return f
end

-- Mini capsule drawing inside an icon frame: two-tone pill, glowing band, shine.
function P.capsuleIcon(icon: Frame, color: Color3, accent: Color3)
	for _, d in ipairs(icon:GetChildren()) do d:Destroy() end
	icon.BackgroundTransparency = 1
	icon.Rotation = 0
	local holder = Instance.new("Frame")
	holder.Name = "Capsule"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(0.62, 1)
	holder.Rotation = 18
	holder.BackgroundTransparency = 1
	holder.Parent = icon
	local function half(name: string, y: number, col: Color3)
		local h = Instance.new("Frame")
		h.Name = name
		h.Size = UDim2.new(1, 0, 0.52, 0)
		h.Position = UDim2.fromScale(0, y)
		h.BackgroundColor3 = col
		h.BorderSizePixel = 0
		h.Parent = holder
		P.corner(h, 30)
		P.stroke(h, darker(col, 0.55), 2.5)
		local g = Instance.new("UIGradient"); g.Rotation = 0
		g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(205, 205, 205)), ColorSequenceKeypoint.new(0.35, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 170, 170)) })
		g.Parent = h
		return h
	end
	half("Top", 0, P.lighter(color, 0.05))
	half("Bottom", 0.48, accent)
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.new(1.08, 0, 0.1, 0)
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BorderSizePixel = 0
	band.Parent = holder
	P.corner(band, 4)
	P.stroke(band, darker(accent, 0.5), 1.5)
	local shine = Instance.new("Frame")
	shine.Size = UDim2.new(0.18, 0, 0.3, 0); shine.Position = UDim2.fromScale(0.2, 0.1)
	shine.BackgroundColor3 = Color3.new(1, 1, 1); shine.BackgroundTransparency = 0.35; shine.BorderSizePixel = 0
	shine.Parent = holder
	P.corner(shine, 6)
	-- gentle float + sway (tweens instead of a 30 Hz loop per icon)
	local phase = math.random() * 1.2
	task.delay(phase, function()
		if not holder.Parent then return end
		TweenService:Create(holder, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.new(0.5, 0, 0.5, -3) }):Play()
		holder.Rotation = 12
		TweenService:Create(holder, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 24 }):Play()
	end)
end

-- Rounded badge with a big icon (emoji) on a gradient, for pass cards.
function P.badge(icon: GuiObject, color: Color3, glyph: string)
	for _, d in ipairs(icon:GetChildren()) do d:Destroy() end
	icon.BackgroundColor3 = color
	icon.BackgroundTransparency = 0
	if icon:IsA("ImageLabel") then (icon :: ImageLabel).Image = "" end
	P.corner(icon, 16)
	local g = Instance.new("UIGradient"); g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175)); g.Parent = icon
	P.stroke(icon, darker(color, 0.55), 3)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.8, 0.8); t.Position = UDim2.fromScale(0.1, 0.1)
	t.TextScaled = true; t.Font = Enum.Font.FredokaOne; t.Text = glyph; t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = icon
end

-- Card lifts a little and its outline glows while the mouse/gamepad is over it.
function P.hoverLift(card: GuiObject)
	local st = card:FindFirstChildOfClass("UIStroke")
	if not st then return end
	local base = st.Thickness
	local sc = card:FindFirstChild("HoverScale") :: UIScale? or Instance.new("UIScale")
	sc.Name = "HoverScale"; sc.Parent = card
	local glow = st.Color
	local function enter()
		TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.03 }):Play()
		TweenService:Create(st, TweenInfo.new(0.15), { Thickness = base + 1.5, Color = P.lighter(glow, 0.35) }):Play()
	end
	local function leave()
		TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
		TweenService:Create(st, TweenInfo.new(0.15), { Thickness = base, Color = glow }):Play()
	end
	card.MouseEnter:Connect(enter)
	card.MouseLeave:Connect(leave)
	card.SelectionGained:Connect(enter)
	card.SelectionLost:Connect(leave)
end

-- Slowly travelling shine along a panel's outline (one shared loop for all panels).
local shimmers: { UIGradient } = {}
local shimmerRunning = false
function P.shimmer(f: GuiObject)
	local st = f:FindFirstChildOfClass("UIStroke")
	if not st or st:FindFirstChild("Shimmer") then return end
	local g = Instance.new("UIGradient")
	g.Name = "Shimmer"
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 200, 200)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(200, 200, 200)),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(200, 200, 200)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 200, 200)),
	})
	g.Parent = st
	table.insert(shimmers, g)
	if shimmerRunning then return end
	shimmerRunning = true
	task.spawn(function()
		while #shimmers > 0 do
			local dt = task.wait(1 / 30)
			for i = #shimmers, 1, -1 do
				local s = shimmers[i]
				if not s.Parent then
					table.remove(shimmers, i)
				else
					local w = s.Parent.Parent :: GuiObject?
					if w and w.Visible then s.Rotation = (s.Rotation + 45 * dt) % 360 end
				end
			end
		end
		shimmerRunning = false
	end)
end

-- Faint diagonal stripes across a window background.
function P.stripes(f: GuiObject)
	if f:FindFirstChild("Stripes") then return end
	local holder = Instance.new("Frame")
	holder.Name = "Stripes"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.ClipsDescendants = true
	holder.ZIndex = f.ZIndex
	holder.Parent = f
	for i = -6, 20 do
		local s = Instance.new("Frame")
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Size = UDim2.new(0, 14, 3, 0)
		s.Position = UDim2.new(0, i * 60, 0.5, 0)
		s.Rotation = 30
		s.BackgroundColor3 = Color3.new(1, 1, 1)
		s.BackgroundTransparency = 0.965
		s.BorderSizePixel = 0
		s.ZIndex = f.ZIndex
		s.Parent = holder
	end
end

return P
