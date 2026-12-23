-- ModuleScript: ReplicatedStorage/Shared/Spectate (client only)
-- Watch one of your fighters up close while its theme song plays (Inventory > "👁 Spectate").
--   Spectate.open(list, startUid, onClose?) -> ok, message     list = { { uid = string, item = {...} }, ... }
-- A fighter on your farm is filmed on its pad; a fighter in the bag stands on the private LocalStage.
-- Drag = turn, wheel / pinch = zoom, ◀ ▶ (arrow keys, bumpers) = next fighter, ✕ (X, B) = back.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = script.Parent
local Config = require(Shared:WaitForChild("GameConfig"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local CameraDirector = require(Shared:WaitForChild("CameraDirector"))
local LocalStage = require(Shared:WaitForChild("LocalStage"))
local ButtonStyle = require(Shared:WaitForChild("ButtonStyle"))
local PanelStyle = require(Shared:WaitForChild("PanelStyle"))
local MiniCutscene = require(Shared:WaitForChild("Cutscene"):WaitForChild("MiniCutscene"))

local Spectate = {}
local player = Players.LocalPlayer
local V = Vector3.new
local FONT = Enum.Font.FredokaOne
local WHITE = Color3.new(1, 1, 1)
local active: any = nil

local function padModel(uid: string): Model?
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in ipairs(plots and plots:GetChildren() or {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local pads = plot:FindFirstChild("Pads")
			for _, pad in ipairs(pads and pads:GetChildren() or {}) do
				local holder = pad:FindFirstChild("Fighter")
				if holder and holder:GetAttribute("Uid") == uid then return holder:FindFirstChildWhichIsA("Model") end
			end
		end
	end
	return nil
end

local function label(parent: Instance, size: UDim2, pos: UDim2, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font, l.TextScaled, l.TextColor3 = FONT, true, color
	l.Size, l.Position = size, pos
	l.Parent = parent
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Parent = l
	return l
end

local function button(parent: Instance, text: string, size: UDim2, pos: UDim2, anchor: Vector2, color: Color3, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Font, b.TextScaled, b.TextColor3 = FONT, true, WHITE
	b.Text, b.Size, b.Position, b.AnchorPoint, b.BackgroundColor3 = text, size, pos, anchor, color
	b.Parent = parent
	ButtonStyle.apply(b, color)
	b.Activated:Connect(fn)
	return b
end

function Spectate.isOpen(): boolean
	return active ~= nil
end

function Spectate.close()
	local s = active
	if not s then return end
	active = nil
	for _, c in ipairs(s.conns) do c:Disconnect() end
	GameAudio.music("spectate", nil, { fade = 1 })
	if s.shot then s.shot:release() end
	if s.stage then s.stage:close() end
	s.gui:Destroy()
	for g in pairs(s.hidden) do
		if g.Parent then g.Enabled = true end
	end
	if s.root and s.root.Parent then s.root.Anchored = false end
	if s.onClose then s.onClose() end
end

function Spectate.open(list: { any }, startUid: string, onClose: (() -> ())?): (boolean, string?)
	if active or #list == 0 then return false, nil end
	if not MiniCutscene.canPlay() then return false, "You can't spectate right now" end
	local s: any = { conns = {}, hidden = {}, onClose = nil, index = 1, yaw = 0.35, pitch = 0.12, dist = 13, spin = true }
	for i, e in ipairs(list) do
		if e.uid == startUid then s.index = i end
	end
	s.shot = CameraDirector.push("Spectate", 6, function()
		if active == s then
			s.onClose = nil -- a cutscene, a fight or a respawn took over: do not reopen the window
			Spectate.close()
		end
	end)
	if not s.shot then return false, "The camera is busy" end
	active = s

	local gui = Instance.new("ScreenGui")
	gui.Name = "KFF_Spectate"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	s.gui = gui
	local function hideHud()
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.Name ~= "TouchGui" then
				g.Enabled = false
				s.hidden[g] = true
			end
		end
	end
	hideHud()

	-- bottom bar: ◀  name / info / song  ▶
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -18)
	bar.Size = UDim2.new(0.94, 0, 0, 104)
	bar.Parent = gui
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(560, 104)
	cap.Parent = bar
	PanelStyle.panel(bar, Color3.fromRGB(110, 120, 200), 16)
	local name = label(bar, UDim2.new(1, -152, 0, 36), UDim2.fromOffset(76, 8), WHITE)
	local info = label(bar, UDim2.new(1, -152, 0, 20), UDim2.fromOffset(76, 47), Color3.fromRGB(210, 210, 230))
	local song = label(bar, UDim2.new(1, -152, 0, 20), UDim2.fromOffset(76, 74), Color3.fromRGB(255, 220, 110))

	local model: Model? = nil
	local actor: any = nil
	local focus, size = V(0, 0, 0), 6
	local rise = 0 -- the pivot of a fighter is at its feet, the camera looks at its chest
	local front = V(0, 0, -1)
	local moveBtn: TextButton

	local function show(step: number)
		s.index = (s.index - 1 + step) % #list + 1
		local e = list[s.index]
		local item = e.item
		local f = Config.FighterById[item.id]
		local rarity = f and Config.RarityById[f.rarity]
		local color = rarity and rarity.color or WHITE
		if s.stage then s.stage:close() s.stage = nil end
		actor = nil
		model = padModel(e.uid)
		local placed = model ~= nil
		if model then
			front = model:GetPivot().LookVector
			size = math.clamp(model:GetExtentsSize().Y, 5, 12)
			rise = math.clamp(model:GetBoundingBox().Position.Y - model:GetPivot().Position.Y, 0, size * 0.6)
			focus = model:GetPivot().Position + V(0, rise, 0)
		else
			s.stage = LocalStage.open(color, 0.45)
			actor = s.stage and s.stage:spawn(item.id, item, s.stage.Floor)
			if actor then
				model = actor.model
				size = math.clamp((model :: Model):GetExtentsSize().Y, 5, 12)
				focus = s.stage.Floor.Position + V(0, size * 0.5, 0)
				front = s.stage.Floor.LookVector
				actor:play("PowerUp", { rate = 0.85 })
			end
		end
		s.dist = size * 2
		s.yaw, s.pitch, s.spin = placed and 0.35 or -0.6, placed and 0.32 or 0.08, true
		moveBtn.Visible = actor ~= nil
		name.Text = f and f.name or tostring(item.id)
		name.TextColor3 = color
		info.Text = ("%s  •  Lv.%d  •  [%s]  •  %s"):format(f and f.rarity or "?", item.level or 1, item.rank or "E", placed and "On your farm" or "In your bag")
		GameAudio.music("spectate", GameAudio.Lib.ThemeOf(item.id), { fade = 0.8 })
	end

	button(bar, "◀", UDim2.fromOffset(56, 56), UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5), Color3.fromRGB(80, 90, 160), function() show(-1) end)
	button(bar, "▶", UDim2.fromOffset(56, 56), UDim2.new(1, -10, 0.5, 0), Vector2.new(1, 0.5), Color3.fromRGB(80, 90, 160), function() show(1) end)
	button(gui, "Exit", UDim2.fromOffset(110, 42), UDim2.new(1, -18, 0, 62), Vector2.new(1, 0), Color3.fromRGB(200, 70, 70), Spectate.close)
	local function move()
		if not actor or not s.stage then return end
		local target = (s.stage.Floor * CFrame.new(0, size * 0.5, -9)).Position
		local none = function() end
		if not actor:ability(target, none, none) then actor:attack(target, none, none) end
	end
	moveBtn = button(gui, "⚔ Show Move", UDim2.fromOffset(150, 42), UDim2.new(1, -18, 0, 112), Vector2.new(1, 0), Color3.fromRGB(210, 130, 40), move)
	gui.Parent = player.PlayerGui

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and not root.Anchored then
		root.Anchored = true
		s.root = root
	end

	show(0)

	-- turn and zoom
	local drag: InputObject? = nil
	local last = Vector2.zero
	local function on(sig: RBXScriptSignal, fn)
		table.insert(s.conns, sig:Connect(fn))
	end
	on(UserInputService.InputBegan, function(input, processed)
		if processed then return end
		local t, k = input.UserInputType, input.KeyCode
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.Touch then
			if not drag then
				drag, last, s.spin = input, Vector2.new(input.Position.X, input.Position.Y), false
			end
		elseif k == Enum.KeyCode.Left or k == Enum.KeyCode.ButtonL1 then
			show(-1)
		elseif k == Enum.KeyCode.Right or k == Enum.KeyCode.ButtonR1 then
			show(1)
		elseif k == Enum.KeyCode.X or k == Enum.KeyCode.ButtonB then
			Spectate.close()
		end
	end)
	on(UserInputService.InputChanged, function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			s.dist -= input.Position.Z * 1.5
		elseif drag and (input == drag or (drag.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			local d = p - last
			last = p
			s.yaw -= d.X * 0.008
			s.pitch += d.Y * 0.006
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 and input.Position.Magnitude > 0.2 then
			s.stick = input.Position
			s.spin = false
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			s.stick = nil
		end
	end)
	on(UserInputService.InputEnded, function(input)
		if input == drag then drag = nil end
	end)
	local pinchFrom = 0
	on(UserInputService.TouchPinch, function(_, scale: number, _, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then pinchFrom = s.dist end
		drag = nil
		s.dist = pinchFrom / math.max(scale, 0.1)
	end)

	local nextCheck = 0
	on(RunService.PreRender, function(dt: number)
		local now = os.clock()
		if now >= nextCheck then
			nextCheck = now + 0.4
			hideHud()
			local e = list[s.index]
			if not s.stage and (not model or not model.Parent) then model = padModel(e.uid) end -- rebuilt on a level-up
			local playing = GameAudio.nowPlaying()
			song.Text = playing and ("🎵 " .. playing) or ""
		end
		if s.spin then s.yaw += dt * 0.18 end
		if s.stick then
			s.yaw -= s.stick.X * dt * 2.2
			s.pitch -= s.stick.Y * dt * 1.4
		end
		s.pitch = math.clamp(s.pitch, -0.05, 1.1)
		s.dist = math.clamp(s.dist, size * 0.9, size * 4)
		if model and model.Parent and not s.stage then
			focus = focus:Lerp(model:GetPivot().Position + V(0, rise, 0), 1 - math.exp(-6 * dt)) -- it dashes around while it fights
		end
		local base = CFrame.lookAt(focus, focus + V(front.X, 0, front.Z))
		local eye = base * CFrame.Angles(0, s.yaw, 0) * CFrame.Angles(s.pitch, 0, 0) * CFrame.new(0, 0, -s.dist)
		s.shot:set(CFrame.lookAt(eye.Position, focus), 55)
	end)
	s.onClose = onClose
	return true, nil
end

return Spectate
