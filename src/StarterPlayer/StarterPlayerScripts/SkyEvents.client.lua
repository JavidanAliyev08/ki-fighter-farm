-- src-managed: Ki Fighter Farm - sky event visuals + banner (local)
-- Reads workspace attrs SKY_* (SkyEvents.server.lua). Uses its own ColorCorrection + local sky parts only,
-- so it never fights other Lighting scripts. Hidden inside the Time Chamber.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("SkyEventConfig"))

local V = Vector3.new
local function now() return workspace:GetServerTimeNow() end

-- Colour grade ---------------------------------------------------------------
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "SkyEventCC"
cc.Enabled = true
cc.TintColor = Color3.new(1, 1, 1)
cc.Parent = Lighting

-- Local sky objects (follow the camera, far away) ------------------------------
local folder = Instance.new("Folder")
folder.Name = "_SkyEvent"
folder.Parent = workspace

local function skyPart(color: Color3, size: number, transparency: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = V(size, size, size)
	p.Transparency = transparency
	p.Parent = folder
	return p
end

local bodies = {} -- { part, offset }
local meteors = {}
local active: string? = nil

local function clearSky()
	for _, b in ipairs(bodies) do b.p:Destroy() end
	table.clear(bodies)
	for _, m in ipairs(meteors) do m.p:Destroy() end
	table.clear(meteors)
end

local function buildSky(e)
	clearSky()
	if e.id == "FullMoon" then
		table.insert(bodies, { p = skyPart(Color3.fromRGB(255, 245, 215), 120, 0), off = V(-260, 380, -700) })
		table.insert(bodies, { p = skyPart(Color3.fromRGB(255, 240, 200), 170, 0.85), off = V(-260, 380, -705) })
	elseif e.id == "NamekSun" then
		for i, o in ipairs({ V(-320, 330, -650), V(0, 420, -720), V(330, 350, -640) }) do
			table.insert(bodies, { p = skyPart(Color3.fromRGB(255, 255, 220), 60 + i * 6, 0), off = o })
			table.insert(bodies, { p = skyPart(Color3.fromRGB(140, 255, 170), 110 + i * 8, 0.8), off = o + V(0, 0, -4) })
		end
	elseif e.id == "KiStorm" then
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2
			table.insert(bodies, { p = skyPart(Color3.fromRGB(120, 90, 230), 260, 0.86), off = V(math.cos(a) * 500, 320 + i * 12, math.sin(a) * 500) })
		end
	end
end

-- Lightning flash (Ki Storm) ------------------------------------------------------
local thunder = Instance.new("Sound")
thunder.SoundId = "rbxasset://sounds/HalloweenThunder.wav"
thunder.Volume = 0.35
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameAudio")).adopt(thunder, "SFX")
thunder.Parent = SoundService
local function flash(col: Color3)
	cc.Brightness = 0.35
	cc.TintColor = Color3.new(1, 1, 1):Lerp(col, 0.3)
	local e = C.ById[active or ""]
	if e then
		TweenService:Create(cc, TweenInfo.new(0.35), { Brightness = e.bright, TintColor = e.tint }):Play()
	end
	task.delay(math.random() * 0.6 + 0.2, function() SoundService:PlayLocalSound(thunder) end)
end

-- Meteors (Meteor Shower) ----------------------------------------------------------
local function spawnMeteor(focus: Vector3)
	local p = skyPart(Color3.fromRGB(255, 150, 70), 3.2, 0)
	local a0 = Instance.new("Attachment"); a0.Position = V(0, 1.4, 0); a0.Parent = p
	local a1 = Instance.new("Attachment"); a1.Position = V(0, -1.4, 0); a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Lifetime = 0.6
	tr.LightEmission = 1
	tr.FaceCamera = true
	tr.Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 90, 30))
	tr.Transparency = NumberSequence.new(0, 1)
	tr.Parent = p
	local from = focus + V(math.random(-260, 260), 260, math.random(-260, 260))
	local to = from + V(math.random(-160, 160), -330, math.random(-160, 160))
	table.insert(meteors, { p = p, from = from, to = to, t0 = os.clock(), dur = 1.4 + math.random() * 0.8 })
end

-- Banner -------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "SkyEventUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 12
gui.Parent = player:WaitForChild("PlayerGui")

local pill = Instance.new("Frame")
-- top-right: the top centre already holds the base/sell travel bar
pill.AnchorPoint = Vector2.new(1, 0)
pill.Position = UDim2.new(1, -12, 0, 8)
pill.Size = UDim2.fromOffset(300, 40)
pill.BackgroundColor3 = Color3.fromRGB(28, 22, 46)
pill.BackgroundTransparency = 0.1
pill.Visible = false
pill.Parent = gui
Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)
local pillStroke = Instance.new("UIStroke"); pillStroke.Thickness = 2.5; pillStroke.Parent = pill
local pillScale = Instance.new("UIScale"); pillScale.Parent = pill
local pillText = Instance.new("TextLabel")
pillText.BackgroundTransparency = 1
pillText.Size = UDim2.new(1, -20, 1, -8)
pillText.Position = UDim2.fromOffset(10, 4)
pillText.Font = Enum.Font.FredokaOne
pillText.TextScaled = true
pillText.TextColor3 = Color3.new(1, 1, 1)
pillText.RichText = true
pillText.Parent = pill
local pts = Instance.new("UIStroke"); pts.Thickness = 1.5; pts.Parent = pillText

local big = Instance.new("TextLabel")
big.AnchorPoint = Vector2.new(0.5, 0.5)
big.Position = UDim2.fromScale(0.5, 0.3)
big.Size = UDim2.new(0.7, 0, 0, 70)
big.BackgroundTransparency = 1
big.Font = Enum.Font.FredokaOne
big.TextScaled = true
big.TextTransparency = 1
big.Parent = gui
local bigStroke = Instance.new("UIStroke"); bigStroke.Thickness = 3.5; bigStroke.Transparency = 1; bigStroke.Parent = big
local bigScale = Instance.new("UIScale"); bigScale.Parent = big
local sub = Instance.new("TextLabel")
sub.AnchorPoint = Vector2.new(0.5, 0)
sub.Position = UDim2.new(0.5, 0, 0.3, 40)
sub.Size = UDim2.new(0.6, 0, 0, 30)
sub.BackgroundTransparency = 1
sub.Font = Enum.Font.FredokaOne
sub.TextScaled = true
sub.TextColor3 = Color3.new(1, 1, 1)
sub.TextTransparency = 1
sub.Parent = gui
local subStroke = Instance.new("UIStroke"); subStroke.Thickness = 2; subStroke.Transparency = 1; subStroke.Parent = sub

local function announce(e)
	big.Text = e.icon .. "  " .. string.upper(e.name) .. "  " .. e.icon
	big.TextColor3 = e.color
	bigStroke.Color = e.color:Lerp(Color3.new(0, 0, 0), 0.75)
	sub.Text = e.desc .. "   x" .. e.mult .. " Ki for everyone"
	bigScale.Scale = 2.2
	big.TextTransparency, bigStroke.Transparency = 0, 0
	sub.TextTransparency, subStroke.Transparency = 0, 0
	TweenService:Create(bigScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(3.2, function()
		local info = TweenInfo.new(0.6)
		TweenService:Create(big, info, { TextTransparency = 1 }):Play()
		TweenService:Create(bigStroke, info, { Transparency = 1 }):Play()
		TweenService:Create(sub, info, { TextTransparency = 1 }):Play()
		TweenService:Create(subStroke, info, { Transparency = 1 }):Play()
	end)
end

local function fmtTime(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- State ----------------------------------------------------------------------------
local function apply(id: string?)
	local e = id and C.ById[id] or nil
	if e then
		active = e.id
		buildSky(e)
		TweenService:Create(cc, TweenInfo.new(2), { TintColor = e.tint, Saturation = e.sat, Brightness = e.bright }):Play()
		pill.Visible = true
		pillStroke.Color = e.color
		pillScale.Scale = 0.4
		TweenService:Create(pillScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		announce(e)
	else
		active = nil
		clearSky()
		TweenService:Create(cc, TweenInfo.new(2), { TintColor = Color3.new(1, 1, 1), Saturation = 0, Brightness = 0 }):Play()
		pill.Visible = false
	end
end

local function current(): string?
	local id = workspace:GetAttribute("SKY_Event")
	if id and id ~= "" and now() < (workspace:GetAttribute("SKY_Until") or 0) then return id end
	return nil
end

workspace:GetAttributeChangedSignal("SKY_Event"):Connect(function() apply(current()) end)
task.defer(function() apply(current()) end)

local nextFlash, nextMeteor = 0, 0
RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local hidden = player:GetAttribute("InTimeChamber") == true
	local wantParent = if hidden then nil else workspace
	if folder.Parent ~= wantParent then folder.Parent = wantParent end
	if cc.Enabled == hidden then cc.Enabled = not hidden end
	if not active then return end
	local e = C.ById[active]
	local camPos = cam.CFrame.Position
	for _, b in ipairs(bodies) do
		b.p.CFrame = CFrame.new(camPos + b.off)
	end
	local left = (workspace:GetAttribute("SKY_Until") or 0) - now()
	pillText.Text = string.format('%s <font color="#%s">%s</font>  x%s Ki  •  %s', e.icon, e.color:ToHex(), e.name, tostring(e.mult), fmtTime(left))
	local t = os.clock()
	if active == "KiStorm" and t >= nextFlash and not hidden then
		nextFlash = t + 4 + math.random() * 6
		flash(e.color)
	end
	if active == "MeteorShower" and t >= nextMeteor and not hidden then
		nextMeteor = t + 0.35 + math.random() * 0.5
		spawnMeteor(camPos)
	end
	for i = #meteors, 1, -1 do
		local m = meteors[i]
		local k = (t - m.t0) / m.dur
		if k >= 1 then
			m.p:Destroy()
			table.remove(meteors, i)
		else
			m.p.CFrame = CFrame.new(m.from:Lerp(m.to, k))
		end
	end
end)
