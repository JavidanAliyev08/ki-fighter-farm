-- ModuleScript: ReplicatedStorage/Shared/Cutscene/MiniCutscene (client only)
-- Short event intros (BeerusCutscene / FriezaCutscene): camera via CameraDirector, letterbox bars, speaker subtitle with
-- typewriter text, SKIP button, flash, screen shake, hides the other ScreenGuis + CoreGui and freezes the character.
--   MiniCutscene.canPlay() -> bool         (false in boss fights, Tower, Time Chamber, ToP, other cutscenes, open windows)
--   local cs = MiniCutscene.start(owner)   -> nil when the camera is taken
--   cs:cam(cframe, fov?, target?)  (target: decor between the camera and it is hidden locally)  cs:say(speaker, text, color, holdSecs)  cs:flash(color, secs)  cs:shake(amp, secs)
--   cs.skipped / cs.alive   cs:finish()
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CameraDirector = require(Shared:WaitForChild("CameraDirector"))
local LocalStage = require(Shared:WaitForChild("LocalStage"))

local M = {}
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local running = false

function M.canPlay(): boolean
	if running then return false end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	for _, a in ipairs({ "LegendaryState", "BlackGokuState", "InTimeChamber", "KFF_InCosmos", "InCutscene", "CutsceneWalk" }) do
		if player:GetAttribute(a) then return false end
	end
	if player:GetAttribute("ToP") then return false end
	local tower = player.PlayerGui:FindFirstChild("TowerBattle")
	if tower and tower:IsA("ScreenGui") and tower.Enabled then return false end
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom then return false end
	if CameraDirector.busy() or LocalStage.isOpen() then return false end
	return true
end

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local CS = {}
CS.__index = CS

function M.start(owner: string)
	if not M.canPlay() then return nil end
	local self = setmetatable({ alive = true, skipped = false, shakeAmp = 0, shakeUntil = 0, cf = CFrame.new(), fov = 70, faded = {}, keep = {} }, CS)
	self.shot = CameraDirector.push(owner, 50, function()
		self.skipped = true
	end)
	if not self.shot then return nil end
	running = true
	local cam = workspace.CurrentCamera
	self.cf, self.fov = cam.CFrame, cam.FieldOfView

	-- other GUIs off (re-checked every frame: some scripts switch themselves back on)
	local gui = Instance.new("ScreenGui")
	gui.Name = "KFF_MiniCutscene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 90
	self.gui = gui
	self.hidden = {}
	local function hideGuis()
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
				g.Enabled = false
				table.insert(self.hidden, g)
			end
		end
	end
	hideGuis()
	self.coreWas = {}
	for _, ct in ipairs({ Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }) do
		local ok, en = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, ct)
		self.coreWas[ct] = ok and en
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, false)
	end

	-- letterbox
	local function bar(top: boolean): Frame
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0, top and 1 or 0)
		f.Position = UDim2.fromScale(0, top and 0 or 1)
		f.Size = UDim2.fromScale(1, 0.12)
		f.ZIndex = 5
		f.Parent = gui
		tween(f, 0.6, { AnchorPoint = Vector2.new(0, top and 0 or 1) }, Enum.EasingStyle.Quint)
		return f
	end
	self.top, self.bottom = bar(true), bar(false)

	-- subtitle (speaker name + typewriter line), sits on the lower bar
	local sub = Instance.new("Frame")
	sub.BackgroundTransparency = 1
	sub.AnchorPoint = Vector2.new(0.5, 1)
	sub.Position = UDim2.new(0.5, 0, 1, -18)
	sub.Size = UDim2.new(0.8, 0, 0, 74)
	sub.ZIndex = 6
	sub.Parent = gui
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 26)
	name.Font = FONT
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextTransparency = 1
	name.ZIndex = 6
	name.Parent = sub
	local nameStroke = Instance.new("UIStroke")
	nameStroke.Thickness = 2
	nameStroke.Transparency = 1
	nameStroke.Parent = name
	local line = Instance.new("TextLabel")
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromOffset(0, 30)
	line.Size = UDim2.new(1, 0, 0, 40)
	line.Font = FONT
	line.TextScaled = true
	line.TextColor3 = Color3.new(1, 1, 1)
	line.Text = ""
	line.ZIndex = 6
	line.Parent = sub
	local lineStroke = Instance.new("UIStroke")
	lineStroke.Thickness = 2.5
	lineStroke.Parent = line
	self.nameLabel, self.nameStroke, self.lineLabel = name, nameStroke, line

	-- full-screen flash
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 4
	flash.Parent = gui
	self.flashFrame = flash

	-- SKIP
	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -16, 0, 14)
	skip.Size = UDim2.fromOffset(96, 34)
	skip.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
	skip.BackgroundTransparency = 0.25
	skip.Font = FONT
	skip.TextScaled = true
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.Text = "SKIP ▶"
	skip.ZIndex = 7
	skip.Parent = gui
	Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 8)
	do
		local p = Instance.new("UIPadding")
		p.PaddingTop, p.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
		p.Parent = skip
	end
	skip.Activated:Connect(function()
		self.skipped = true
	end)
	gui.Parent = player.PlayerGui

	-- freeze the character where it stands
	local char = player.Character
	self.hrp = char and char:FindFirstChild("HumanoidRootPart")
	if self.hrp then
		self.hrpAnchored = self.hrp.Anchored
		self.hrp.Anchored = true
	end
	player:SetAttribute("InCutscene", true)

	-- camera writer (+ shake) runs after CameraDirector picks up shot.cf
	self.conn = RunService.RenderStepped:Connect(function()
		hideGuis()
		local cf = self.cf
		local now = os.clock()
		if now < self.shakeUntil then
			local k = (self.shakeUntil - now) / math.max(0.01, self.shakeLen)
			local a = self.shakeAmp * k
			cf = cf * CFrame.Angles(math.noise(now * 18, 1) * a * 0.02, math.noise(now * 18, 2) * a * 0.02, math.noise(now * 18, 3) * a * 0.012)
				+ Vector3.new(math.noise(now * 21, 4), math.noise(now * 21, 5), 0) * a * 0.15
		end
		self.shot:set(cf, self.fov)
		if self.target then self:clearView(cf.Position, self.target) end
	end)
	return self
end

-- models of the scene itself (never hidden by clearView)
function CS:keepVisible(inst: Instance)
	table.insert(self.keep, inst)
end

-- hides (locally) small decor parts between the camera and the target: lamp wires, flags, trees
function CS:clearView(from: Vector3, to: Vector3)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = table.clone(self.keep)
	for p in pairs(self.faded) do table.insert(ex, p) end
	for _, pl in ipairs(Players:GetPlayers()) do if pl.Character then table.insert(ex, pl.Character) end end
	rp.FilterDescendantsInstances = ex
	-- both ways: a cast that starts inside a part (camera in a tree trunk) does not see it
	for _, seg in ipairs({ { from, to - from }, { to, from - to } }) do
		for _ = 1, 6 do
			local hit = workspace:Spherecast(seg[1], 1.2, seg[2], rp)
			if not hit or not hit.Instance:IsA("BasePart") then break end
			local part = hit.Instance :: BasePart
			if part.Size.Magnitude > 160 or part:IsA("Terrain") then break end -- the ground / big buildings stay
			self.faded[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
			rp:AddToFilter(part)
		end
	end
	-- anything the camera sits inside
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = rp.FilterDescendantsInstances
	for _, part in ipairs(workspace:GetPartBoundsInRadius(from, 1.5, op)) do
		if part.Size.Magnitude <= 160 and not self.faded[part] then
			self.faded[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	end
end

function CS:cam(cf: CFrame, fov: number?, target: Vector3?)
	self.cf = cf
	if fov then self.fov = fov end
	self.target = target
end

function CS:shake(amp: number, secs: number)
	self.shakeAmp = amp
	self.shakeLen = secs
	self.shakeUntil = os.clock() + secs
end

function CS:flash(color: Color3?, secs: number?)
	local f = self.flashFrame
	f.BackgroundColor3 = color or Color3.new(1, 1, 1)
	f.BackgroundTransparency = 0
	tween(f, secs or 0.5, { BackgroundTransparency = 1 })
end

-- types the line out; the caller waits for it (returns at once, text keeps typing in the background)
function CS:say(speaker: string, text: string, color: Color3, hold: number?)
	local seq = (self.saySeq or 0) + 1
	self.saySeq = seq
	self.nameLabel.Text = speaker
	self.nameLabel.TextColor3 = color
	self.nameLabel.TextTransparency = 0
	self.nameStroke.Transparency = 0
	self.lineLabel.Text = text
	self.lineLabel.MaxVisibleGraphemes = 0
	self.lineLabel.TextTransparency = 0
	task.spawn(function()
		local n = utf8.len(text) or #text
		for i = 1, n do
			if self.saySeq ~= seq or not self.alive then return end
			self.lineLabel.MaxVisibleGraphemes = i
			task.wait(0.035)
		end
		self.lineLabel.MaxVisibleGraphemes = -1
		task.wait(hold or 2)
		if self.saySeq == seq and self.alive then
			tween(self.lineLabel, 0.3, { TextTransparency = 1 })
			tween(self.nameLabel, 0.3, { TextTransparency = 1 })
		end
	end)
end

-- waits up to secs, returns early (true) when skipped / camera lost
function CS:wait(secs: number): boolean
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		if self.skipped or not self.alive then return true end
		RunService.RenderStepped:Wait()
	end
	return self.skipped
end

function CS:finish()
	if not self.alive then return end
	self.alive = false
	running = false
	if self.conn then self.conn:Disconnect() end
	if self.shot then self.shot:release() end
	for part, was in pairs(self.faded) do
		if part.Parent then part.LocalTransparencyModifier = was end
	end
	if self.hrp and self.hrp.Parent then self.hrp.Anchored = self.hrpAnchored and true or false end
	player:SetAttribute("InCutscene", nil)
	for _, g in ipairs(self.hidden) do
		if g.Parent then g.Enabled = true end
	end
	for ct, was in pairs(self.coreWas) do
		if was then pcall(StarterGui.SetCoreGuiEnabled, StarterGui, ct, true) end
	end
	local gui = self.gui
	tween(self.top, 0.4, { AnchorPoint = Vector2.new(0, 1) })
	tween(self.bottom, 0.4, { AnchorPoint = Vector2.new(0, 0) })
	task.delay(0.45, function() gui:Destroy() end)
end

return M
