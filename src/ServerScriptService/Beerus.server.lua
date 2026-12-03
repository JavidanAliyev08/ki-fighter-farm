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

local function makeGod(name: string, skin: Color3, robe: Color3, cf: CFrame, scale: number): Model?
	local ok, m = pcall(function()
		local d = Instance.new("HumanoidDescription")
		d.HeadColor = skin
		d.LeftArmColor = skin
		d.RightArmColor = skin
		d.TorsoColor = robe
		d.LeftLegColor = robe
		d.RightLegColor = robe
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
	local beerus = makeGod("Beerus", Color3.fromRGB(150, 110, 170), Color3.fromRGB(30, 25, 40), base, 1.5)
	local whis = makeGod("Whis", Color3.fromRGB(150, 180, 230), Color3.fromRGB(150, 40, 60), base * CFrame.new(8, 1, 2), 1.6)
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

Players.PlayerRemoving:Connect(function(p)
	lastOffer[p] = nil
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
