-- Ki Fighter Farm - base conveyors. ROLL sends a random (unlocked) capsule down the
-- belt; Purchase pays Ki and opens it through GameServer (same rules + reveal card).
-- Belt animation is client-side: StarterPlayerScripts.ConveyorFX reads the attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local ConveyorConfig = require(Shared:WaitForChild("ConveyorConfig"))
local api: BindableFunction = ServerStorage:WaitForChild("KFF_ServerApi")
local NotifyEvent: RemoteEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify")

local TAG = "ConveyorCrate" -- ConveyorFX animates everything with this tag
-- Hər növbəti (daha yaxşı) kapsul TIER_STEP dəfə nadirdir. Konveyer luck-u bunu yumşaldır, amma LUCK_POWER ilə:
-- maksimum səviyyədə də yaxşı kapsullar adilərdən nadir qalır (köhnə: 2.6 və tam luck -> Lv25-də yaxşılar daha çox çıxırdı).
local TIER_STEP = 6
local LUCK_POWER = 0.6
local CYAN = Color3.fromRGB(0, 210, 255)
local fmt = Config.FormatKi or Config.FormatNumber -- bu skriptdə yalnız Ki göstərilir
local CUR = Config.CurrencyName
local rng = Random.new()

local function call(method: string, player: Player, ...)
	local ok, r = pcall(api.Invoke, api, method, player, ...)
	return ok and r or nil
end
local function notify(player: Player, text: string, kind: string?) NotifyEvent:FireClient(player, text, kind or "info") end
local function now() return workspace:GetServerTimeNow() end

local function ownerOf(plot: Model): Player?
	local id = plot:GetAttribute("OwnerUserId")
	if not id or id == 0 then return nil end
	return Players:GetPlayerByUserId(id)
end

local function levelOf(player: Player): number
	local d = call("GetData", player)
	return d and d.ConveyorLevel or 1
end
-- yalnız konveyer səviyyəsi (Upgrades > Luck Boost artıq ümumi luck-dur: GameServer hatch roll-unda işləyir)
local function luckOf(player: Player): number
	return ConveyorConfig.LuckForLevel(levelOf(player))
end

-- capsules this player has unlocked, cheapest first
local function unlocked(player: Player)
	local d = call("GetData", player)
	local earned = d and d.TotalEarned or 0
	local list = {}
	for _, cap in ipairs(Config.Capsules) do
		if earned >= cap.unlockEarned then table.insert(list, cap) end
	end
	if #list == 0 then table.insert(list, Config.Capsules[1]) end
	return list
end

-- Kapsulun "tier"-i sıra nömrəsindən yox, qiymətindən hesablanır: araya yeni kapsul əlavə olunanda
-- yuxarı kapsullar (Multiverse və s.) konveyerdə daha nadir olmur. PRICE_PER_TIER = köhnə kapsullar arası orta qiymət addımı.
local PRICE_PER_TIER = 6.7

local function rollCapsule(player: Player)
	local list = unlocked(player)
	local luck = luckOf(player)
	local ratio = (luck ^ LUCK_POWER) / TIER_STEP
	local base = math.max(1, list[1].price or 1)
	local weights, total = {}, 0
	for i = 1, #list do
		local tier = math.log(math.max(1, (list[i].price or base) / base)) / math.log(PRICE_PER_TIER)
		weights[i] = ratio ^ tier
		total += weights[i]
	end
	local r = rng:NextNumber() * total
	for i, w in ipairs(weights) do
		r -= w
		if r <= 0 then return list[i], i == #list and #list > 1 end
	end
	return list[1], false
end

local function setText(gui: Instance?, name: string, text: string, color: Color3?)
	local l = gui and gui:FindFirstChild(name)
	if l and l:IsA("TextLabel") then
		l.Text = text
		if color then l.TextColor3 = color end
	end
end

---------------------------------------------------------------------------
local states = {} -- [plot] = { model, current, lastRoll }

local function updateDisplay(plot: Model)
	local st = states[plot]
	if not st then return end
	local m = st.model
	local screen = m:FindFirstChild("Screen") and m.Screen:FindFirstChild("ScreenGui")
	local up = m:FindFirstChild("UpgradeButton")
	local upGui = up and up:FindFirstChild("InfoGui")
	local upPrompt = up and up:FindFirstChild("UpgradePrompt")
	local owner = ownerOf(plot)
	if not owner then
		setText(screen, "Title", "CAPSULE CONVEYOR")
		setText(screen, "Level", "EMPTY BASE")
		setText(screen, "Luck", "")
		setText(upGui, "Cost", "")
		if upPrompt then upPrompt.ActionText = "Upgrade" end -- boş baza: köhnə sahibin qiyməti qalmasın
		return
	end
	local level = levelOf(owner)
	setText(screen, "Title", string.upper(owner.DisplayName) .. "'S CONVEYOR")
	setText(screen, "Level", "CONVEYOR LEVEL " .. level .. "/" .. ConveyorConfig.MaxLevel)
	setText(screen, "Luck", string.format("LUCK x%.2f", luckOf(owner)))
	if level >= ConveyorConfig.MaxLevel then
		setText(upGui, "Cost", "MAX")
		if upPrompt then upPrompt.ActionText = "MAX" end
	else
		local cost = ConveyorConfig.UpgradeCost(level)
		setText(upGui, "Cost", fmt(cost, owner) .. " " .. CUR)
		if upPrompt then upPrompt.ActionText = "Upgrade (" .. fmt(cost, owner) .. " " .. CUR .. ")" end
	end
	-- lentdəki kapsulun qiyməti də sahibin Ki səviyyəsi ilə yazılır
	local cur = st.current
	if cur then
		cur.prompt.ObjectText = cur.cap.name .. " - " .. fmt(cur.cap.price, owner) .. " " .. CUR
		local labelGui = m:FindFirstChild("CrateLabel") and m.CrateLabel:FindFirstChild("LabelGui")
		if labelGui then setText(labelGui, "Price", fmt(cur.cap.price, owner) .. " " .. CUR) end
	end
end

local function showCapsule(st, cap)
	local m = st.model
	local screen = m:FindFirstChild("Screen") and m.Screen:FindFirstChild("ScreenGui")
	local labelGui = m:FindFirstChild("CrateLabel") and m.CrateLabel:FindFirstChild("LabelGui")
	local ring = m:FindFirstChild("CenterRing")
	if cap then
		setText(screen, "Crate", string.upper(cap.name), cap.accent)
		if labelGui then
			setText(labelGui, "Name", cap.name, cap.accent)
			local best = "Common"
			for _, r in ipairs(Config.Rarities) do if cap.weights[r.id] then best = r.id end end
			setText(labelGui, "Saga", "Up to " .. best)
			setText(labelGui, "Price", fmt(cap.price, ownerOf(m.Parent)) .. " " .. CUR)
			labelGui.Enabled = true
		end
		if ring then ring.Color = cap.accent end
	else
		setText(screen, "Crate", "PRESS ROLL!", CYAN)
		if labelGui then labelGui.Enabled = false end
		if ring then ring.Color = CYAN end
	end
end

-- a glowing two-tone pill, about CrateSize studs tall
local function makeCapsule(cap, cf: CFrame)
	local S = ConveyorConfig.CrateSize / 5
	local model = Instance.new("Model")
	model.Name = "Capsule_" .. cap.id
	local function p(name, size, offset, color, mat, shape)
		local x = Instance.new("Part")
		x.Name = name; x.Size = size * S; x.CFrame = cf * offset
		x.Color = color; x.Material = mat or Enum.Material.SmoothPlastic
		x.Anchored = true; x.CanCollide = false; x.CanTouch = false; x.CanQuery = false
		if shape then x.Shape = shape end
		x.Parent = model
		return x
	end
	local up = CFrame.Angles(0, 0, math.pi / 2) -- cylinders stand upright
	local body = p("Body", Vector3.new(2.4, 2.8, 2.8), up, cap.color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	model.PrimaryPart = body
	p("TopCap", Vector3.new(2.8, 2.8, 2.8), CFrame.new(0, 1.2 * S, 0), cap.color, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	p("Bottom", Vector3.new(1.3, 2.82, 2.82), CFrame.new(0, -0.6 * S, 0) * up, cap.accent, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	p("BottomCap", Vector3.new(2.82, 2.82, 2.82), CFrame.new(0, -1.2 * S, 0), cap.accent, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	p("Band", Vector3.new(0.45, 3.0, 3.0), CFrame.new(0, 0.05 * S, 0) * up, Color3.new(1, 1, 1), Enum.Material.Neon, Enum.PartType.Cylinder)
	p("Shine", Vector3.new(0.5, 1.2, 0.3), CFrame.new(-0.7 * S, 1.3 * S, -1.2 * S), Color3.new(1, 1, 1), Enum.Material.Neon).Transparency = 0.35

	local light = Instance.new("PointLight"); light.Color = cap.accent; light.Range = 14; light.Brightness = 2; light.Parent = body
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "Burst"; burst.Rate = 0; burst.Color = ColorSequence.new(cap.accent); burst.LightEmission = 1
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	burst.Lifetime = NumberRange.new(0.5, 0.9); burst.Speed = NumberRange.new(10, 18); burst.SpreadAngle = Vector2.new(180, 180); burst.Drag = 4
	burst.Parent = body
	if cap.unlockEarned >= 800000 then
		local aura = burst:Clone(); aura.Name = "Aura"; aura.Rate = 14; aura.Speed = NumberRange.new(1.5, 3); aura.Lifetime = NumberRange.new(0.8, 1.4); aura.Parent = body
	end
	return model
end

-- one fixed (non-moving) buy prompt per conveyor, on the belt's Center part
local function buyPromptFor(conv: Model): ProximityPrompt
	local holder = conv:FindFirstChild("BuyPoint") :: BasePart?
	if not holder then
		local c = conv:FindFirstChild("Center") :: BasePart
		local h = Instance.new("Part")
		h.Name = "BuyPoint"
		h.Size = Vector3.new(2, 2, 2)
		h.CFrame = c.CFrame + Vector3.new(0, 3, 0)
		h.Transparency = 1; h.Anchored = true; h.CanCollide = false; h.CanTouch = false; h.CanQuery = false
		h.Parent = conv
		holder = h
	end
	local pp = holder:FindFirstChild("BuyPrompt") :: ProximityPrompt?
	if not pp then
		pp = Instance.new("ProximityPrompt")
		pp.Name = "BuyPrompt"
		pp.ActionText = "Buy Capsule"
		pp.HoldDuration = 0
		pp.MaxActivationDistance = 18
		pp.RequiresLineOfSight = false
		pp.Enabled = false
		pp.Parent = holder
	end
	return pp :: ProximityPrompt
end

local function setPhase(entry, phase: string)
	entry.phase = phase
	entry.model:SetAttribute("Phase", phase)
	entry.model:SetAttribute("PhaseTime", now())
	if phase ~= "Idle" and entry.prompt and entry.model.Parent then
		-- only switch the shared prompt off if this entry is (or just was) the one on show
		entry.prompt.Enabled = false
	end
end

local function leave(st, entry)
	if entry.phase == "Leave" or entry.phase == "Bought" then return end
	if st.current == entry then st.current = nil; showCapsule(st, nil) end
	setPhase(entry, "Leave")
	task.delay(ConveyorConfig.LeaveTime + 0.2, function() entry.model:Destroy() end)
end

local function onPurchase(plot: Model, entry, player: Player)
	local st = states[plot]
	if not st or st.current ~= entry or entry.phase ~= "Idle" then return end
	if ownerOf(plot) ~= player then notify(player, "This isn't your base!", "error"); return end
	local result = call("OpenCapsule", player, entry.cap.id, true) -- true = konveyer: stoka baxılmır
	if not result or not result.ok then
		notify(player, (result and result.msg) or "Couldn't open the capsule, try again.", "error")
		return
	end
	st.current = nil
	setPhase(entry, "Bought")
	showCapsule(st, nil)
	task.delay(0.9, function() entry.model:Destroy() end)
end

local function spawnCapsule(plot: Model, st, cap)
	local conv = st.model
	local s0, c, e = conv.Start.Position, conv.Center.Position, conv.End.Position
	local dir = (e - s0).Unit
	local model = makeCapsule(cap, CFrame.lookAt(c, c + dir))
	local prompt = st.buyPrompt
	prompt.ObjectText = cap.name .. " - " .. fmt(cap.price, ownerOf(plot)) .. " " .. CUR
	prompt.Enabled = false
	local entry = { model = model, prompt = prompt, cap = cap, phase = "Arrive", t = os.clock() }
	model:SetAttribute("StartPos", s0); model:SetAttribute("CenterPos", c); model:SetAttribute("EndPos", e)
	model:SetAttribute("Travel", ConveyorConfig.TravelTime); model:SetAttribute("LeaveTime", ConveyorConfig.LeaveTime)
	model:SetAttribute("Phase", "Arrive"); model:SetAttribute("PhaseTime", now())
	CollectionService:AddTag(model, TAG)
	model.Parent = conv
	st.current = entry
	showCapsule(st, cap)
	task.delay(ConveyorConfig.TravelTime, function()
		if entry.phase == "Arrive" and model.Parent and st.current == entry then setPhase(entry, "Idle"); prompt.Enabled = true end
	end)
	task.delay(ConveyorConfig.TravelTime + ConveyorConfig.CapsuleLifetime, function()
		if st.current == entry then leave(st, entry) end
	end)
end

local function onRoll(plot: Model, player: Player)
	local st = states[plot]
	if not st then return end
	if ownerOf(plot) ~= player then notify(player, "This isn't your base!", "error"); return end
	if not call("IsReady", player) then notify(player, "Loading your data, try again in a moment...", "info"); return end
	local t = os.clock()
	if t - st.lastRoll < ConveyorConfig.RollCooldown then return end
	st.lastRoll = t
	if st.current then leave(st, st.current) end
	local cap, isTop = rollCapsule(player)
	spawnCapsule(plot, st, cap)
	if isTop then notify(player, "Lucky roll! A " .. cap.name .. " is coming!", "success") end
end

local function onUpgrade(plot: Model, player: Player)
	if ownerOf(plot) ~= player then notify(player, "This isn't your base!", "error"); return end
	local level = levelOf(player)
	if level >= ConveyorConfig.MaxLevel then notify(player, "Conveyor is already max level!", "info"); return end
	local cost = ConveyorConfig.UpgradeCost(level)
	if not call("SpendKi", player, cost) then notify(player, "Not enough " .. CUR .. "! (" .. fmt(cost, player) .. ")", "error"); return end
	call("SetConveyorLevel", player, level + 1)
	notify(player, string.format("Conveyor upgraded to Lv %d! Luck x%.2f", level + 1, luckOf(player)), "success")
	updateDisplay(plot)
end

local function clear(plot: Model)
	local st = states[plot]
	if not st then return end
	st.current = nil; st.lastRoll = 0
	for _, child in ipairs(st.model:GetChildren()) do
		if CollectionService:HasTag(child, TAG) then child:Destroy() end
	end
	showCapsule(st, nil)
end

for _, plot in ipairs(workspace:WaitForChild("Plots"):GetChildren()) do
	local conv = plot:FindFirstChild("Conveyor")
	if not conv then warn("[ConveyorServer] no Conveyor in " .. plot.Name); continue end
	states[plot] = { model = conv, current = nil, lastRoll = 0, buyPrompt = buyPromptFor(conv) }
	states[plot].buyPrompt.Triggered:Connect(function(player)
		local st = states[plot]
		if st.current then onPurchase(plot, st.current, player) end
	end)
	conv.RollButton.RollPrompt.Triggered:Connect(function(player) onRoll(plot, player) end)
	local up = conv:FindFirstChild("UpgradeButton")
	if up and up:FindFirstChild("UpgradePrompt") then
		up.UpgradePrompt.Triggered:Connect(function(player) onUpgrade(plot, player) end)
	end
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		clear(plot)
		task.wait(1)
		updateDisplay(plot)
	end)
	showCapsule(states[plot], nil)
	updateDisplay(plot)
end
-- Auto Roll pass: sahib bazadadırsa konveyer özü roll edir (lent boşdursa və ya kapsul 12 s alınmayıbsa).
-- Oyunçu attribute AutoRollOff = true ilə söndürə bilər.
local AUTO_IDLE = 12
task.spawn(function()
	while true do
		task.wait(2)
		for plot, st in pairs(states) do
			local owner = ownerOf(plot)
			if owner and owner:GetAttribute("AutoRollOff") ~= true and call("HasPass", owner, "AutoRoll") then
				local cur = st.current
				if not cur or (cur.phase == "Idle" and os.clock() - cur.t > ConveyorConfig.TravelTime + AUTO_IDLE) then
					pcall(onRoll, plot, owner)
				end
			end
		end
	end
end)

-- Ki səviyyəsi dəyişən kimi sahibin konveyerindəki qiymətlər yenilənir
local function watchKiTier(p: Player)
	p:GetAttributeChangedSignal("KiTierMult"):Connect(function()
		for plot in pairs(states) do
			if ownerOf(plot) == p then updateDisplay(plot) end
		end
	end)
end
Players.PlayerAdded:Connect(watchKiTier)
for _, p in ipairs(Players:GetPlayers()) do watchKiTier(p) end

-- keep screens fresh (level / luck after loads and upgrades)
task.spawn(function()
	while true do
		task.wait(5)
		for plot in pairs(states) do updateDisplay(plot) end
	end
end)

-- Studio-only test hook: ServerStorage.KFF_ConveyorTest:Invoke("Roll" | "Buy" | "Upgrade", player)
if game:GetService("RunService"):IsStudio() then
	local test = Instance.new("BindableFunction")
	test.Name = "KFF_ConveyorTest"
	test.OnInvoke = function(action: string, player: Player)
		for plot, st in pairs(states) do
			if ownerOf(plot) == player then
				if action == "Roll" then st.lastRoll = 0; onRoll(plot, player); return st.current and st.current.cap.id
				elseif action == "Buy" then if st.current then onPurchase(plot, st.current, player) end; return true
				elseif action == "Upgrade" then onUpgrade(plot, player); return levelOf(player)
				elseif action == "State" then return st.current and (st.current.cap.id .. ":" .. st.current.phase) or "empty" end
			end
		end
		return nil
	end
	test.Parent = ServerStorage
end

