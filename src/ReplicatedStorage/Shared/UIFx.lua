--!strict
-- Ki Fighter Farm - shared UI juice: backdrop blur, sounds, bursts, shake, count-up, pulses.
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local U = {}

local function tw(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tween = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end
U.tween = tw

-- Sounds --------------------------------------------------------------------
local SOUNDS = {
	open = { id = "rbxasset://sounds/swoosh.wav", vol = 0.25, speed = 1.35 },
	close = { id = "rbxasset://sounds/swoosh.wav", vol = 0.18, speed = 1.7 },
	tick = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.18, speed = 1.6 },
	reveal = { id = "rbxasset://sounds/victory.wav", vol = 0.35, speed = 1 },
	pop = { id = "rbxasset://sounds/button.wav", vol = 0.3, speed = 1.2 },
	error = { id = "rbxasset://sounds/electronicpingshort.wav", vol = 0.3, speed = 0.6 },
}
-- these come from Shared/AudioLibrary
local LIB = { error = "error", success = "ding", click = "click", pop = "pop", coin = "coin", register = "register", reveal = "sparkle" }
local GameAudio = require(script.Parent:WaitForChild("GameAudio"))
local cache: { [string]: Sound } = {}
function U.sound(name: string, pitch: number?)
	if LIB[name] then
		GameAudio.sfx(LIB[name], { pitch = pitch })
		return
	end
	local def = SOUNDS[name]
	if not def then return end
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "UIFx_" .. name
		s.SoundId = def.id
		s.Volume = def.vol
		GameAudio.adopt(s, "SFX")
		s.Parent = SoundService
		cache[name] = s
	end
	s.PlaybackSpeed = def.speed * (pitch or 1)
	SoundService:PlayLocalSound(s)
end

-- Backdrop blur while any big window is open ---------------------------------
local open: { [Instance]: boolean } = {}
local blur: BlurEffect? = nil
local function refreshBlur()
	local n = 0
	for w in pairs(open) do
		if w.Parent and (w :: GuiObject).Visible then n += 1 else open[w] = nil end
	end
	if not blur or not blur.Parent then
		local b = Instance.new("BlurEffect")
		b.Name = "UIFxBlur"
		b.Size = 0
		b.Parent = Lighting
		blur = b
	end
	tw(blur :: BlurEffect, 0.25, { Size = n > 0 and 10 or 0 })
end
-- windows with a name: MusicDirector plays AudioLibrary.WindowSongs[title] while one is open
local named: { [GuiObject]: string } = {}
function U.nameWindow(w: GuiObject, title: string)
	named[w] = title
end
function U.openWindows(): { string }
	local list = {}
	for w, title in pairs(named) do
		local gui = w:FindFirstAncestorWhichIsA("ScreenGui")
		if not w.Parent then
			named[w] = nil
		elseif w.Visible and gui and gui.Enabled then
			table.insert(list, title)
		end
	end
	return list
end
function U.trackWindow(w: GuiObject)
	if w:GetAttribute("UIFxTracked") then return end
	w:SetAttribute("UIFxTracked", true)
	local function upd()
		local gui = w:FindFirstAncestorWhichIsA("ScreenGui")
		local visible = w.Visible and gui ~= nil and gui.Enabled
		if visible and not open[w] then
			open[w] = true
			U.sound("open")
		elseif not visible and open[w] then
			open[w] = nil
			U.sound("close")
		end
		refreshBlur()
	end
	w:GetPropertyChangedSignal("Visible"):Connect(upd)
	-- cutscenes and FullscreenGuard turn whole ScreenGuis off: the blur must follow that too
	local guiConn: RBXScriptConnection? = nil
	local function watchGui()
		if guiConn then guiConn:Disconnect(); guiConn = nil end
		local gui = w:FindFirstAncestorWhichIsA("ScreenGui")
		if gui then guiConn = gui:GetPropertyChangedSignal("Enabled"):Connect(upd) end
	end
	watchGui()
	w.AncestryChanged:Connect(function()
		if not w.Parent then
			if guiConn then guiConn:Disconnect(); guiConn = nil end
			open[w] = nil; refreshBlur()
		else
			watchGui(); upd()
		end
	end)
	if w.Visible then task.defer(upd) end
end

-- Camera shake ---------------------------------------------------------------
function U.shake(amp: number, dur: number)
	require(script.Parent:WaitForChild("CameraShake")).add(amp, dur)
end

-- UI particle burst (stars/sparks flying out of a point) ---------------------
function U.burst(parent: GuiObject, color: Color3, count: number?, center: UDim2?, zindex: number?)
	local n = count or 18
	for i = 1, n do
		local p = Instance.new("Frame")
		local sz = math.random(6, 14)
		p.AnchorPoint = Vector2.new(0.5, 0.5)
		p.Position = center or UDim2.fromScale(0.5, 0.5)
		p.Size = UDim2.fromOffset(sz, sz)
		p.Rotation = math.random(0, 90)
		p.BackgroundColor3 = (i % 3 == 0) and Color3.new(1, 1, 1) or color
		p.BorderSizePixel = 0
		p.ZIndex = zindex or (parent.ZIndex + 5)
		p.Parent = parent
		if i % 2 == 0 then
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = p
		end
		local a = (i / n) * math.pi * 2 + math.random() * 0.5
		local d = math.random(110, 260)
		local base = center or UDim2.fromScale(0.5, 0.5)
		local target = base + UDim2.fromOffset(math.cos(a) * d, math.sin(a) * d + 40)
		local t = 0.55 + math.random() * 0.45
		tw(p, t, { Position = target, Rotation = p.Rotation + math.random(-220, 220), BackgroundTransparency = 1, Size = UDim2.fromOffset(sz * 0.3, sz * 0.3) }, Enum.EasingStyle.Quart)
		task.delay(t + 0.05, function() p:Destroy() end)
	end
end

-- Expanding ring (shockwave) on a UI point -----------------------------------
function U.ring(parent: GuiObject, color: Color3, center: UDim2?, size: number?, zindex: number?)
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = center or UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromOffset(20, 20)
	r.BackgroundTransparency = 1
	r.ZIndex = zindex or (parent.ZIndex + 4)
	r.Parent = parent
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = r
	local s = Instance.new("UIStroke"); s.Color = color; s.Thickness = 6; s.Parent = r
	local big = size or 420
	tw(r, 0.6, { Size = UDim2.fromOffset(big, big) }, Enum.EasingStyle.Quart)
	tw(s, 0.6, { Thickness = 0, Transparency = 1 }, Enum.EasingStyle.Quad)
	task.delay(0.65, function() r:Destroy() end)
end

-- Gentle repeating scale pulse (badges, "NEW!", ready buttons) ---------------
function U.pulse(g: GuiObject, amount: number?, period: number?)
	local sc = g:FindFirstChild("PulseScale") :: UIScale?
	if not sc then
		local n = Instance.new("UIScale"); n.Name = "PulseScale"; n.Parent = g
		sc = n
	end
	local s = sc :: UIScale
	s.Scale = 1
	local t = TweenService:Create(s, TweenInfo.new(period or 0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1 + (amount or 0.08) })
	t:Play()
	return t
end

-- One-shot "punch" scale (number changed, item bought) ----------------------
function U.punch(g: GuiObject, amount: number?)
	local sc = g:FindFirstChild("PunchScale") :: UIScale?
	if not sc then
		local n = Instance.new("UIScale"); n.Name = "PunchScale"; n.Parent = g
		sc = n
	end
	local s = sc :: UIScale
	s.Scale = 1 + (amount or 0.12)
	tw(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Smoothly counting number label ---------------------------------------------
-- returns setter(value) ; format(value) -> string
function U.counter(lbl: TextLabel, format: (number) -> string, duration: number?)
	local nv = Instance.new("NumberValue")
	nv.Name = "CountValue"
	nv.Parent = lbl
	local first = true
	local current: Tween? = nil
	nv.Changed:Connect(function(v) lbl.Text = format(v) end)
	return function(value: number)
		if first or value ~= value or math.abs(value) == math.huge then
			first = false
			nv.Value = value
			lbl.Text = format(value)
			return
		end
		if current then current:Cancel() end
		current = TweenService:Create(nv, TweenInfo.new(duration or 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = value })
		;(current :: Tween):Play()
	end
end

-- Floating "+123" text rising out of a label ----------------------------------
function U.floatText(parent: GuiObject, text: string, color: Color3, pos: UDim2?)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0, 0.5)
	l.Position = pos or UDim2.new(0, 96, 0.5, 0)
	l.Size = UDim2.new(0.8, 0, 0.42, 0)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.TextColor3 = color
	l.ZIndex = parent.ZIndex + 5
	local s = Instance.new("UIStroke"); s.Thickness = 2; s.Color = color:Lerp(Color3.new(0, 0, 0), 0.7); s.Parent = l
	l.Parent = parent
	tw(l, 1.1, { Position = l.Position + UDim2.fromOffset(0, 46), TextTransparency = 1 }, Enum.EasingStyle.Quad)
	tw(s, 1.1, { Transparency = 1 })
	task.delay(1.15, function() l:Destroy() end)
end

return U
