--!strict
-- Ki Fighter Farm - chunky 3D buttons.
-- The button itself becomes an invisible hit area holding:
--   Depth  - darker base the button sits on
--   Face   - the coloured top with a gloss gradient and highlight strip
--   Label  - mirrors the button's Text / TextColor3 / Font, so existing code
--            that sets button.Text or button.BackgroundColor3 keeps working.
-- Clicking pushes the Face down into the Depth (with a ripple); hover / gamepad selection brightens it.
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ButtonStyle = {}
-- one shared click sound for every button
local clickSound: Sound? = nil
local function click()
	if not clickSound then
		local s = Instance.new("Sound")
		s.Name = "UIClick"
		s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
		s.Volume = 0.35
		s.PlaybackSpeed = 1.15
		s.Parent = game:GetService("SoundService")
		clickSound = s
	end
	local s = clickSound :: Sound
	s.PlaybackSpeed = 1.1 + math.random() * 0.1
	s.TimePosition = 0
	s:Play()
end

local function darker(c: Color3, a: number): Color3 return c:Lerp(Color3.new(0, 0, 0), a) end
local function lighter(c: Color3, a: number): Color3 return c:Lerp(Color3.new(1, 1, 1), a) end

local OWN = { Depth = true, Face = true, Label = true, PressScale = true }

local function clear(b: GuiObject)
	for _, d in ipairs(b:GetChildren()) do
		if d:IsA("UIStroke") or d:IsA("UICorner") or d:IsA("UIGradient") or OWN[d.Name] then d:Destroy() end
	end
end

-- circle that grows out of the press point inside the face
local function ripple(face: Frame, at: Vector2?)
	local r = Instance.new("Frame")
	r.Name = "Ripple"
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	local abs = face.AbsoluteSize
	local p = at and (at - face.AbsolutePosition) or abs / 2
	r.Position = UDim2.fromOffset(p.X, p.Y)
	r.Size = UDim2.fromOffset(4, 4)
	r.BackgroundColor3 = Color3.new(1, 1, 1)
	r.BackgroundTransparency = 0.55
	r.BorderSizePixel = 0
	r.ZIndex = face.ZIndex + 2
	Instance.new("UICorner", r).CornerRadius = UDim.new(1, 0)
	r.Parent = face
	local d = math.max(abs.X, abs.Y) * 2.2
	TweenService:Create(r, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(d, d), BackgroundTransparency = 1 }):Play()
	task.delay(0.5, function() r:Destroy() end)
end

-- occasional shine sweep across a styled button
function ButtonStyle.addShine(b: GuiButton)
	local face = b:FindFirstChild("Face") :: Frame?
	if not face or face:FindFirstChild("Shine") then return end
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Size = UDim2.new(0.35, 0, 2, 0)
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Position = UDim2.fromScale(-0.4, 0.5)
	shine.Rotation = 20
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.ZIndex = face.ZIndex + 2
	shine.Parent = face
	local sg = Instance.new("UIGradient", shine)
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1),
	})
	task.spawn(function()
		local rnd = Random.new()
		while shine.Parent do
			task.wait(rnd:NextNumber(3.5, 6))
			if not shine.Parent then break end
			if b.Visible then
				shine.Position = UDim2.fromScale(-0.4, 0.5)
				TweenService:Create(shine, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(1.4, 0.5) }):Play()
			end
		end
	end)
end

-- opts: { radius, outline, animate, shine, depth }
function ButtonStyle.apply(b: GuiButton, color: Color3?, opts: { [string]: any }?)
	local o = opts or {}
	clear(b)
	local base = color or b.BackgroundColor3
	local radius = o.radius or 14
	local outlineW = o.outline or 2.5
	local isText = b:IsA("TextButton")

	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.BackgroundColor3 = base
	b:SetAttribute("StyleColor", base)
	local tb = b :: any
	if isText then tb.TextTransparency = 1; tb.TextStrokeTransparency = 1 end

	local absH = b.AbsoluteSize.Y > 0 and b.AbsoluteSize.Y or 50
	local depthPx = o.depth or math.clamp(math.floor(absH * 0.1 + 0.5), 3, 7)

	-- Depth (the darker base)
	local depth = Instance.new("Frame")
	depth.Name = "Depth"
	depth.Size = UDim2.fromScale(1, 1)
	depth.BorderSizePixel = 0
	depth.ZIndex = b.ZIndex
	depth.Parent = b
	Instance.new("UICorner", depth).CornerRadius = UDim.new(0, radius)
	local dStroke = Instance.new("UIStroke", depth); dStroke.Thickness = outlineW; dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

	-- Face (the coloured top)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, -depthPx)
	face.Position = UDim2.fromOffset(0, 0)
	face.BorderSizePixel = 0
	face.ClipsDescendants = true
	face.ZIndex = b.ZIndex + 1
	face.Parent = b
	Instance.new("UICorner", face).CornerRadius = UDim.new(0, radius)
	local fStroke = Instance.new("UIStroke", face); fStroke.Thickness = outlineW; fStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local g = Instance.new("UIGradient", face)
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(245, 245, 245)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212)),
	})
	-- highlight strip across the top
	local hi = Instance.new("Frame")
	hi.Name = "Highlight"
	hi.AnchorPoint = Vector2.new(0.5, 0)
	hi.Position = UDim2.new(0.5, 0, 0, 3)
	hi.Size = UDim2.new(1, -radius, 0.34, -2)
	hi.BackgroundColor3 = Color3.new(1, 1, 1)
	hi.BackgroundTransparency = 0.72
	hi.BorderSizePixel = 0
	hi.ZIndex = face.ZIndex + 1
	hi.Parent = face
	Instance.new("UICorner", hi).CornerRadius = UDim.new(0, math.max(4, radius - 4))

	-- Label (mirrors the button's text)
	local label: TextLabel? = nil
	if isText then
		local l = Instance.new("TextLabel")
		l.Name = "Label"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.TextScaled = tb.TextScaled
		l.TextSize = tb.TextSize
		l.RichText = tb.RichText
		l.TextWrapped = tb.TextWrapped
		l.ZIndex = face.ZIndex + 3
		l.Parent = face
		local pad = Instance.new("UIPadding", l)
		pad.PaddingTop = UDim.new(0.06, 0); pad.PaddingBottom = UDim.new(0.06, 0)
		pad.PaddingLeft = UDim.new(0, 6); pad.PaddingRight = UDim.new(0, 6)
		local ts = Instance.new("UIStroke", l); ts.Name = "TextOutline"; ts.Thickness = 2; ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		label = l
	end

	local hovering, pressed = false, false
	local function paint()
		local c = b.BackgroundColor3
		if hovering and not pressed then c = lighter(c, 0.12) end
		face.BackgroundColor3 = lighter(c, 0.06)
		depth.BackgroundColor3 = darker(c, 0.45)
		dStroke.Color = darker(c, 0.65)
		fStroke.Color = darker(c, 0.55)
		if label then
			label.Text = tb.Text
			label.Font = tb.Font
			label.TextColor3 = Color3.new(1, 1, 1)
			local outline = label:FindFirstChild("TextOutline") :: UIStroke?
			if outline then outline.Color = darker(b.BackgroundColor3, 0.7) end
		end
	end
	paint()
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	if isText then
		b:GetPropertyChangedSignal("Text"):Connect(paint)
		b:GetPropertyChangedSignal("TextColor3"):Connect(paint)
		-- keep the real text hidden even if other code resets it
		b:GetPropertyChangedSignal("TextTransparency"):Connect(function() if tb.TextTransparency ~= 1 then tb.TextTransparency = 1 end end)
	end
	b:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function() if b.BackgroundTransparency ~= 1 then b.BackgroundTransparency = 1 end end)
	b:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local d = o.depth or math.clamp(math.floor(b.AbsoluteSize.Y * 0.1 + 0.5), 3, 7)
		depthPx = d
		face.Size = UDim2.new(1, 0, 1, -d)
	end)

	local scale = Instance.new("UIScale"); scale.Name = "PressScale"; scale.Parent = b
	if o.animate ~= false then
		local function tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
			TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
		end
		local function enter() hovering = true; paint(); tween(scale, 0.18, { Scale = 1.05 }, Enum.EasingStyle.Back) end
		local function leave()
			hovering = false; pressed = false; paint()
			tween(scale, 0.14, { Scale = 1 }); tween(face, 0.08, { Position = UDim2.fromOffset(0, 0) })
		end
		b.MouseEnter:Connect(enter)
		b.MouseLeave:Connect(leave)
		b.SelectionGained:Connect(enter)
		b.SelectionLost:Connect(leave)
		b.MouseButton1Down:Connect(function()
			pressed = true; paint(); click()
			tween(face, 0.05, { Position = UDim2.fromOffset(0, depthPx - 1) })
			tween(scale, 0.06, { Scale = 0.97 })
			-- mouse location is full-screen; AbsolutePosition skips the topbar unless IgnoreGuiInset
			local at = UserInputService:GetMouseLocation()
			local gui = b:FindFirstAncestorWhichIsA("ScreenGui")
			if gui and not gui.IgnoreGuiInset then at -= game:GetService("GuiService"):GetGuiInset() end
			ripple(face, at)
		end)
		b.MouseButton1Up:Connect(function()
			pressed = false; paint()
			tween(face, 0.12, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
			tween(scale, 0.2, { Scale = hovering and 1.05 or 1 }, Enum.EasingStyle.Back)
		end)
		-- touch: no MouseLeave after a tap, so settle back once the finger lifts
		if UserInputService.TouchEnabled then
			b.Activated:Connect(function()
				task.delay(0.15, function()
					if not pressed then hovering = false; paint(); tween(scale, 0.15, { Scale = 1 }) end
				end)
			end)
		end
	end

	if o.shine then ButtonStyle.addShine(b) end
	return b
end

return ButtonStyle
