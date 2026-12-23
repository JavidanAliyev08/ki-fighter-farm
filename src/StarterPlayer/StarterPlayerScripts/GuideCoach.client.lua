-- LocalScript: StarterPlayer/StarterPlayerScripts/GuideCoach
-- New-player guide that waits for the player, not for a timer (texts: Shared/GuideConfig).
-- 1) First capsule: the screen dims a little and only the next button shines: Inventory -> Capsules tab -> Place. Then hatching.
--    The dark area never blocks clicks, X skips. 2) One-time hint card for a new window or place.
-- 3) Milestones (GuideConfig.Milestones): Tower, Training Yard, Skill Tree ... explained when the player needs them the first time.
-- Only one card is on screen: capsule > milestone > hint. Free cards look for a place where they cover nothing (freeSpot).
-- Admin test: local player attribute GuideTest = milestone id.
-- Player attribute GuideBusy = a guide step is on screen (MentorTips and the Daily popup wait for it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Guide = require(Shared:WaitForChild("GuideConfig"))
local UIFx = require(Shared:WaitForChild("UIFx"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestFn = Remotes:WaitForChild("Request")

local GOLD = Color3.fromRGB(255, 215, 70)
local INK = Color3.fromRGB(16, 17, 34)
local DIM = 0.58 -- transparency of the dark area
local PAD = 8

local data = nil
local seen = {} -- shown in this session (the server copy is data.Guide)

local gui = Instance.new("ScreenGui")
gui.Name = "GuideCoach"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 45
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- spotlight: four dark frames around a hole + a pulsing frame ------------------------------------
local shades = {}
for i = 1, 4 do
	local f = Instance.new("Frame")
	f.Name = "Shade" .. i
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Active = false
	f.Visible = false
	f.Parent = gui
	shades[i] = f
end
local glow = Instance.new("Frame")
glow.Name = "Glow"
glow.BackgroundTransparency = 1
glow.Visible = false
glow.ZIndex = 3
glow.Parent = gui
Instance.new("UICorner", glow).CornerRadius = UDim.new(0, 16)
local glowStroke = Instance.new("UIStroke")
glowStroke.Color = GOLD
glowStroke.Thickness = 5
glowStroke.Parent = glow

-- card ---------------------------------------------------------------------------------------
local function makeCard(name: string, size: Vector2)
	local card = Instance.new("Frame")
	card.Name = name
	card.Size = UDim2.fromOffset(size.X, size.Y)
	card.BackgroundColor3 = INK
	card.BackgroundTransparency = 0.06
	card.Visible = false
	card.ZIndex = 5
	card.Parent = gui
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
	local st = Instance.new("UIStroke")
	st.Color = GOLD
	st.Thickness = 3
	st.Parent = card
	local function text(y: number, h: number, font: Enum.Font, max: number, color: Color3)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(14, y)
		t.Size = UDim2.new(1, -62, 0, h)
		t.Font = font
		t.TextColor3 = color
		t.TextScaled = true
		t.TextWrapped = true
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextYAlignment = Enum.TextYAlignment.Top
		t.ZIndex = 6
		Instance.new("UITextSizeConstraint", t).MaxTextSize = max
		t.Parent = card
		return t
	end
	local head = text(8, 24, Enum.Font.FredokaOne, 22, GOLD)
	local body = text(35, size.Y - 43, Enum.Font.GothamBold, 17, Color3.new(1, 1, 1))
	local x = Instance.new("TextButton")
	x.Name = "Skip"
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -8, 0, 8)
	x.Size = UDim2.fromOffset(34, 34)
	x.BackgroundColor3 = Color3.fromRGB(230, 70, 70)
	x.Font = Enum.Font.FredokaOne
	x.TextSize = 20
	x.TextColor3 = Color3.new(1, 1, 1)
	x.Text = "X"
	x.ZIndex = 7
	x.Parent = card
	Instance.new("UICorner", x).CornerRadius = UDim.new(0, 10)
	return card, head, body, x
end
local card, head, body, skip = makeCard("StepCard", Vector2.new(400, 104))
local hint, hintHead, hintBody, hintX = makeCard("HintCard", Vector2.new(620, 88))

-- free place for a card ---------------------------------------------------------------------------
local HUD_BARS = { TravelHud = true, MentorTips = true, BlessingUI = true, BeerusUI = true, InvasionUI = true, StarterTutorial = true,
	SpiritBombUI = true, EventsGui = true, QuestGui = true, AdminTools = true, GuideCoach = true, Freecam = true, NotifyGui = true, RankFxGui = true }

-- a big panel of another script (named window or not)
local function panelOpen(): boolean
	for _, sg in ipairs(playerGui:GetChildren()) do
		if sg:IsA("ScreenGui") and sg.Enabled and not HUD_BARS[sg.Name] then
			local W, H = sg.AbsoluteSize.X, sg.AbsoluteSize.Y
			for _, c in ipairs(sg:GetChildren()) do
				if c:IsA("GuiObject") and c.Visible and c.BackgroundTransparency < 0.5
					and c.AbsoluteSize.X >= W * 0.3 and c.AbsoluteSize.Y >= H * 0.4 then return true end
			end
		end
	end
	return false
end

-- rectangles of everything visible (five levels deep; bigger than 60% of the screen = backdrop, look inside)
local function obstacles(): { Rect }
	local list = {}
	local origin, size = gui.AbsolutePosition, gui.AbsoluteSize
	local function add(o: Instance, depth: number)
		for _, c in ipairs(o:GetChildren()) do
			if c:IsA("GuiObject") and c.Visible and c.AbsoluteSize.X > 2 and c.AbsoluteSize.Y > 2 then
				local drawn = c.BackgroundTransparency < 0.9
					or ((c:IsA("TextLabel") or c:IsA("TextButton")) and c.Text ~= "" and c.TextTransparency < 0.9)
					or ((c:IsA("ImageLabel") or c:IsA("ImageButton")) and c.Image ~= "" and c.ImageTransparency < 0.9)
				local s = c.AbsoluteSize
				if drawn and s.X * s.Y < size.X * size.Y * 0.6 then
					local p = c.AbsolutePosition - origin
					table.insert(list, Rect.new(p, p + s))
				elseif depth < 5 then
					add(c, depth + 1)
				end
			end
		end
	end
	for _, sg in ipairs(playerGui:GetChildren()) do
		if sg:IsA("ScreenGui") and sg.Enabled and sg ~= gui and sg.Name ~= "NotifyGui" then add(sg, 1) end
	end
	return list
end

local function overlap(list: { Rect }, x: number, y: number, w: number, h: number): number
	local sum = 0
	for _, r in ipairs(list) do
		local ox = math.min(x + w, r.Max.X) - math.max(x, r.Min.X)
		local oy = math.min(y + h, r.Max.Y) - math.max(y, r.Min.Y)
		if ox > 0 and oy > 0 then sum += ox * oy end
	end
	return sum
end

-- top left corner in gui offsets: the lowest centred place that covers nothing, else the one that covers the least
local spots: { [GuiObject]: { at: number, pos: Vector2, want: Vector2? } } = {}
local function freeSpot(c: GuiObject, fresh: boolean?): Vector2
	local old = spots[c]
	if old and not fresh and os.clock() - old.at < 0.5 then return old.pos end
	local us = gui:FindFirstChildOfClass("UIScale")
	local k = (us and us.Scale > 0) and us.Scale or 1
	local w, h = c.Size.X.Offset * k, c.Size.Y.Offset * k
	local W, H = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	local list = obstacles()
	local best, bestPos = math.huge, Vector2.new(W / 2 - w / 2, H - h - 14)
	if old then -- stay when the place is still free
		best = overlap(list, old.pos.X * k, old.pos.Y * k, w, h)
		bestPos = old.pos * k
	end
	if best > 0 then
		best = math.huge
		for _, side in ipairs({ { 0, -0.08, 0.08 }, { -0.2, 0.2, -0.3, 0.3 } }) do -- near the centre first
		local y = H - h - 14
		while y > 60 and best > 0 do
			for _, dx in ipairs(side) do
				local x = math.clamp(W / 2 - w / 2 + dx * W, 8, math.max(8, W - w - 8))
				local o = overlap(list, x - 4, y - 4, w + 8, h + 8)
				if o < best then best, bestPos = o, Vector2.new(x, y) end
				if o == 0 then break end
			end
			y -= 16
			if y < H * 0.6 and y > H * 0.25 and #UIFx.openWindows() == 0 then y = H * 0.25 end -- never on the character
		end
		end
	end
	local pos = Vector2.new(math.floor(bestPos.X / k), math.floor(bestPos.Y / k))
	spots[c] = { at = os.clock(), pos = pos }
	return pos
end

-- helpers --------------------------------------------------------------------------------------
local function markSeen(id: string)
	if seen[id] then return end
	seen[id] = true
	task.spawn(function() pcall(RequestFn.InvokeServer, RequestFn, "GuideSeen", id) end)
end
local function wasSeen(id: string): boolean
	return seen[id] == true or (data and data.Guide and data.Guide[id] == true) or false
end
local function replaying(): boolean
	return data ~= nil and data.Guide ~= nil and data.Guide.replay == true
end

-- scenes, fights and other screens that take over
local function blocked(): boolean
	if playerGui:FindFirstChild("KFF_LoadingCutscene") then return true end
	local cam = workspace.CurrentCamera
	if cam and cam.CameraType == Enum.CameraType.Scriptable then return true end
	if player:GetAttribute("LegendaryState") == "Fight" or player:GetAttribute("BlackGokuState") == "Fight" then return true end
	return player:GetAttribute("InTimeChamber") == true or player:GetAttribute("ToP") == "Fight"
end

-- capsule result, tower fight, offline earnings, NPC talk: a guide card waits until they are gone
local function showOn(): boolean
	local reveal = playerGui:FindFirstChild("KFF_Reveal")
	for _, c in ipairs(reveal and reveal:GetChildren() or {}) do
		-- its card holder is always visible: only a holder with something in it counts
		if c:IsA("GuiObject") and c.Visible and c:FindFirstChildWhichIsA("GuiObject") then return true end
	end
	for _, n in ipairs({ "TowerBattle", "OfflineEarnings", "StoryDialog" }) do
		local g = playerGui:FindFirstChild(n)
		if g and g:IsA("ScreenGui") and g.Enabled then return true end
	end
	return false
end
local function mentorOn(): boolean
	local g = playerGui:FindFirstChild("MentorTips")
	local c = g and g:FindFirstChild("Card")
	return c ~= nil and (c :: GuiObject).Visible
end

local function tutorialOn(): boolean
	local t = playerGui:FindFirstChild("StarterTutorial")
	return t ~= nil and (t :: ScreenGui).Enabled
end

local function inventory(): (Frame?, string?)
	local g = playerGui:FindFirstChild("InventoryUI")
	local win = g and g:FindFirstChild("Window")
	local tabs = win and win:FindFirstChild("Tabs")
	return win :: Frame?, tabs and tabs:GetAttribute("SelectedTab")
end

local function shown(b: Instance?): GuiObject?
	return (b and b:IsA("GuiObject") and b.Visible and b.AbsoluteSize.X > 4) and b or nil
end

-- first capsule ----------------------------------------------------------------------------------
local openedBefore: number? = nil -- CubesOpened when the capsule was put on a pad
local eggMark: Instance? = nil
local eggSlot: string? = nil
local doneUntil = 0

local function clearEggMark()
	if eggMark then eggMark:Destroy() end
	eggMark, eggSlot = nil, nil
end

local function markEgg(slot: string)
	if eggSlot == slot and eggMark and eggMark.Parent then return end
	clearEggMark()
	for _, plot in ipairs(workspace.Plots:GetChildren()) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local pad = plot:FindFirstChild("Pads") and plot.Pads:FindFirstChild("Pad" .. slot)
			local egg = pad and pad:FindFirstChild("Egg")
			if not egg then return end
			local h = Instance.new("Highlight")
			h.Name = "GuideEgg"
			h.FillColor = GOLD
			h.FillTransparency = 0.75
			h.OutlineColor = GOLD
			h.Adornee = egg
			h.Parent = egg
			eggMark, eggSlot = h, slot
			return
		end
	end
end

-- -> state, title, text, target
local function capsuleStep(): (string?, string?, string?, GuiObject?)
	if not data or wasSeen("capsule") then return nil end
	local opened = data.CubesOpened or 0
	if openedBefore and opened > openedBefore then
		openedBefore = nil
		doneUntil = os.clock() + 10 -- first second: the reveal card is about to appear
	end
	if blocked() then
		if doneUntil > 0 then doneUntil = os.clock() + 9 end -- the last card must really be seen
		return nil
	end
	if doneUntil > 0 then
		if showOn() or #UIFx.openWindows() > 0 or panelOpen() then -- the reveal of the fighter / an open window comes first
			doneUntil = os.clock() + 9
			return nil
		elseif os.clock() > doneUntil then
			doneUntil = 0
			markSeen("capsule")
			return nil
		end
		if doneUntil - os.clock() > 9 then return nil end
		return "done", "NEW FIGHTER!", "It stands on your pad and earns Ki every second. More capsules = more fighters = more Ki."
	end
	if not openedBefore and opened > 0 and not replaying() then return nil end

	-- another window (Daily, shop ...) is open: wait until it is closed
	local bag = inventory()
	if not (bag and bag.Visible) and (#UIFx.openWindows() > 0 or panelOpen()) then return nil end

	local slot, egg = next(data.Eggs or {})
	if slot then
		openedBefore = openedBefore or opened
		markEgg(slot)
		return "hatch", ("CAPSULE ON PAD %s: OPENS IN %d s"):format(slot, math.max(0, math.ceil(egg.remaining or 0))),
			"Go to the shining capsule. When it says KI SURGE READY, use it: keep the ball inside the gold bar and it opens faster, with better luck."
	end
	if not next(data.Capsules or {}) then return nil end

	local win, tab = inventory()
	if player:GetAttribute("InvHeld") then
		return "pick", "CHOOSE A PAD", "Walk to a green pad on your base and place the capsule there."
	end
	if win and win.Visible then
		if tab ~= "Capsules" then
			return "tab", "STEP 2 / 3: CAPSULES", "Press Capsules. All capsules you buy wait here.", shown(win:FindFirstChild("CapsulesTab", true))
		end
		return "place", "STEP 3 / 3: PLACE IT", "Press the green Place button. The capsule goes to an empty pad on your base and starts to hatch.",
			shown(win:FindFirstChild("PlaceButton", true))
	end
	if #UIFx.openWindows() > 0 then return nil end -- e.g. still in the shop
	local bg = playerGui:FindFirstChild("InventoryButtonUI")
	local key = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and " (or press E)" or ""
	return "bag", "STEP 1 / 3: YOU HAVE A CAPSULE!", "It is in your Inventory. Press the shining button" .. key .. " to put the capsule on your base.",
		shown(bg and bg:FindFirstChild("InventoryButton"))
end

-- milestones -----------------------------------------------------------------------------------------
local active = nil -- milestone on screen (or paused by a window / a fight)
local forced = false -- admin test: no ready / used check
local shownFor, lastFor, calm = 0, 0, 0
local lastTalk = 0 -- os.clock() of the last guide card
local queue = nil -- first milestone that is ready (refreshed with every DataUpdate)

local function pickMilestone()
	queue = nil
	if not data or ((data.CubesOpened or 0) == 0) then return end
	for _, m in ipairs(Guide.Milestones) do
		if not wasSeen(m.id) then
			if m.used(data) then
				markSeen(m.id)
			elseif m.ready(data) then
				queue = m
				return
			end
		end
	end
end

-- gold line + ring to a place
local trail: Model? = nil
local trailAtt: Attachment? = nil
local function clearTrail()
	if trail then trail:Destroy() end
	if trailAtt then trailAtt:Destroy() end
	trail, trailAtt = nil, nil
end
local function trailTo(pos: Vector3)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return clearTrail() end
	if trail and trailAtt and trailAtt.Parent == root and trail:GetAttribute("Pos") == pos then return end
	clearTrail()
	local m = Instance.new("Model")
	m.Name = "GuideTrail"
	m:SetAttribute("Pos", pos)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, 10, 10)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Material = Enum.Material.Neon
	ring.Color = GOLD
	ring.Transparency = 0.5
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Parent = m
	local to = Instance.new("Attachment")
	to.Parent = ring
	local from = Instance.new("Attachment")
	from.Name = "GuideTrailAtt"
	from.Parent = root
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = from, to
	b.Color = ColorSequence.new(GOLD)
	b.LightEmission, b.LightInfluence = 1, 0
	b.FaceCamera = true
	b.Width0, b.Width1 = 0.4, 1.2
	b.Segments = 1
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.1) })
	b.Parent = ring
	m.Parent = workspace
	trail, trailAtt = m, from
end

local function endMilestone()
	if active then markSeen(active.id) end
	active, forced, queue = nil, false, nil
	shownFor, lastFor, calm = 0, 0, 0
	lastTalk = os.clock()
	clearTrail()
end

local function startMilestone(m, test: boolean)
	active, forced = m, test
	shownFor, lastFor, calm = 0, 0, 0
end

local function buttonWith(root: Instance?, text: string): GuiObject?
	for _, b in ipairs(root and root:GetDescendants() or {}) do
		if b:IsA("TextButton") and shown(b) then
			if b.Text:find(text, 1, true) then return b end
			for _, l in ipairs(b:GetDescendants()) do
				if l:IsA("TextLabel") and l.Text:find(text, 1, true) then return b end
			end
		end
	end
	return nil
end

-- -> state, title, text, target
local function milestoneStep(dt: number, hintOn: boolean): (string?, string?, string?, GuiObject?)
	local windows = UIFx.openWindows()
	if not active then
		local free = queue and not hintOn and #windows == 0 and os.clock() - lastTalk > Guide.MilestoneGap
			and not blocked() and not tutorialOn() and not mentorOn() and not showOn() and not panelOpen()
		calm = free and calm + dt or 0
		if calm < Guide.MilestoneCalm then return nil end
		startMilestone(queue, false)
	end
	local m = active
	if not forced and lastFor == 0 and data and m.used(data) then endMilestone() return nil end
	if blocked() or showOn() or tutorialOn() then return nil end

	local title = m.title
	-- inside the window: one last sentence, then the window's own hint card may talk
	local inside = m.window and table.find(windows, m.window) ~= nil
	if m.kind == "bag" then
		local win, tab = inventory()
		if win and win.Visible then
			if tab ~= m.tab and lastFor == 0 then
				return "m_tab", title, "Press " .. m.tab .. ".", shown(win:FindFirstChild(m.tab .. "Tab", true))
			end
			inside = true
		end
	end
	if inside then
		lastFor += dt
		if not m.last or lastFor > 12 then endMilestone() return nil end
		local at = m.lastFind and buttonWith(playerGui:FindFirstChild("TowerUI"), m.lastFind) or nil
		return "m_last", title, m.last, at
	elseif lastFor > 0 then -- the window was closed again
		endMilestone()
		return nil
	end

	if #windows > 0 or panelOpen() or mentorOn() then return nil end
	shownFor += dt
	if shownFor > (m.kind == "walk" and 150 or 45) then endMilestone() return nil end

	-- distance to a prompt in the world
	local function place(p): (Vector3, number)
		local pp = workspace:FindFirstChild(p.prompt, true)
		local at = pp and pp.Parent and pp.Parent:IsA("BasePart") and pp.Parent.Position or p.pos
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return at, root and (root.Position - at).Magnitude or math.huge
	end

	if m.kind == "menu" then
		if m.door then
			local at, dist = place(m.door)
			if dist < m.door.near then
				trailTo(at)
				return "m_walk", title, m.door.text, nil
			end
		end
		local main = playerGui:FindFirstChild("KiFighterFarmUI")
		local side = main and main:FindFirstChild("SideButtons")
		if side and side.Visible then
			return "m_side", title, m.text, shown(side:FindFirstChild(m.button))
		end
		return "m_menu", title, m.text, shown(main and main:FindFirstChild("MenuButton"))
	elseif m.kind == "bag" then
		local bg = playerGui:FindFirstChild("InventoryButtonUI")
		return "m_bag", title, m.text, shown(bg and bg:FindFirstChild("InventoryButton"))
	end

	-- walk
	local at, dist = place(m)
	if dist == math.huge then return nil end -- respawning
	if m.market and dist > 220 then
		clearTrail()
		local bar = playerGui:FindFirstChild("TravelHud") and playerGui.TravelHud:FindFirstChild("Bar")
		return "m_market", title, m.text .. " Press Market.", shown(bar and bar:FindFirstChild("Plaza"))
	end
	trailTo(at)
	return "m_walk", ("%s  •  %d m"):format(title, math.floor(dist / 10) * 10), m.text, nil
end

player:GetAttributeChangedSignal("GuideTest"):Connect(function()
	local id = player:GetAttribute("GuideTest")
	if not id then return end
	player:SetAttribute("GuideTest", nil)
	for _, m in ipairs(Guide.Milestones) do
		if m.id == id then
			endMilestone()
			startMilestone(m, true)
		end
	end
end)

-- draw ---------------------------------------------------------------------------------------------
local shade = 1
local current: string? = nil
local target: GuiObject? = nil

local function box(f: GuiObject, x: number, y: number, w: number, h: number)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(math.max(0, w), math.max(0, h))
end

-- nearest place to (x, y) that covers no other button or text; no free place = stay next to the target
local function besideTarget(x: number, y: number, w: number, h: number, k: number): Vector2
	local want = Vector2.new(math.floor(x), math.floor(y))
	local old = spots[card]
	if old and old.want and (old.want - want).Magnitude < 3 and os.clock() - old.at < 0.5 then return old.pos end
	local list = obstacles()
	if target then -- never on the button itself
		local p = target.AbsolutePosition - gui.AbsolutePosition
		table.insert(list, Rect.new(p, p + target.AbsoluteSize))
	end
	local W, H = gui.AbsoluteSize.X / k, gui.AbsoluteSize.Y / k
	local function free(p: Vector2): boolean
		return p.X >= 10 and p.Y >= 10 and p.X + w <= W - 10 and p.Y + h <= H - 10
			and overlap(list, (p.X - 4) * k, (p.Y - 4) * k, (w + 8) * k, (h + 8) * k) == 0
	end
	local pos = want
	if old and old.want and (old.want - want).Magnitude < 3 and free(old.pos) then
		pos = old.pos
	elseif not free(want) then
		local near = math.huge
		for px = 10, W - w - 10, 24 do
			for py = 10, H - h - 10, 16 do
				local p = Vector2.new(px, py)
				local d = (p - want).Magnitude
				if d < near and free(p) then near, pos = d, p end
			end
		end
	end
	spots[card] = { at = os.clock(), pos = pos, want = want }
	return pos
end

local function draw(dt: number)
	local hole = target and target.Parent and target or nil
	shade += ((hole and DIM or 1) - shade) * math.min(1, dt * 8)
	local on = shade < 0.98
	for _, f in ipairs(shades) do
		f.Visible = on
		f.BackgroundTransparency = shade
	end
	glow.Visible = hole ~= nil
	local us = gui:FindFirstChildOfClass("UIScale")
	local k = (us and us.Scale > 0) and us.Scale or 1
	local W, H = gui.AbsoluteSize.X / k, gui.AbsoluteSize.Y / k
	if hole then
		local p = (hole.AbsolutePosition - gui.AbsolutePosition) / k
		local s = hole.AbsoluteSize / k
		-- whole numbers: offsets are integers, fractions left a bright seam between the shades
		local x, y = math.floor(p.X - PAD), math.floor(p.Y - PAD)
		local w, h = math.ceil(s.X + PAD * 2), math.ceil(s.Y + PAD * 2)
		box(shades[1], 0, 0, W, y)
		box(shades[2], 0, y + h, W, H - y - h)
		box(shades[3], 0, y, x, h)
		box(shades[4], x + w, y, W - x - w, h)
		local pulse = (math.sin(os.clock() * 6) + 1) / 2
		box(glow, x - pulse * 4, y - pulse * 4, w + pulse * 8, h + pulse * 8)
		glowStroke.Thickness = 4 + pulse * 4
		glowStroke.Transparency = pulse * 0.35
		-- card: right of the button, or below / above it when there is no room
		local cw, ch = card.Size.X.Offset, card.Size.Y.Offset
		local cx, cy = x + w + 20, y + h / 2 - ch / 2
		if cx + cw > W - 10 or (current ~= "bag" and current ~= "m_menu" and current ~= "m_bag") then
			cx = x + w / 2 - cw / 2
			cy = y + h + 18
			if cy + ch > H - 10 then cy = y - ch - 18 end
		end
		local pos = besideTarget(math.clamp(cx, 10, math.max(10, W - cw - 10)), math.clamp(cy, 10, math.max(10, H - ch - 10)), cw, ch, k)
		card.Position = UDim2.fromOffset(pos.X, pos.Y)
	else
		local p = freeSpot(card)
		card.Position = UDim2.fromOffset(p.X, p.Y)
	end
end
RunService.RenderStepped:Connect(function(dt)
	if target or shade < 0.98 or card.Visible or glow.Visible then draw(dt) end
end)

skip.Activated:Connect(function()
	if active and current and current:sub(1, 2) == "m_" then endMilestone() return end
	doneUntil = 0
	markSeen("capsule")
	clearEggMark()
end)

-- one-time hints -------------------------------------------------------------------------------------
local hintUntil = 0
local hintWindow: string? = nil
local function hideHint()
	hintUntil, hintWindow = 0, nil
	hint.Visible = false
end
hintX.Activated:Connect(hideHint)

local function showHint(h, window: string?)
	markSeen(h.id)
	hintHead.Text = "💡 " .. h.title
	hintBody.Text = h.text
	hintUntil = os.clock() + Guide.HintTime
	hintWindow = window
	hint.Visible = true
	spots[hint] = nil
	local p = freeSpot(hint, true)
	hint.Position = UDim2.fromOffset(p.X, p.Y + 40)
	TweenService:Create(hint, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(p.X, p.Y) }):Play()
end

local function placePos(p): Vector3?
	if p.pos then return p.pos end
	local m = p.found
	if not (m and m.Parent) then
		m = workspace:FindFirstChild(p.model, true)
		p.found = m
	end
	return m and m:IsA("PVInstance") and m:GetPivot().Position or nil
end

local function hintStep(busy: boolean)
	local windows = UIFx.openWindows()
	if hint.Visible then
		if busy or blocked() or showOn() or os.clock() > hintUntil or (hintWindow and not table.find(windows, hintWindow)) then hideHint() end
		return
	end
	if busy or not data or blocked() or showOn() then return end
	if not replaying() and ((data.CubesOpened or 0) > Guide.VeteranCapsules or (data.Rebirths or 0) > 0) then return end
	for _, title in ipairs(windows) do
		local h = Guide.Windows[title]
		if h and not wasSeen(h.id) then showHint(h, title) return end
	end
	if #windows > 0 then return end
	if mentorOn() or panelOpen() then return end -- one voice at a time
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	for _, p in ipairs(Guide.Places) do
		if not wasSeen(p.id) then
			local at = placePos(p)
			if at and (Vector3.new(at.X, 0, at.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude < p.radius then
				showHint(p)
				return
			end
		end
	end
end

-- loop -------------------------------------------------------------------------------------------------
Remotes:WaitForChild("DataUpdate").OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	-- admin "Replay guide": the server list was cleared
	if data and d.Guide and d.Guide.replay and not (data.Guide and data.Guide.replay == d.Guide.replay and data.Guide.at == d.Guide.at) then
		seen, openedBefore, doneUntil = {}, nil, 0
	end
	data = d
	if not active then pickMilestone() end
end)

local STEP = 0.12
while true do
	local state, title, text, tgt = capsuleStep()
	-- a capsule that still waits for its guide also counts (e.g. the camera is busy for a moment)
	local pending = doneUntil > 0 or data ~= nil and not wasSeen("capsule") and ((data.CubesOpened or 0) == 0 or replaying())
		and (next(data.Capsules or {}) ~= nil or next(data.Eggs or {}) ~= nil)
	if not state and not pending then
		state, title, text, tgt = milestoneStep(STEP, hint.Visible)
	end
	if state ~= "m_walk" then clearTrail() end
	if state ~= current then spots[card] = nil end
	target = tgt
	if state then
		head.Text, body.Text = title :: string, text :: string
		if state ~= current then UIFx.sound("click") end
	end
	card.Visible = state ~= nil
	if state ~= "hatch" then clearEggMark() end
	current = state
	local busy = state ~= nil or tutorialOn()
	hintStep(busy)
	local talking = busy or hint.Visible or pending
	if talking then lastTalk = os.clock() end
	if player:GetAttribute("GuideBusy") ~= talking then player:SetAttribute("GuideBusy", talking) end
	task.wait(STEP)
end
