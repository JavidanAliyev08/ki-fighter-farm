-- src-managed: Başlanğıc mini tutorial. Server yeni oyunçuya Meadow-dan random fighter verib slota qoyur
-- (player attribute "StarterFighter" = slot). Addımlar: 1) budur sənin fighter-in  2) konveyerdən kapsul al (sonra GuideCoach)  3) level up.
-- Hədəf üzərində zıplayan ox + halqa + oyunçudan hədəfə işıq xətti göstərilir. X ilə bağlanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local DataEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DataUpdate")

local FONT = Enum.Font.FredokaOne
local RGB = Color3.fromRGB
local GOLD = RGB(255, 215, 70)
local PINK = RGB(255, 120, 200)

local slot: string? = nil
local data = nil
local step = 0 -- 0 başlamayıb, 1 fighter-i göstər, 2 kapsul al, 2.5 level up, 3 bitdi, 4 bağlandı
local startLevel: number? = nil
local skipped = RunService:IsStudio() -- Roblox Studio-da tutorial göstərilmir

---------------------------------------------------------------- UI banner
local gui = Instance.new("ScreenGui")
gui.Name = "StarterTutorial"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local banner = Instance.new("Frame")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 70)
banner.Size = UDim2.fromOffset(560, 92)
banner.BackgroundColor3 = RGB(30, 28, 48)
banner.Parent = gui

-- yuxarı-ortadakı zolaqlar (Blessing / Invasion / Beerus) görünəndə banner onların altına enir (üst-üstə düşməsin)
local TOP_BARS = { "BlessingUI", "InvasionUI", "BeerusUI" }
task.spawn(function()
	local pg = player:WaitForChild("PlayerGui")
	while true do
		task.wait(0.3)
		-- boss döyüşündə boss bar + drop plitələri (LegendaryHUD) həmin yerdədir: banner döyüş bitənə qədər gizlənir
		-- cutscene (Scriptable kamera) zamanı da gizlənir
		local cam = workspace.CurrentCamera
		banner.Visible = player:GetAttribute("LegendaryState") ~= "Fight" and player:GetAttribute("BlackGokuState") ~= "Fight"
			and not (cam and cam.CameraType == Enum.CameraType.Scriptable)
		if gui.Enabled then
			local us = gui:FindFirstChildOfClass("UIScale")
			local k = (us and us.Scale > 0) and us.Scale or 1
			local cx = gui.AbsoluteSize.X / 2
			local bottom = 0
			for _, n in ipairs(TOP_BARS) do
				local sg = pg:FindFirstChild(n)
				if sg and sg:IsA("ScreenGui") and sg.Enabled then
					for _, c in ipairs(sg:GetChildren()) do
						local shown = c:IsA("GuiObject") and c.Visible
						if shown and (c:IsA("TextLabel") or c:IsA("TextButton")) then
							shown = (c :: TextLabel).Text ~= "" and (c :: TextLabel).TextTransparency < 0.9
						elseif shown and c:IsA("Frame") then
							shown = (c :: Frame).BackgroundTransparency < 0.9
						end
						if shown and c.AbsoluteSize.Y < 160 and c.AbsolutePosition.Y < 180
							and c.AbsolutePosition.X < cx + 280 * k and c.AbsolutePosition.X + c.AbsoluteSize.X > cx - 280 * k then
							bottom = math.max(bottom, c.AbsolutePosition.Y + c.AbsoluteSize.Y)
						end
					end
				end
			end
			local y = 70
			if bottom > 0 then
				y = math.max(70, (bottom - gui.AbsolutePosition.Y) / k + 8)
			end
			-- sol tərəfdə açıq side menyu (ClientUI SideButtons) varsa banner onun sağına sürüşür (Index/Fighters örtülməsin)
			local dx = 0
			local main = pg:FindFirstChild("KiFighterFarmUI")
			local side = main and main:FindFirstChild("SideButtons")
			if side and side:IsA("GuiObject") and side.Visible and main.Enabled then
				local left = gui.AbsolutePosition.X + cx - banner.AbsoluteSize.X / 2 -- mərkəzlənmiş sol kənar
				local need = side.AbsolutePosition.X + side.AbsoluteSize.X + 8 - left
				local room = (gui.AbsolutePosition.X + gui.AbsoluteSize.X - 8) - (left + banner.AbsoluteSize.X)
				if need > 0 then dx = math.min(need, math.max(0, room)) / k end
			end
			banner.Position = UDim2.new(0.5, dx, 0, y)
		end
	end
end)
do
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 16); c.Parent = banner
	local s = Instance.new("UIStroke"); s.Color = PINK; s.Thickness = 3; s.Parent = banner
	local sc = Instance.new("UISizeConstraint"); sc.MaxSize = Vector2.new(560, 92); sc.Parent = banner
end
local function lbl(parent, size, pos, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextWrapped = true
	l.Size = size
	l.Position = pos
	l.TextColor3 = color or Color3.new(1, 1, 1)
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Parent = l
	l.Parent = parent
	return l
end
local stepLbl = lbl(banner, UDim2.new(1, -70, 0, 26), UDim2.fromOffset(16, 8), GOLD)
stepLbl.TextXAlignment = Enum.TextXAlignment.Left
local msgLbl = lbl(banner, UDim2.new(1, -70, 0, 48), UDim2.fromOffset(16, 36))
msgLbl.TextXAlignment = Enum.TextXAlignment.Left
local close = Instance.new("TextButton")
close.Text = "X"
close.Font = FONT
close.TextScaled = true
close.TextColor3 = Color3.new(1, 1, 1)
close.BackgroundColor3 = RGB(230, 70, 70)
close.Size = UDim2.fromOffset(40, 40)
close.Position = UDim2.new(1, -50, 0, 10)
close.Parent = banner
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = close end

local function say(title: string, msg: string)
	gui.Enabled = true
	stepLbl.Text = title
	msgLbl.Text = msg
	local sc = banner:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = banner
	sc.Scale = 0.8
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

---------------------------------------------------------------- dünyada marker
local marker: Model? = nil
local beam: Beam? = nil
local charAtt: Attachment? = nil
local markerLabel: TextLabel? = nil

local function myPlot(): Model?
	local plots = workspace:FindFirstChild("Plots")
	for _, p in ipairs(plots and plots:GetChildren() or {}) do
		if p:GetAttribute("OwnerUserId") == player.UserId then
			return p
		end
	end
	return nil
end

local function padOf(slot: string): BasePart?
	local plot = myPlot()
	local pads = plot and plot:FindFirstChild("Pads")
	local pad = pads and pads:FindFirstChild("Pad" .. slot)
	return (pad and pad:IsA("BasePart")) and pad or nil
end

local function clearMarker()
	if marker then marker:Destroy() end
	if charAtt then charAtt:Destroy() end
	marker, beam, charAtt, markerLabel = nil, nil, nil, nil
end

local function placeMarker(slot: string, text: string, onPanel: boolean?)
	local pad = padOf(slot)
	if not pad then return end
	local target: BasePart = pad
	if onPanel then
		local holder = pad:FindFirstChild("Fighter")
		local panel = holder and holder:FindFirstChild("UpgradePanel")
		if panel and panel:IsA("BasePart") then target = panel end
	end
	local key = slot .. (target == pad and ":pad" or ":panel")
	if marker and marker:GetAttribute("Key") == key then
		if markerLabel then markerLabel.Text = text end
		return
	end
	clearMarker()
	local m = Instance.new("Model")
	m.Name = "TutorialMarker"
	m:SetAttribute("Key", key)
	local top = target == pad and (pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)) or target.Position

	-- pad üzərində parlayan halqa
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, 8, 8)
	ring.CFrame = CFrame.new(top + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Material = Enum.Material.Neon
	ring.Color = GOLD
	ring.Transparency = 0.35
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = m
	TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Size = Vector3.new(0.2, 9.5, 9.5), Transparency = 0.7 }):Play()

	-- zıplayan ox + yazı
	local anchor = Instance.new("Part")
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(top + Vector3.new(0, 7, 0))
	anchor.Parent = m
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 150)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = anchor
	local t = lbl(bb, UDim2.new(1, 0, 0.4, 0), UDim2.new(), GOLD)
	t.Text = text
	local arrow = lbl(bb, UDim2.new(1, 0, 0.6, 0), UDim2.fromScale(0, 0.4), GOLD)
	arrow.Text = "⬇"
	TweenService:Create(bb, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ StudsOffset = Vector3.new(0, -1.2, 0) }):Play()

	-- oyunçudan pad-a işıq xətti
	local padAtt = Instance.new("Attachment")
	padAtt.Parent = anchor
	padAtt.WorldPosition = top + Vector3.new(0, 0.5, 0)
	local b = Instance.new("Beam")
	b.Attachment1 = padAtt
	b.Color = ColorSequence.new(GOLD)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Width0 = 0.35
	b.Width1 = 0.6
	b.Segments = 20
	b.CurveSize0 = 4
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.1) })
	b.Parent = anchor

	m.Parent = workspace
	marker, beam, markerLabel = m, b, t
end

-- Dünyada sabit nöqtəyə marker (stend / Tower qapısı): halqa + yazı + oyunçudan işıq xətti
local function placeWorldMarker(p: Vector3, text: string)
	clearMarker()
	local m = Instance.new("Model")
	m.Name = "TutorialMarker"
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, 8, 8)
	ring.CFrame = CFrame.new(p + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Material = Enum.Material.Neon
	ring.Color = GOLD
	ring.Transparency = 0.35
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = m
	TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Size = Vector3.new(0.2, 9.5, 9.5), Transparency = 0.7 }):Play()

	local anchor = Instance.new("Part")
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(p + Vector3.new(0, 8, 0))
	anchor.Parent = m
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(280, 150)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = anchor
	local t = lbl(bb, UDim2.new(1, 0, 0.4, 0), UDim2.new(), GOLD)
	t.Text = text
	local arrow = lbl(bb, UDim2.new(1, 0, 0.6, 0), UDim2.fromScale(0, 0.4), GOLD)
	arrow.Text = "⬇"
	TweenService:Create(bb, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ StudsOffset = Vector3.new(0, -1.2, 0) }):Play()

	local groundAtt = Instance.new("Attachment")
	groundAtt.Parent = anchor
	groundAtt.WorldPosition = p + Vector3.new(0, 0.5, 0)
	local b = Instance.new("Beam")
	b.Attachment1 = groundAtt
	b.Color = ColorSequence.new(GOLD)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Width0 = 0.35
	b.Width1 = 0.6
	b.Segments = 20
	b.CurveSize0 = 4
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.1) })
	b.Parent = anchor

	m.Parent = workspace
	marker, beam, markerLabel = m, b, t
end

-- işıq xəttinin başlanğıcı oyunçunun personajında; pad-a çatanda xətt gizlənir
RunService.Heartbeat:Connect(function()
	if not beam then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		beam.Enabled = false
		return
	end
	if not charAtt or charAtt.Parent ~= hrp then
		if charAtt then charAtt:Destroy() end
		charAtt = Instance.new("Attachment")
		charAtt.Name = "TutorialAtt"
		charAtt.Parent = hrp
		beam.Attachment0 = charAtt
	end
	local target = beam.Attachment1
	beam.Enabled = target ~= nil and (hrp.Position - target.WorldPosition).Magnitude > 10
end)

---------------------------------------------------------------- addımlar
local function finish()
	step = 4
	clearMarker()
	gui.Enabled = false
end
close.Activated:Connect(function()
	skipped = true
	finish()
end)

-- slotdakı starter fighter: item, ad
local function fighter()
	local uid = data and data.Placed and slot and data.Placed[slot]
	local item = uid and data.Inventory and data.Inventory[uid]
	local def = item and Config.FighterById[item.id]
	return item, def and def.name or "fighter"
end

-- konveyerdəki prompt: kapsul varsa BuyPrompt, yoxdursa RollPrompt
local function conveyorPrompt(): ProximityPrompt?
	local plot = myPlot()
	local conv = plot and plot:FindFirstChild("Conveyor")
	if not conv then return nil end
	local buy = conv:FindFirstChild("BuyPrompt", true)
	if buy and buy:IsA("ProximityPrompt") and buy.Enabled then return buy end
	return conv:FindFirstChild("RollPrompt", true) :: ProximityPrompt?
end

-- 2) ilk kapsul: oyunçu alana qədər gözləyir. Alandan sonra GuideCoach (Inventory -> Place -> hatch) danışır.
local buyKey = ""
local function buyStep()
	if next(data.Capsules or {}) or next(data.Eggs or {}) then
		if buyKey ~= "wait" then
			buyKey = "wait"
			clearMarker()
			gui.Enabled = false
		end
		return
	end
	local prompt = conveyorPrompt()
	local holder = prompt and prompt.Parent
	if not (prompt and holder and holder:IsA("BasePart")) then return end
	local isBuy = prompt.Name == "BuyPrompt"
	local msg = isBuy and ("🛒 Buy this capsule: " .. prompt.ObjectText .. ". A new fighter is inside!")
		or "🎲 Follow the gold line to the ROLL board and use it. A capsule comes out."
	if buyKey ~= prompt.Name then
		buyKey = prompt.Name
		say("STEP 2 / 3: GET A CAPSULE", msg)
		placeWorldMarker(holder.Position - Vector3.new(0, 3, 0), isBuy and "Buy here!" or "Roll here!")
	else
		msgLbl.Text = msg
	end
end

local function done()
	if step >= 3 then return end
	step = 3
	say("WELL DONE! 🎉", "Now follow the contract on the right side of the screen. It always tells you what to do next.")
	clearMarker()
	task.delay(10, function()
		if step == 3 then finish() end
	end)
end

local introDone = false -- LoadingCutscene bitənə qədər tutorial göstərilmir

local update
function update()
	if not introDone or skipped or step >= 3 or not slot or not data then return end
	local item, name = fighter()
	if not item then
		finish() -- fighter götürülüb / satılıb
		return
	end

	if step == 0 then
		-- 1) fighter-i göstər
		step = 1
		startLevel = item.level
		say("STEP 1 / 3", "🎉 Your first fighter: " .. name .. "! It stands on this slot and earns Ki for you.")
		placeMarker(slot, "Your fighter!")
		task.delay(6, function()
			if step ~= 1 or skipped then return end
			step = 2 -- ilk kapsul (buyStep)
			update()
		end)
	elseif step == 2 then
		if (data.CubesOpened or 0) > 0 then
			if player:GetAttribute("GuideBusy") then return end -- GuideCoach hələ yeni fighter-i göstərir
			-- 3) level up
			step = 2.5
			say("STEP 3 / 3: LEVEL UP", "⬆ Go to " .. name .. " and use the panel in front of it. A higher level earns more Ki.")
			task.delay(75, function()
				if step == 2.5 and not skipped then done() end
			end)
		else
			buyStep()
		end
	elseif step == 2.5 then
		placeMarker(slot, "Level up here!", true) -- panel yenidən qurulubsa marker-i yenilə
		if startLevel and item.level > startLevel then
			done()
		end
	end
end

DataEvent.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" then return end
	data = d
	update()
end)

local function readSlot()
	local v = player:GetAttribute("StarterFighter")
	if v and v ~= "" and v ~= slot then
		slot = tostring(v)
		step, startLevel, skipped = 0, nil, false
		update()
	end
end
player:GetAttributeChangedSignal("StarterFighter"):Connect(readSlot)
readSlot()

-- Intro (LoadingCutscene, ReplicatedFirst) bitənə qədər gözlə, sonra tutorial başlasın
task.spawn(function()
	local playerGui = player:WaitForChild("PlayerGui")
	while playerGui:FindFirstChild("KFF_LoadingCutscene") do
		task.wait(0.2)
	end
	introDone = true
	update()
end)
