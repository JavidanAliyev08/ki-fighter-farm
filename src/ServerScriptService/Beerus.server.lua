-- Script: ServerScriptService/Beerus
-- Beerus-un təhdidi (EventConfig.Beerus): Beerus + Whis Plaza-nın üstündə süzülür, prompt "Offer food" = Ki təqdim et.
-- Metr dolsa: verənlərə müvəqqəti Ki bonusu (Player attr BeerusMult / BeerusUntil, GameServer globalIncomeMult oxuyur),
-- dolmasa "Hakai!": hamıya müvəqqəti Ki cəzası. Remotes.Beerus (server -> hamı): "Arrive" / "Pleased" / "Hakai".
-- Vəziyyət: workspace atributları BEE_State ("Idle"/"Hungry"), BEE_At, BEE_Fed, BEE_Need. Admin: ServerStorage.BeerusAdmin.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local E = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventConfig")).Beerus
local Notify = require(script.Parent:WaitForChild("Modules"):WaitForChild("Notify"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local rr = remotes:FindFirstChild("Beerus") :: RemoteEvent?
if not rr then
	rr = Instance.new("RemoteEvent")
	rr.Name = "Beerus"
	rr.Parent = remotes
end
local remote = rr :: RemoteEvent

local function now(): number return workspace:GetServerTimeNow() end
local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local ok, res = pcall(fn.Invoke, fn, method, player, ...)
	return ok and res or nil
end

local function plazaPos(): Vector3
	local tp = workspace:FindFirstChild("TeleportPoints")
	local p = tp and tp:FindFirstChild("Plaza")
	if p and p:IsA("BasePart") then return p.Position end
	return Vector3.new(0, 2, 116)
end

-- Model detalları (anchored, makeGod-da PivotTo ilə birlikdə hərəkət edir) ----------------
local GOLD = Color3.fromRGB(235, 185, 60)
local function part(m: Model, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): BasePart
	local o = opts or {}
	local p: BasePart = o.wedge and Instance.new("WedgePart") or Instance.new("Part")
	if o.shape then (p :: Part).Shape = o.shape end
	p.Name = o.name or "Detail"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.material or Enum.Material.SmoothPlastic
	p.Transparency = o.transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end
local function recolor(m: Model, names: { string }, color: Color3, material: Enum.Material?)
	for _, n in ipairs(names) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			p.Color = color
			if material then p.Material = material end
		end
	end
end
local function band(m: Model, limb: string, color: Color3, yOff: number, grow: number)
	local p = m:FindFirstChild(limb)
	if not p or not p:IsA("BasePart") then return end
	part(m, Vector3.new(p.Size.X * grow, p.Size.Y * 0.16, p.Size.Z * grow), p.CFrame * CFrame.new(0, p.Size.Y * yOff, 0), color, { material = Enum.Material.Metal })
end

local function dressBeerus(m: Model)
	local head = m:FindFirstChild("Head") :: BasePart
	local ut = m:FindFirstChild("UpperTorso") :: BasePart
	local lt = m:FindFirstChild("LowerTorso") :: BasePart
	if not head or not ut or not lt then return end
	local s = head.Size.Y
	local skin = head.Color
	-- dar qara şalvar + qızıl ayaqqabı
	recolor(m, { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }, Color3.fromRGB(25, 22, 30), Enum.Material.Fabric)
	recolor(m, { "LeftFoot", "RightFoot" }, GOLD, Enum.Material.Metal)
	-- böyük şiş pişik qulaqları
	for _, sx in ipairs({ -1, 1 }) do
		local cf = head.CFrame * CFrame.new(sx * 0.32 * s, 0.82 * s, -0.02 * s) * CFrame.Angles(0, 0, -sx * 0.32) * CFrame.Angles(0, math.rad(90), 0)
		part(m, Vector3.new(0.12 * s, 0.95 * s, 0.42 * s), cf, skin, { wedge = true, name = "Ear" })
		part(m, Vector3.new(0.13 * s, 0.6 * s, 0.24 * s), cf * CFrame.new(0, -0.12 * s, 0.03 * s), Color3.fromRGB(110, 70, 120), { wedge = true, name = "EarInner" })
		-- qızıl sırğa
		part(m, Vector3.new(0.18, 0.28, 0.28) * s, head.CFrame * CFrame.new(sx * 0.62 * s, -0.25 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal })
	end
	-- sarı gözlər
	for _, sx in ipairs({ -1, 1 }) do
		part(m, Vector3.new(0.2, 0.12, 0.05) * s, head.CFrame * CFrame.new(sx * 0.2 * s, 0.1 * s, -0.6 * s), Color3.fromRGB(255, 225, 90), { material = Enum.Material.Neon, name = "Eye" })
	end
	-- Misir üslubunda qızıl boyunbağı (yaxa)
	local neck = ut.CFrame * CFrame.new(0, ut.Size.Y * 0.47, 0) * CFrame.Angles(0, 0, math.rad(90))
	part(m, Vector3.new(0.14 * s, ut.Size.X * 0.82, ut.Size.X * 0.82), neck, GOLD, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal, name = "Collar" })
	part(m, Vector3.new(0.16 * s, ut.Size.X * 0.6, ut.Size.X * 0.6), neck * CFrame.new(-0.06 * s, 0, 0), Color3.fromRGB(40, 150, 170), { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal })
	-- qırmızı + mavi qurşaq, önə sallanan parça
	part(m, Vector3.new(lt.Size.X * 1.12, lt.Size.Y * 0.55, lt.Size.Z * 1.15), lt.CFrame * CFrame.new(0, lt.Size.Y * 0.15, 0), Color3.fromRGB(170, 30, 40), { material = Enum.Material.Fabric, name = "Sash" })
	part(m, Vector3.new(lt.Size.X * 1.14, lt.Size.Y * 0.18, lt.Size.Z * 1.17), lt.CFrame * CFrame.new(0, lt.Size.Y * 0.42, 0), GOLD, { material = Enum.Material.Metal })
	part(m, Vector3.new(lt.Size.X * 0.45, lt.Size.Y * 1.6, 0.05 * s), lt.CFrame * CFrame.new(0, -lt.Size.Y * 0.6, -lt.Size.Z * 0.6), Color3.fromRGB(40, 90, 170), { material = Enum.Material.Fabric, name = "Cloth" })
	-- qızıl bilərziklər
	for _, n in ipairs({ "LeftLowerArm", "RightLowerArm" }) do band(m, n, GOLD, -0.3, 1.1) end
	-- uzun nazik quyruq (arxadan aşağı, ucu yuxarı qıvrılır)
	local cf = lt.CFrame * CFrame.new(0, -lt.Size.Y * 0.2, lt.Size.Z * 0.55)
	local seg = 0.42 * s
	for i = 1, 7 do
		local pitch = math.rad(-35 + i * 17)
		cf = cf * CFrame.Angles(pitch * 0.35, 0, 0)
		part(m, Vector3.new(0.12 * s, seg, 0.12 * s), cf * CFrame.new(0, -seg / 2, 0), skin, { name = "Tail" })
		cf = cf * CFrame.new(0, -seg * 0.9, 0)
	end
end

local function dressWhis(m: Model)
	local head = m:FindFirstChild("Head") :: BasePart
	local ut = m:FindFirstChild("UpperTorso") :: BasePart
	local lt = m:FindFirstChild("LowerTorso") :: BasePart
	if not head or not ut or not lt then return end
	local s = head.Size.Y
	local skin = head.Color
	local robe = Color3.fromRGB(120, 30, 50)
	-- uzun tünd qırmızı xalat (qolları da), mavi əllər
	recolor(m, { "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }, robe, Enum.Material.Fabric)
	recolor(m, { "LeftHand", "RightHand" }, skin)
	recolor(m, { "LeftFoot", "RightFoot" }, Color3.fromRGB(30, 30, 40))
	part(m, Vector3.new(lt.Size.X * 1.06, lt.Size.Y * 4.2, lt.Size.Z * 1.12), lt.CFrame * CFrame.new(0, -lt.Size.Y * 1.7, 0), robe, { material = Enum.Material.Fabric, name = "Robe" })
	-- qara döş zirehi + ağ naxış
	part(m, Vector3.new(ut.Size.X * 1.04, ut.Size.Y * 0.75, ut.Size.Z * 1.1), ut.CFrame * CFrame.new(0, -ut.Size.Y * 0.05, 0), Color3.fromRGB(20, 20, 26), { material = Enum.Material.Metal, name = "Cuirass" })
	part(m, Vector3.new(ut.Size.X * 0.5, ut.Size.Y * 0.08, 0.04 * s), ut.CFrame * CFrame.new(0, ut.Size.Y * 0.05, -ut.Size.Z * 0.57), Color3.fromRGB(235, 235, 245), { material = Enum.Material.Neon })
	-- boyunda narıncı-qızıl halqa
	part(m, Vector3.new(0.25 * s, ut.Size.X * 1.0, ut.Size.X * 1.0), ut.CFrame * CFrame.new(0, ut.Size.Y * 0.48, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 140, 40), { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal, name = "NeckRing" })
	part(m, Vector3.new(0.27 * s, ut.Size.X * 0.78, ut.Size.X * 0.78), ut.CFrame * CFrame.new(0, ut.Size.Y * 0.48, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(20, 20, 26), { shape = Enum.PartType.Cylinder })
	-- hündür ağ saç (dik)
	part(m, Vector3.new(1.25 * s, 0.42 * s, 0.42 * s), head.CFrame * CFrame.new(0, 0.95 * s, 0.05 * s) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 245, 250), { shape = Enum.PartType.Cylinder, name = "Hair" })
	part(m, Vector3.new(0.5, 0.5, 0.5) * s, head.CFrame * CFrame.new(0, 1.55 * s, 0.05 * s), Color3.fromRGB(245, 245, 250), { shape = Enum.PartType.Ball, name = "HairTop" })
	-- mavi-yaşıl dodaq / gözlər
	for _, sx in ipairs({ -1, 1 }) do
		part(m, Vector3.new(0.18, 0.1, 0.05) * s, head.CFrame * CFrame.new(sx * 0.2 * s, 0.1 * s, -0.6 * s), Color3.fromRGB(150, 110, 200), { material = Enum.Material.Neon, name = "Eye" })
	end
	-- əsa: sağ əldə, başında süzülən parlaq kürə
	local hand = m:FindFirstChild("RightHand") :: BasePart
	if hand then
		local base = hand.CFrame * CFrame.new(0, -0.1 * s, 0)
		local len = 4.2 * s
		part(m, Vector3.new(len, 0.1 * s, 0.1 * s), base * CFrame.new(0, len * 0.35, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 40, 50), { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal, name = "Staff" })
		local top = base * CFrame.new(0, len * 0.85 + 0.35 * s, 0)
		part(m, Vector3.new(0.05 * s, 0.75 * s, 0.75 * s), top * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 170, 60), { shape = Enum.PartType.Cylinder, material = Enum.Material.Neon, name = "StaffRing" })
		local orb = part(m, Vector3.new(0.45, 0.45, 0.45) * s, top, Color3.fromRGB(120, 230, 255), { shape = Enum.PartType.Ball, material = Enum.Material.Neon, name = "StaffOrb" })
		local l = Instance.new("PointLight"); l.Color = orb.Color; l.Range = 12; l.Brightness = 2; l.Parent = orb
	end
end

local function makeGod(name: string, skin: Color3, robe: Color3, cf: CFrame, scale: number, dress: ((Model) -> ())?): Model?
	local ok, m = pcall(function()
		local d = Instance.new("HumanoidDescription")
		d.HeadColor = skin
		d.LeftArmColor = skin
		d.RightArmColor = skin
		d.TorsoColor = robe
		d.LeftLegColor = robe
		d.RightLegColor = robe
		if name == "Whis" then -- Whis: hündür və arıq (default R15 enli görünürdü)
			d.WidthScale = 0.72
			d.DepthScale = 0.75
			d.HeightScale = 1.08
		end
		return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	end)
	if not ok or not m then return nil end
	m.Name = name
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = name
		hum.MaxHealth = 1e9
		hum.Health = 1e9
	end
	pcall(function() m:ScaleTo(scale) end)
	if dress then pcall(dress, m) end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false end
	end
	m:PivotTo(cf)
	return m
end

local state = "Idle"
local fed, need = 0, 1
local offers: { [Player]: number } = {}
local lastOffer: { [Player]: number } = {}
local folder: Folder? = nil
local endsAt = 0

local function publish()
	workspace:SetAttribute("BEE_State", state)
	workspace:SetAttribute("BEE_Fed", fed)
	workspace:SetAttribute("BEE_Need", need)
end

local function leave()
	if folder then folder:Destroy() folder = nil end
	state = "Idle"
	offers = {}
	workspace:SetAttribute("BEE_At", now() + E.interval)
	publish()
end

local function setBuff(p: Player, mult: number, secs: number)
	p:SetAttribute("BeerusMult", mult)
	p:SetAttribute("BeerusUntil", os.time() + secs)
end

local function finish(happy: boolean)
	if state ~= "Hungry" then return end
	if happy then
		local top, topN = nil, 0
		for p, n in pairs(offers) do
			if p.Parent then
				setBuff(p, E.happyMult, E.happySeconds)
				if n > topN then top, topN = p, n end
			end
		end
		if top then api("AddTraitShards", top, E.topShards) end
		remote:FireAllClients("Pleased", top and top.DisplayName or "")
		for _, p in ipairs(Players:GetPlayers()) do
			Notify.Send(p, offers[p] and ("😋 Beerus loved the feast! x" .. E.happyMult .. " Ki for " .. math.floor(E.happySeconds / 60) .. " min" .. (p == top and (" + " .. E.topShards .. " Trait Shards (best chef!)") or ""))
				or "😋 Beerus is satisfied and leaves the planet alone... (feed him next time for a Ki bonus!)", "success")
		end
	else
		for _, p in ipairs(Players:GetPlayers()) do
			setBuff(p, E.angryMult, E.angrySeconds)
			Notify.Send(p, ("💥 HAKAI! Beerus was not fed... x%g Ki for %d min"):format(E.angryMult, math.floor(E.angrySeconds / 60)), "error")
		end
		remote:FireAllClients("Hakai")
	end
	task.delay(3, leave)
end

local function offer(p: Player)
	if state ~= "Hungry" then return end
	local t = os.clock()
	if t - (lastOffer[p] or 0) < E.offerCooldown then
		Notify.Send(p, "Beerus is still chewing...", "info")
		return
	end
	if (offers[p] or 0) >= E.maxOffers then
		Notify.Send(p, "Beerus already ate everything you brought!", "info")
		return
	end
	local cost = math.max(E.minOffer, math.floor((tonumber(api("GetIncome", p)) or 0) * E.offerSeconds))
	if api("SpendKi", p, cost) ~= true then
		Notify.Send(p, "You need " .. cost .. " Ki to cook a meal for Beerus!", "error")
		return
	end
	lastOffer[p] = t
	offers[p] = (offers[p] or 0) + 1
	fed = math.min(need, fed + 1)
	publish()
	Notify.Send(p, "🍜 You served Beerus a meal (" .. cost .. " Ki)! " .. fed .. "/" .. need, "success")
	if fed >= need then finish(true) end
end

local function arrive()
	if state ~= "Idle" then return end
	local c = plazaPos()
	folder = Instance.new("Folder")
	folder.Name = "BeerusVisit"
	folder.Parent = workspace
	local base = CFrame.new(c + Vector3.new(0, 14, 0))
	local BEERUS_SKIN = Color3.fromRGB(150, 110, 170)
	local beerus = makeGod("Beerus", BEERUS_SKIN, BEERUS_SKIN, base, 1.5, dressBeerus)
	local whis = makeGod("Whis", Color3.fromRGB(150, 180, 230), Color3.fromRGB(120, 30, 50), base * CFrame.new(8, 1, 2), 1.6, dressWhis)
	if beerus then
		beerus.Parent = folder
		local root = beerus:FindFirstChild("HumanoidRootPart")
		if root then
			local pp = Instance.new("ProximityPrompt")
			pp.Name = "FeedBeerus"
			pp.ActionText = "Offer a meal"
			pp.ObjectText = "Beerus (hungry)"
			pp.HoldDuration = 0.5
			pp.MaxActivationDistance = E.promptRange
			pp.RequiresLineOfSight = false
			pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			pp.Parent = root
			pp.Triggered:Connect(offer)
		end
	end
	if whis then whis.Parent = folder end
	state = "Hungry"
	fed = 0
	need = E.needBase + E.needPerPlayer * #Players:GetPlayers()
	offers = {}
	endsAt = now() + E.duration
	workspace:SetAttribute("BEE_At", endsAt)
	publish()
	remote:FireAllClients("Arrive")
	for _, p in ipairs(Players:GetPlayers()) do
		Notify.Send(p, "😾 BEERUS has come to the Plaza: \"I'm hungry. Feed me... or I destroy this planet!\" (" .. math.floor(E.duration / 60) .. " min)", "error")
	end
end

-- Teleport düyməsi (BeerusUI): yalnız Beerus Plaza-dadırsa, boss döyüşündə / Time Chamber-də yox
local lastTp: { [Player]: number } = {}
remote.OnServerEvent:Connect(function(p: Player, kind)
	if kind ~= "Teleport" or state ~= "Hungry" then return end
	if p:GetAttribute("LegendaryState") or p:GetAttribute("BlackGokuState") or p:GetAttribute("InTimeChamber") or p:GetAttribute("ToP") then
		Notify.Send(p, "You can't teleport right now", "error")
		return
	end
	local t = os.clock()
	if t - (lastTp[p] or 0) < 3 then return end
	lastTp[p] = t
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local c = plazaPos()
	p.Character:PivotTo(CFrame.lookAt(c + Vector3.new(0, 4, 10), c + Vector3.new(0, 4, 0)))
end)

Players.PlayerRemoving:Connect(function(p)
	lastOffer[p] = nil
	lastTp[p] = nil
end)

workspace:SetAttribute("BEE_At", now() + E.firstDelay)
publish()
task.spawn(function()
	while true do
		task.wait(0.5)
		local t = now()
		if state == "Idle" and t >= (tonumber(workspace:GetAttribute("BEE_At")) or math.huge) then
			arrive()
		elseif state == "Hungry" then
			if t >= endsAt then finish(false) end
			-- Beerus yavaşca fırlanır (canlı görünsün)
			local b = folder and folder:FindFirstChild("Beerus")
			if b then b:PivotTo(b:GetPivot() * CFrame.Angles(0, 0.06, 0)) end
		end
	end
end)

local bf = Instance.new("BindableFunction")
bf.Name = "BeerusAdmin"
bf.OnInvoke = function(p: Player, mode)
	if mode == "arrive" then
		if state ~= "Idle" then return false, "Beerus is already here" end
		arrive()
		return true, "Beerus arrived at the Plaza"
	elseif mode == "feed" then
		if state ~= "Hungry" then return false, "Beerus is not here" end
		offers[p] = (offers[p] or 0) + 1
		fed = need
		finish(true)
		return true, "Beerus is pleased"
	elseif mode == "hakai" then
		if state ~= "Hungry" then return false, "Beerus is not here" end
		finish(false)
		return true, "Hakai!"
	elseif mode == "clear" then
		p:SetAttribute("BeerusUntil", nil)
		p:SetAttribute("BeerusMult", nil)
		return true, "Beerus buff/penalty cleared"
	end
	return false, "Unknown mode"
end
bf.Parent = ServerStorage
