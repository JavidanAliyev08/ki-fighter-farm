-- LocalScript: StarterPlayer/StarterPlayerScripts/RevealPresenter
-- Shows what came out of a capsule, bigger for higher rarity (times in Shared/RevealPlan):
--   card (Common..Rare)  small card above the dock, the game goes on
--   epic / legend        centre card: light climbs through the colours, 3D fighter (Legendary: silhouette + gold pillar)
--   stage / cinema       own 3D stage with camera (Mythic, Divine / Secret)
-- Several capsules at once: the best one gets the show, the others come as one list. Fights, cutscenes, open windows and
-- the Short Reveals setting turn every show into a card. Tap, Space or E: jump to the fighter, again: close.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Plan = require(Shared:WaitForChild("RevealPlan"))
local UIFx = require(Shared:WaitForChild("UIFx")) :: any
local PanelStyle = require(Shared:WaitForChild("PanelStyle")) :: any
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local CameraDirector = require(Shared:WaitForChild("CameraDirector"))
local CameraShake = require(Shared:WaitForChild("CameraShake")) :: any
local LocalStage = require(Shared:WaitForChild("LocalStage"))
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local Vfx = require(Shared:WaitForChild("Vfx")) :: any
local GameAudio = require(Shared:WaitForChild("GameAudio"))

-- the riser ends exactly when the capsule opens (3.1 s long: short builds start in its middle)
local function riser(build: number)
	GameAudio.sfx("riser", { at = math.max(0, 3.1 - build) })
end
-- the higher the rarity, the bigger the sound
local function openSound(e)
	local o = e.rarity.order
	GameAudio.sfx("sparkle", { pitch = 1.15 - o * 0.04 })
	if o >= 4 then GameAudio.sfx("ding") end
	if o >= 5 then GameAudio.sfx("gong") GameAudio.sfx("bass", { vol = 0.8 }) end
	if o >= 6 then GameAudio.sfx("explosion", { vol = 0.7 }) end
	if o >= 7 then GameAudio.sfx("cosmicBoom", { vol = 0.8 }) GameAudio.sfx("crowd") end
end
local Combat = Shared:WaitForChild("Combat")
local SlotFx = require(Combat:WaitForChild("SlotFx"))
local FightFx = require(Combat:WaitForChild("FightFx"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local FONT = Enum.Font.FredokaOne
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local V = Vector3.new
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 170, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)),
})
local KANJI = { Mythic = "神話", Divine = "神", Secret = "極" }

local gui = Instance.new("ScreenGui")
gui.Name = "KFF_Reveal"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 30
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

-- small builders ------------------------------------------------------------------
local function frame(parent: Instance, size: UDim2, pos: UDim2, color: Color3, tr: number, anchor: Vector2?): Frame
	local f = Instance.new("Frame")
	f.Size, f.Position, f.BackgroundColor3, f.BackgroundTransparency = size, pos, color, tr
	f.BorderSizePixel = 0
	f.AnchorPoint = anchor or Vector2.zero
	f.Parent = parent
	return f
end
local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.Text, l.Size, l.Position, l.TextColor3 = text, size, pos, color
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	local s = Instance.new("UIStroke")
	s.Thickness = 2.5
	s.Color = Color3.fromRGB(16, 12, 26)
	s.Parent = l
	l.Parent = parent
	return l
end
local function paint(l: TextLabel, e)
	l.TextColor3 = e.color
	if e.rarity.rainbow then
		local g = Instance.new("UIGradient")
		g.Color = RAINBOW
		g.Parent = l
		l.TextColor3 = WHITE
	end
end
local function scaleOf(g: GuiObject, v: number): UIScale
	local s = Instance.new("UIScale")
	s.Scale = v
	s.Parent = g
	return s
end
-- design sizes are for a 1080 px high screen; small screens shrink them
local function fit(): number
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return math.clamp(math.min(vp.X / 1000, vp.Y / 720), 0.5, 1.15)
end

local function portrait(parent: Instance, size: UDim2, pos: UDim2, e): (ViewportFrame, () -> ())
	local vp = Instance.new("ViewportFrame")
	vp.Size, vp.Position = size, pos
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(190, 190, 205)
	vp.LightColor = WHITE
	vp.LightDirection = V(0.4, -0.8, 1)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	local ok, m = pcall(Builder.Build, e.id, 1, CFrame.new(), e.variant.id, "E")
	if ok and m then
		CollectionService:RemoveTag(m, "KFF_Fighter")
		Builder.Pose(m)
		for _, n in ipairs({ "Aura", "Info", "RarityRing", "VariantRing" }) do
			local x = m:FindFirstChild(n)
			if x then x:Destroy() end
		end
		m.Parent = vp
		local s = m:GetScale()
		cam.CFrame = CFrame.lookAt(V(-2.2, 4.6, -9.6) * s, V(0, 3.5, 0) * s)
	end
	return vp, function() vp:Destroy() end
end

-- side cards ------------------------------------------------------------------------
local stack = frame(gui, UDim2.fromOffset(360, 320), UDim2.new(0.5, 0, 1, -104), BLACK, 1, Vector2.new(0.5, 1))
local stackScale = scaleOf(stack, 1)
do
	local l = Instance.new("UIListLayout")
	l.VerticalAlignment = Enum.VerticalAlignment.Bottom
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 8)
	l.Parent = stack
end
local cards = {}
local cardN = 0
local function dropCard(c)
	local i = table.find(cards, c)
	if not i then return end
	table.remove(cards, i)
	TweenService:Create(c.scale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
	task.delay(0.2, function() c.f:Destroy() end)
end
local function cardFrame(height: number, color: Color3, life: number)
	stackScale.Scale = fit()
	while #cards >= 3 do dropCard(cards[1]) end
	cardN += 1
	local f = frame(stack, UDim2.fromOffset(350, height), UDim2.new(), Color3.fromRGB(34, 28, 52), 0)
	f.LayoutOrder = cardN
	PanelStyle.corner(f, 14)
	PanelStyle.gradient(f, Color3.fromRGB(62, 50, 96), Color3.fromRGB(24, 20, 38))
	local s = Instance.new("UIStroke")
	s.Thickness, s.Color, s.ApplyStrokeMode = 3.5, color, Enum.ApplyStrokeMode.Border
	s.Parent = f
	local c = { f = f, scale = scaleOf(f, 0.3) }
	TweenService:Create(c.scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	table.insert(cards, c)
	task.delay(life, dropCard, c)
	return f
end

local function smallCard(e, life: number)
	local f = cardFrame(92, e.color, life)
	local back = frame(f, UDim2.fromOffset(80, 80), UDim2.fromOffset(6, 6), e.color, 0.65)
	PanelStyle.corner(back, 10)
	portrait(back, UDim2.fromScale(1, 1), UDim2.new(), e)
	paint(label(f, e.name, UDim2.new(1, -104, 0, 32), UDim2.fromOffset(96, 8), e.color, Enum.TextXAlignment.Left), e)
	local tag = e.variant.id ~= "Normal" and (e.variant.id .. "  •  " .. e.rarity.id) or e.rarity.id
	label(f, tag, UDim2.new(1, -104, 0, 18), UDim2.fromOffset(96, 41), e.variant.id ~= "Normal" and e.variant.color or Color3.fromRGB(215, 215, 235), Enum.TextXAlignment.Left)
	label(f, e.info, UDim2.new(1, -104, 0, 18), UDim2.fromOffset(96, 63), Color3.fromRGB(255, 230, 90), Enum.TextXAlignment.Left)
	if e.isNew then
		local n = label(f, "NEW!", UDim2.fromOffset(62, 24), UDim2.new(1, -56, 0, -10), WHITE)
		n.BackgroundTransparency, n.BackgroundColor3, n.Rotation = 0, Color3.fromRGB(230, 50, 80), 10
		PanelStyle.corner(n, 7)
	end
end

local function listCard(rest)
	local shown = math.min(#rest, 5)
	local f = cardFrame(34 + shown * 23 + (#rest > shown and 20 or 0), Color3.fromRGB(120, 200, 255), 3.2)
	label(f, "Also hatched", UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 6), WHITE, Enum.TextXAlignment.Left)
	for i = 1, shown do
		local e = rest[i]
		local y = 30 + (i - 1) * 23
		paint(label(f, e.name, UDim2.new(0.64, -12, 0, 19), UDim2.fromOffset(12, y), e.color, Enum.TextXAlignment.Left), e)
		label(f, e.rarity.id, UDim2.new(0.36, -12, 0, 16), UDim2.new(0.64, 0, 0, y + 2), e.color, Enum.TextXAlignment.Right)
	end
	if #rest > shown then
		label(f, "+" .. (#rest - shown) .. " more", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(10, 32 + shown * 23), Color3.fromRGB(200, 200, 220))
	end
end

-- pad side of the reveal -----------------------------------------------------------------
local function padOf(slot: any): BasePart?
	local plots = workspace:FindFirstChild("Plots")
	for _, p in ipairs(plots and plots:GetChildren() or {}) do
		if p:GetAttribute("OwnerUserId") == player.UserId then
			local pads = p:FindFirstChild("Pads")
			return pads and pads:FindFirstChild("Pad" .. tostring(slot)) :: BasePart?
		end
	end
	return nil
end
local function release(e)
	if e.released then return end
	e.released = true
	Plan.Show(e.uid)
	local pad = e.slot and padOf(e.slot)
	if pad and VisualSettings.Get("MyFX") then SlotFx.Pillar(pad, e.color, e.rarity.order) end
end

-- shows: each returns { reveal(), update(t, dt), close() } ------------------------------------
local LADDER = {}
for _, r in ipairs(Config.Rarities) do LADDER[r.order] = r.color end

local function letters(parent: Instance, e, z: number)
	-- big name plate of the stage shows
	local plate = frame(parent, UDim2.new(1, 0, 0, 170), UDim2.new(0, 0, 1, -62), BLACK, 1, Vector2.new(0, 1))
	plate.ZIndex = z
	local k = KANJI[e.rarity.id]
	if k then
		local big = label(plate, k, UDim2.new(0.5, 0, 0, 210), UDim2.new(0.25, 0, 0, -70), e.color)
		big.Font = Enum.Font.GothamBlack
		big.TextTransparency = 0.72
		big:FindFirstChildOfClass("UIStroke").Transparency = 1
	end
	local r = label(plate, string.upper(e.rarity.id), UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 8), e.color)
	paint(r, e)
	local n = label(plate, e.name, UDim2.new(0.8, 0, 0, 70), UDim2.new(0.1, 0, 0, 42), WHITE)
	paint(n, e)
	n:FindFirstChildOfClass("UIStroke").Thickness = 4
	local sub = (e.variant.id ~= "Normal" and (string.upper(e.variant.id) .. " x" .. e.variant.mult .. "   •   ") or "") .. e.info
	label(plate, sub, UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 118), Color3.fromRGB(255, 230, 90))
	if e.isNew then
		local b = label(plate, "NEW!", UDim2.fromOffset(84, 32), UDim2.new(0.5, 150, 0, 4), WHITE)
		b.BackgroundTransparency, b.BackgroundColor3, b.Rotation = 0, Color3.fromRGB(230, 50, 80), 8
		PanelStyle.corner(b, 8)
	end
	local s = scaleOf(plate, 1.5)
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return plate
end

local function flashOn(root: GuiObject, color: Color3, dur: number)
	local fl = frame(root, UDim2.fromScale(1, 1), UDim2.new(), color, 0)
	fl.ZIndex = 50
	TweenService:Create(fl, TweenInfo.new(dur, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	task.delay(dur + 0.05, function() fl:Destroy() end)
end

local function panelShow(e, build: number, legend: boolean)
	local root = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), BLACK, 1)
	TweenService:Create(root, TweenInfo.new(0.2), { BackgroundTransparency = legend and 0.4 or 0.6 }):Play()
	local mid = frame(root, UDim2.fromOffset(460, 270), UDim2.fromScale(0.5, 0.46), BLACK, 1, Vector2.new(0.5, 0.5))
	scaleOf(mid, fit())
	-- the light that climbs through the rarity colours
	local orb = frame(mid, UDim2.fromOffset(60, 60), UDim2.fromScale(0.5, 0.5), LADDER[1], 0, Vector2.new(0.5, 0.5))
	PanelStyle.corner(orb, 400)
	local halo = Instance.new("UIStroke")
	halo.Thickness, halo.Transparency = 14, 0.6
	halo.Parent = orb
	local pillar
	if legend then
		pillar = frame(root, UDim2.new(0, 10, 1, 0), UDim2.fromScale(0.5, 0.5), LADDER[1], 0.2, Vector2.new(0.5, 0.5))
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = pillar
	end
	local sil
	if legend then
		sil = portrait(mid, UDim2.fromOffset(250, 290), UDim2.new(0.5, -125, 0.5, -155), e)
		sil.ImageColor3 = BLACK
		sil.ImageTransparency = 1
		sil.ZIndex = 3
	end
	local rung = 0
	local show = {}
	function show.update(t: number)
		if show.done then return end
		local k = build > 0 and math.clamp(t / build, 0, 1) or 1
		local r = math.clamp(math.ceil(k * 1.02 * e.rarity.order), 1, e.rarity.order)
		if r ~= rung then
			rung = r
			if r == 1 then riser(build) end
			GameAudio.sfx("eggCrack", { pitch = 0.85 + r * 0.06 })
			UIFx.ring(mid, LADDER[r], UDim2.fromScale(0.5, 0.5), 150 + r * 30, 2)
		end
		local col = LADDER[rung]
		local s = 46 + 60 * k + math.sin(t * (14 + 22 * k)) * (3 + 7 * k)
		orb.Size = UDim2.fromOffset(s, s)
		orb.BackgroundColor3 = col:Lerp(WHITE, 0.35 + 0.4 * k)
		halo.Color = col
		if pillar then
			pillar.BackgroundColor3 = col
			pillar.Size = UDim2.new(0, 10 + 170 * k * k, 1, 0)
		end
		if sil then sil.ImageTransparency = 1 - math.clamp((k - 0.45) / 0.3, 0, 1) end
	end
	function show.reveal()
		show.done = true
		orb:Destroy()
		if sil then sil:Destroy() end
		if pillar then TweenService:Create(pillar, TweenInfo.new(0.5), { Size = UDim2.new(0, 900, 1, 0), BackgroundTransparency = 1 }):Play() end
		openSound(e)
		UIFx.ring(mid, e.color, UDim2.fromScale(0.5, 0.5), legend and 760 or 520, 2)
		UIFx.burst(mid, e.color, legend and 34 or 20, UDim2.fromScale(0.5, 0.5), 2)
		flashOn(root, legend and e.color:Lerp(WHITE, 0.6) or WHITE, legend and 0.4 or 0.25)
		if legend then CameraShake.add(0.5, 0.35) end
		local card = frame(mid, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(34, 28, 52), 0, Vector2.new(0.5, 0.5))
		card.ZIndex = 4
		PanelStyle.corner(card, 18)
		PanelStyle.gradient(card, e.color:Lerp(Color3.fromRGB(50, 40, 80), 0.62), Color3.fromRGB(22, 18, 36))
		local st = Instance.new("UIStroke")
		st.Thickness, st.Color, st.ApplyStrokeMode = 5, e.color, Enum.ApplyStrokeMode.Border
		st.Parent = card
		portrait(card, UDim2.fromOffset(225, 300), UDim2.fromOffset(2, -34), e)
		paint(label(card, string.upper(e.rarity.id) .. "!", UDim2.new(1, -236, 0, 34), UDim2.fromOffset(224, 22), e.color), e)
		paint(label(card, e.name, UDim2.new(1, -236, 0, 66), UDim2.fromOffset(224, 62), e.color), e)
		if e.variant.id ~= "Normal" then
			label(card, string.upper(e.variant.id) .. "  x" .. e.variant.mult, UDim2.new(1, -236, 0, 28), UDim2.fromOffset(224, 134), e.variant.color)
		end
		label(card, e.info, UDim2.new(1, -236, 0, 26), UDim2.fromOffset(224, 172), Color3.fromRGB(255, 230, 90))
		label(card, e.slot and "Placed on your farm" or "", UDim2.new(1, -236, 0, 20), UDim2.fromOffset(224, 214), Color3.fromRGB(200, 200, 220))
		if e.isNew then
			local b = label(card, "NEW!", UDim2.fromOffset(88, 34), UDim2.new(1, -70, 0, -14), WHITE)
			b.BackgroundTransparency, b.BackgroundColor3, b.Rotation = 0, Color3.fromRGB(230, 50, 80), 12
			PanelStyle.corner(b, 8)
		end
		local s = scaleOf(card, 0.5)
		TweenService:Create(s, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		show.cardScale = s
	end
	function show.close()
		if show.cardScale then TweenService:Create(show.cardScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.4 }):Play() end
		TweenService:Create(root, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
		task.delay(0.16, function() root:Destroy() end)
	end
	return show
end

-- own stage -----------------------------------------------------------------------------------
local function hideHud(): () -> ()
	local off = {}
	for _, g in ipairs(player.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			table.insert(off, g)
		end
	end
	return function()
		for _, g in ipairs(off) do
			if g.Parent then g.Enabled = true end
		end
	end
end

local function stageShow(e, build: number, cinema: boolean, lost: () -> ())
	local stage = LocalStage.open(cinema and Color3.fromRGB(70, 60, 110) or e.capColor)
	if not stage then return nil end
	local shot = CameraDirector.push("Reveal", 5, lost)
	if not shot then
		stage:close()
		return nil
	end
	local showHud = hideHud()
	stackScale.Parent.Visible = false
	local root = frame(gui, UDim2.fromScale(1, 1), UDim2.new(), BLACK, 1)
	local bars = { frame(root, UDim2.fromScale(1, 0), UDim2.new(), BLACK, 0), frame(root, UDim2.fromScale(1, 0), UDim2.fromScale(0, 1), BLACK, 0, Vector2.new(0, 1)) }
	for _, b in bars do TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(1, 0.085) }):Play() end
	flashOn(root, cinema and BLACK or WHITE, 0.3)

	local floor = stage.Floor
	local center = floor.Position + V(0, 4.2, 0)
	-- the capsule
	local cap = {}
	local function piece(size: Vector3, color: Color3, rel: CFrame, shape: Enum.PartType, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Size, p.Color, p.Shape, p.Material = size, color, shape, mat
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Parent = stage.folder
		table.insert(cap, { p, rel })
		return p
	end
	if build > 0 then
		local flat = CFrame.Angles(0, 0, math.pi / 2)
		piece(V(4.6, 4.6, 4.6), e.capColor, CFrame.identity, Enum.PartType.Ball, Enum.Material.SmoothPlastic)
		piece(V(0.55, 4.74, 4.74), e.capColor:Lerp(BLACK, 0.55), flat, Enum.PartType.Cylinder, Enum.Material.SmoothPlastic)
		piece(V(0.4, 1.1, 1.1), WHITE, CFrame.new(0, 0, -2.28) * CFrame.Angles(0, math.pi / 2, 0), Enum.PartType.Cylinder, Enum.Material.Neon)
	end
	local cracks = 0
	local actor = stage:spawn(e.id, { variant = e.variant.id }, floor)
	if actor then actor:hide(true) end
	local height = actor and 5.2 * actor.scale or 5.2
	local dark = Instance.new("Highlight") -- black figure before the reveal (Secret)
	dark.FillColor, dark.FillTransparency, dark.OutlineColor, dark.OutlineTransparency = BLACK, 0, e.color, 0
	dark.DepthMode = Enum.HighlightDepthMode.Occluded
	dark.Enabled = false
	if actor then dark.Parent = actor.model end

	local show = { at = nil }
	local silAt = cinema and build * 0.56 or math.huge
	local function dropCapsule(boom: boolean)
		if #cap == 0 then return end
		for _, c in cap do c[1]:Destroy() end
		cap = {}
		if boom then
			Vfx.blast(floor.Position + V(0, 0.2, 0), e.color, 13)
			Vfx.impact(center, e.color, 1)
			Vfx.burst("ember", center, e.color, 30, 1.8)
		end
	end
	function show.update(t: number, dt: number)
		if not show.at then
			local k = build > 0 and math.clamp(t / build, 0, 1) or 1
			if not show.riser and t >= build - 3.1 then
				show.riser = true
				riser(build - t)
			end
			local beat = cinema and math.abs(math.sin(t * (3 + 5 * k))) or 0
			local amp = 0.05 + 0.3 * k * k
			local cf = CFrame.new(center + V(0, math.sin(t * 2) * 0.2, 0)) * CFrame.Angles(math.sin(t * (16 + 30 * k)) * amp * 0.5, t * 1.2 * (1 - k), math.sin(t * (18 + 34 * k)) * amp)
			for _, c in cap do c[1].CFrame = cf * c[2] end
			if #cap > 0 and k > 0.35 and cracks < math.floor((k - 0.35) / 0.65 * 7) + 1 then
				cracks += 1
				local a = cracks * 2.4
				piece(V(0.16, 2 - cracks % 3 * 0.5, 0.14), WHITE, CFrame.Angles(0.4 - cracks % 3 * 0.4, a, 0) * CFrame.new(0, 0, -2.3) * CFrame.Angles(0, 0, a), Enum.PartType.Block, Enum.Material.Neon)
				Vfx.burst("spark", center, e.capAccent, 8, 1.3)
				GameAudio.sfx("eggCrack", { pitch = 0.8 + k * 0.4, vol = 0.7 + k * 0.5 })
			end
			if t - (show.pull or 0) > 0.3 - 0.15 * k and #cap > 0 then
				show.pull = t
				Vfx.ring(CFrame.new(center) * CFrame.Angles(math.sin(t * 3) * 0.7, 0, math.cos(t * 2) * 0.7), e.capAccent, 2, 0.35, 0.5, 11)
			end
			if cinema then
				stage.cc.Brightness = -0.22 + 0.06 * beat
				if t >= silAt and not show.sil then
					-- the capsule goes dark, a figure with a glowing edge stands in its place
					show.sil = true
					dropCapsule(false)
					flashOn(root, BLACK, 0.35)
					if actor then
						actor:hide(false)
						dark.Enabled = true
					end
					stage:tint(e.color, 0.5)
					GameAudio.sfx("bass", { pitch = 0.8, vol = 0.6 })
					GameAudio.sfx("heartbeat")
				end
			end
			local d = show.sil and 13 - 2.5 * (t - silAt) or 17 - 6.5 * k
			local eye = floor * CFrame.Angles(0, 0.25 - 0.35 * k, 0) * CFrame.new(0, show.sil and 2.2 or 4.6, -d)
			shot:set(CFrame.lookAt(eye.Position, show.sil and floor.Position + V(0, height * 0.62, 0) or center), 58 + 8 * k)
		else
			local u = t - show.at
			local e1 = 1 - (1 - math.clamp(u / 0.45, 0, 1)) ^ 3
			-- hero shot: low, snaps close, then drifts slowly around
			local ang = -0.42 + 0.16 * u
			local d = (13.5 - 3.2 * e1 + u * 0.25) * (actor and math.max(1, actor.scale) or 1)
			local eye = floor * CFrame.Angles(0, ang, 0) * CFrame.new(0, 1.7 + 0.25 * u, -d)
			shot:set(CFrame.lookAt(eye.Position, floor.Position + V(0, height * 0.6, 0)), 66 - 8 * e1)
		end
	end
	function show.reveal(t: number)
		show.at = t
		dropCapsule(true)
		dark:Destroy()
		stage.cc.Brightness = 0
		stage:tint(e.color)
		openSound(e)
		GameAudio.sfx("powerUp", { vol = 0.6 })
		flashOn(root, e.color:Lerp(WHITE, 0.7), cinema and 0.7 or 0.45)
		CameraShake.add(cinema and 1 or 0.7, 0.5)
		if actor then
			actor:hide(false)
			actor:play("PowerUp", { rate = 0.85 })
			local ctx = actor:context()
			ctx.target = center
			ctx.color = e.color
			task.delay(0.28, function()
				if show.closed then return end
				FightFx.Play(ctx, { kind = "dome", on = "self", r = cinema and 9 or 6, dur = 0.45, silent = true }, function() end)
				Vfx.blast(floor.Position + V(0, 0.2, 0), e.color, cinema and 16 or 11)
			end)
			if cinema then
				task.delay(1.15, function()
					if show.closed then return end
					actor:play("Point", { rate = 0.5 })
				end)
			end
		end
		task.delay(0.2, function()
			if not show.closed then show.plate = letters(root, e, 5) end
		end)
	end
	function show.close()
		if show.closed then return end
		show.closed = true
		dark:Destroy()
		for _, c in cap do c[1]:Destroy() end
		shot:release()
		stage:close()
		showHud()
		stackScale.Parent.Visible = true
		for _, c in ipairs(root:GetChildren()) do c:Destroy() end
		flashOn(root, WHITE, 0.25)
		task.delay(0.3, function() root:Destroy() end)
	end
	return show
end

-- running one batch --------------------------------------------------------------------------------
local owned = {}
Remotes:WaitForChild("DataUpdate").OnClientEvent:Connect(function(d)
	if type(d) == "table" and type(d.Owned) == "table" then owned = d.Owned end
end)

local function busyNow(): boolean
	for _, a in ipairs({ "LegendaryState", "BlackGokuState", "InTimeChamber", "KFF_InCosmos" }) do
		if player:GetAttribute(a) then return true end
	end
	if player:GetAttribute("ToP") == "Fight" then return true end
	local tower = player.PlayerGui:FindFirstChild("TowerBattle")
	if tower and tower.Enabled then return true end
	local blur = Lighting:FindFirstChild("UIFxBlur") -- some game window is open
	if blur and blur:IsA("BlurEffect") and blur.Enabled and blur.Size > 1 then return true end
	return CameraDirector.busy() or LocalStage.isOpen()
end

local skip = false
UserInputService.InputBegan:Connect(function(io, processed)
	if processed and io.UserInputType ~= Enum.UserInputType.Touch then return end
	local t = io.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or io.KeyCode == Enum.KeyCode.Space or io.KeyCode == Enum.KeyCode.E
		or io.KeyCode == Enum.KeyCode.Return or io.KeyCode == Enum.KeyCode.ButtonA then
		skip = true
	end
end)

local function cardShow(e)
	local s = Plan.Shows.card
	UIFx.sound("pop")
	GameAudio.sfx("eggCrack")
	if e.rarity.order >= 3 then GameAudio.sfx("sparkle", { vol = 0.6 }) end
	smallCard(e, s.total + s.linger)
	task.wait((owned.FastOpen or owned.FastHatch) and 0 or s.build)
	release(e)
end

local function play(e, force: string?)
	local tier = force or Plan.tier(e.rarity.order, e.variant.mult, VisualSettings.Get("ShortReveals"), busyNow())
	if tier == "card" then
		cardShow(e)
		return tier
	end
	local build, total = Plan.times(tier, owned.FastOpen == true or owned.FastHatch == true)
	local stop = false
	local show
	if tier == "stage" or tier == "cinema" then show = stageShow(e, build, tier == "cinema", function() stop = true end) end
	show = show or panelShow(e, build, tier ~= "epic")
	local t, revealed = 0, false
	local began = os.clock()
	skip = false
	local function open()
		revealed = true
		t = build
		show.reveal(t)
		release(e)
	end
	while not stop do
		local dt = RunService.PreRender:Wait()
		t += math.min(dt, 0.1)
		if skip then
			skip = false
			if not revealed then
				if os.clock() - began >= Plan.SkipAfter then open() end
			elseif t - build > 0.35 then
				break
			end
		end
		if not revealed and t >= build then open() end
		local ok, err = pcall(show.update, t, dt)
		if not ok then
			warn("[Reveal]", err)
			break
		end
		if t >= total then break end
		-- a fight started: get out of the way at once
		if player:GetAttribute("LegendaryState") or player:GetAttribute("BlackGokuState") then stop = true end
	end
	release(e)
	show.close()
	if stop and not revealed then smallCard(e, 2.6) end
	return tier
end

local queue, running = {}, false
local function drain(force: string?)
	if running then return end
	running = true
	task.wait(0.12) -- capsules opened in the same second belong together
	local t0 = os.clock()
	while player.PlayerGui:FindFirstChild("KFF_LoadingCutscene") and os.clock() - t0 < 90 do task.wait(0.3) end
	while #queue > 0 do
		local list = queue
		queue = {}
		local best, rest = Plan.pick(list)
		for i, e in ipairs(rest) do task.delay(i * 0.12, release, e) end
		local ok, err = pcall(play, best, force)
		if not ok then
			warn("[Reveal] failed", err)
			release(best)
		end
		if #rest > 0 then listCard(rest) end
	end
	running = false
end

local function entry(capId: any, r: any)
	local f = Config.FighterById[r.fighterId]
	local rarity = f and Config.RarityById[f.rarity]
	if not rarity then return nil end
	local variant = Config.VariantById[r.variant or "Normal"] or Config.VariantById.Normal
	local cap = Config.CapsuleById[capId]
	return { id = f.id, name = f.name, rarity = rarity, variant = variant, uid = r.uid, slot = r.slot, isNew = r.isNew == true,
		color = variant.id ~= "Normal" and variant.color or rarity.color, capColor = cap and cap.color or rarity.color, capAccent = cap and cap.accent or WHITE,
		info = "+" .. Config.FormatKi(Config.GetIncome(f.id, 1, variant.id)) .. " " .. Config.CurrencyName .. "/s   Power " .. Config.FormatNumber(f.power),
		score = rarity.order * 10 + (variant.order or 1) }
end

Remotes:WaitForChild("CapsuleRevealed").OnClientEvent:Connect(function(capId, r)
	if type(r) ~= "table" or not r.ok then return end
	local e = entry(capId, r)
	if not e then
		Plan.Show(r.uid)
		return
	end
	table.insert(queue, e)
	drain()
end)

-- admin panel: fake results, nothing is given
function Plan.Hooks.Test(rarityId: string, count: number?)
	local pool = {}
	for _, f in pairs(Config.FighterById) do
		if f.rarity == rarityId then table.insert(pool, f.id) end
	end
	local caps = Config.Capsules or {}
	for i = 1, count or 1 do
		local cap = caps[math.random(1, math.max(1, #caps))]
		local id = pool[math.random(1, #pool)]
		if i > 1 then
			for _, f in pairs(Config.FighterById) do
				if math.random() < 0.06 then id = f.id end
			end
		end
		table.insert(queue, entry(cap and cap.id, { fighterId = id, variant = "Normal", isNew = i == 1 }))
	end
	drain()
end
