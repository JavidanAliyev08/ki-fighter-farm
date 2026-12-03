-- LocalScript: StarterPlayer/StarterPlayerScripts/BlackGokuAnnounce (yalnız client)
-- Goku Black çağırılanda bütün serverə epik anons (Remotes.BlackGokuAnnounce { by, endsAt }):
--   çəhrayı ekran çaxması -> ekranın ortasında açılan qara zolaq, kənarlarında axan neon xətlər, titrəyərək böyüyən
--   "GOKU BLACK HAS DESCENDED", kim çağırdı, "Press GO in Events to fight" + canlı geri sayım (boss 15 dəq qalır).
-- Artıq döyüşdə olanlara göstərilmir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Announce = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BlackGokuAnnounce") :: RemoteEvent

local RGB = Color3.fromRGB
local ROSE, VIOLET, WHITE = RGB(255, 80, 190), RGB(150, 60, 230), Color3.new(1, 1, 1)

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in pairs(props) do (o :: any)[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Enum.Font.GothamBlack, TextColor3 = WHITE }, parent)
	for k, v in pairs(props) do (l :: any)[k] = v end
	return l
end

local gui = new("ScreenGui", { Name = "BlackGokuAnnounce", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 80, Enabled = false }, player:WaitForChild("PlayerGui"))
local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = ROSE, BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)

local band = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(1, 0), BackgroundColor3 = RGB(8, 2, 14),
	BackgroundTransparency = 0.12, BorderSizePixel = 0, ClipsDescendants = true }, gui)
new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.8, 0),
	NumberSequenceKeypoint.new(1, 0.9) }) }, band)
-- üst / alt axan neon xətlər
local lines = {}
for i, y in ipairs({ 0, 1 }) do
	local l = new("Frame", { AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, band)
	lines[i] = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, VIOLET), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, ROSE) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, l)
end

local small = text(band, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromScale(0.6, 0.13), Font = Enum.Font.Oswald,
	TextColor3 = RGB(255, 170, 225), Text = "⚠  THE CALAMITY FROM THE FUTURE  ⚠" })
local title = text(band, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.86, 0.36), Text = "GOKU BLACK HAS DESCENDED" })
new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(0.55, RGB(255, 150, 220)),
	ColorSequenceKeypoint.new(1, VIOLET) }) }, title)
local titleStroke = new("UIStroke", { Thickness = 3, Color = RGB(40, 0, 40) }, title)
local titleScale = new("UIScale", {}, title)
local by = text(band, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.7, 0.12), Font = Enum.Font.GothamMedium,
	TextColor3 = RGB(235, 225, 245), Text = "" })
local cta = text(band, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromScale(0.7, 0.13), Font = Enum.Font.GothamBold,
	TextColor3 = RGB(255, 225, 120), Text = "" })
new("UIStroke", { Thickness = 1.5, Color = RGB(30, 10, 0) }, cta)

local showUntil, endsAt, t0 = 0, 0, 0

local function clock(s: number): string
	s = math.max(0, math.floor(s))
	return ("%d:%02d"):format(s // 60, s % 60)
end

Announce.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then return end
	-- artıq döyüşdə olanlar / ritualı edib kratera aparılanlar (kosmosda) görmür
	if player:GetAttribute("BlackGokuState") == "Fight" or player:GetAttribute("KFF_InCosmos") == true then return end
	endsAt = tonumber(data.endsAt) or (workspace:GetServerTimeNow() + 900)
	by.Text = tostring(data.by or "A mortal") .. " gathered the Dragon Balls and summoned him..."
	t0 = os.clock()
	showUntil = t0 + 7
	gui.Enabled = true
	flash.BackgroundTransparency = 0.25
	TweenService:Create(flash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
	band.Size = UDim2.fromScale(1, 0)
	TweenService:Create(band, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 0.26) }):Play()
	titleScale.Scale = 2.2
	TweenService:Create(titleScale, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)

RunService.RenderStepped:Connect(function()
	if not gui.Enabled then return end
	local t = os.clock()
	if t >= showUntil then
		if band.Size.Y.Scale > 0 and not band:GetAttribute("Closing") then
			band:SetAttribute("Closing", true)
			local tw = TweenService:Create(band, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(1, 0) })
			tw.Completed:Connect(function()
				band:SetAttribute("Closing", nil)
				if os.clock() >= showUntil then gui.Enabled = false end
			end)
			tw:Play()
		end
		return
	end
	local u = t - t0
	for i, g in ipairs(lines) do
		g.Offset = Vector2.new(((u * 0.8 + i * 0.5) % 2) - 1, 0)
	end
	-- girişdə titrəyir, sonra yavaş nəfəs alır
	local amp = math.max(0, 1 - u / 0.8) * 6
	title.Position = UDim2.new(0.5, math.noise(u * 40, 1) * amp, 0.44, math.noise(u * 40, 2) * amp)
	title.Rotation = math.noise(u * 30, 3) * amp * 0.3
	titleStroke.Color = RGB(40, 0, 40):Lerp(ROSE, 0.25 + 0.25 * math.sin(u * 5))
	cta.Text = ("Press GO in Events to fight him  •  %s left"):format(clock(endsAt - workspace:GetServerTimeNow()))
	small.TextTransparency = 0.15 * (0.5 + 0.5 * math.sin(u * 6))
end)
