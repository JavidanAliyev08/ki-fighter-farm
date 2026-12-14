-- Altyazı: ekranın aşağısında danışanın adı (rəngli) + yazı maşını effekti ilə mətn.
local TweenService = game:GetService("TweenService")

local Subtitles = {}
Subtitles.__index = Subtitles

function Subtitles.new(parent: Instance, speakerColors: { [string]: Color3 }?)
	local self = setmetatable({}, Subtitles)
	self.colors = speakerColors or {}
	self.seq = 0

	local holder = Instance.new("Frame")
	holder.Name = "Subtitles"
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 0.86, 0)
	holder.Size = UDim2.new(0.8, 0, 0.11, 0)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 30
	holder.Parent = parent
	self.holder = holder

	local who = Instance.new("TextLabel")
	who.Name = "Speaker"
	who.Size = UDim2.new(1, 0, 0.36, 0)
	who.BackgroundTransparency = 1
	who.Font = Enum.Font.GothamBlack
	who.TextScaled = true
	who.TextColor3 = Color3.new(1, 1, 1)
	who.TextTransparency = 1
	who.ZIndex = 31
	who.Parent = holder
	local ws = Instance.new("UIStroke")
	ws.Thickness = 2
	ws.Transparency = 1
	ws.Parent = who
	self.who, self.whoStroke = who, ws

	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.Position = UDim2.new(0, 0, 0.4, 0)
	line.Size = UDim2.new(1, 0, 0.6, 0)
	line.BackgroundTransparency = 1
	line.Font = Enum.Font.GothamBold
	line.TextScaled = true
	line.TextWrapped = true
	line.TextColor3 = Color3.fromRGB(245, 245, 250)
	line.TextTransparency = 1
	line.ZIndex = 31
	line.Parent = holder
	local ts = Instance.new("UITextSizeConstraint")
	ts.MaxTextSize = 30
	ts.Parent = line
	local ls = Instance.new("UIStroke")
	ls.Thickness = 2
	ls.Transparency = 1
	ls.Parent = line
	self.line, self.lineStroke = line, ls
	return self
end

local function fade(self, target: number, dur: number)
	local info = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(self.who, info, { TextTransparency = target }):Play()
	TweenService:Create(self.line, info, { TextTransparency = target }):Play()
	TweenService:Create(self.whoStroke, info, { Transparency = target }):Play()
	TweenService:Create(self.lineStroke, info, { Transparency = target }):Play()
end

-- göstər: who (ad), text, dur (san)
function Subtitles:show(who: string?, text: string, dur: number)
	self.seq += 1
	local my = self.seq
	self.who.Text = who or ""
	self.who.TextColor3 = (who and self.colors[who]) or Color3.new(1, 1, 1)
	self.line.Text = text
	self.line.MaxVisibleGraphemes = 0
	fade(self, 0, 0.2)
	-- yazı maşını (~45 hərf/san)
	task.spawn(function()
		local n = utf8.len(text) or #text
		local i = 0
		while i < n and self.seq == my do
			i += 2
			self.line.MaxVisibleGraphemes = i
			task.wait(1 / 22)
		end
		if self.seq == my then self.line.MaxVisibleGraphemes = -1 end
	end)
	task.delay(math.max(dur, 0.5), function()
		if self.seq == my then fade(self, 1, 0.35) end
	end)
end

function Subtitles:clear()
	self.seq += 1
	fade(self, 1, 0.2)
end

function Subtitles:destroy()
	self.seq += 1
	self.holder:Destroy()
end

return Subtitles
