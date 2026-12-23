-- Script: ServerScriptService/ToPServer
-- Tournament of Power (ToPConfig): qeydiyyat (Tenkaichi Budokai meydançasında prompt "JoinToP") -> göydəki səhnə ->
-- ring-out döyüşü (oyunçular + Pride Trooper botları). Remotes.ToP: client -> server "Hit" (baxış istiqaməti);
-- server -> client "Knock" (sürət), "End" (nəticə). Vəziyyət: workspace atributları ToP_State / ToP_At / ToP_Alive / ToP_Ends.
-- Oyunçu atributu ToP = "Fight" (döyüşdə). Admin: ServerStorage.ToPAdmin:Invoke(player, "start" | "join").
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GameConfig"))
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ToPConfig"))
local Notify = require(script.Parent:WaitForChild("Modules"):WaitForChild("Notify"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local r = remotes:FindFirstChild("ToP") :: RemoteEvent?
if not r then
	r = Instance.new("RemoteEvent")
	r.Name = "ToP"
	r.Parent = remotes
end
local remote = r :: RemoteEvent

local function now(): number return workspace:GetServerTimeNow() end

local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local ok, res = pcall(fn.Invoke, fn, method, player, ...)
	return ok and res or nil
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local rt = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not h or h.Health <= 0 or not rt then return nil end
	return rt
end

local function arena(): Model?
	return workspace:FindFirstChild("TournamentOfPower") :: Model?
end

-- Budokai-ya qayıdış nöqtəsi
local function homeCF(): CFrame
	local t = workspace:FindFirstChild("InfinityTower")
	local tp = t and t:FindFirstChild("TeleportPoint")
	if tp and tp:IsA("BasePart") then return tp.CFrame end
	return CFrame.new(0, 10, 60)
end

local function sendTo(p: Player, cf: CFrame)
	local char = p.Character
	if not char then return end
	pcall(function() p:RequestStreamAroundAsync(cf.Position, 5) end)
	local rt = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if rt then rt.AssemblyLinearVelocity = Vector3.zero end
	char:PivotTo(cf)
end

---------------------------------------------------------------- vəziyyət
local state = "Idle"
local queue: { [Player]: boolean } = {}
local M = nil -- { players = { [Player] = { kos, lastBy, lastAt } }, bots = { [Model] = {...} }, ends }
local lastHit: { [Player]: number } = {}

local function setState(s: string, at: number?)
	state = s
	workspace:SetAttribute("ToP_State", s)
	if at then workspace:SetAttribute("ToP_At", at) end
end

local function aliveCount(): number
	if not M then return 0 end
	local n = 0
	for p in pairs(M.players) do if p.Parent and p:GetAttribute("ToP") == "Fight" then n += 1 end end
	for _ in pairs(M.bots) do n += 1 end
	return n
end

---------------------------------------------------------------- botlar (Pride Troopers)
local BOT_NAMES = { "Pride Trooper", "Pride Trooper Elite", "Universe 11 Warrior", "Pride Trooper Captain" }
local function makeBot(cf: CFrame, i: number): Model?
	local ok, model = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = Color3.fromRGB(235, 200, 170)
		desc.TorsoColor = Color3.fromRGB(200, 30, 40)
		desc.LeftArmColor = Color3.fromRGB(30, 30, 35)
		desc.RightArmColor = Color3.fromRGB(30, 30, 35)
		desc.LeftLegColor = Color3.fromRGB(200, 30, 40)
		desc.RightLegColor = Color3.fromRGB(200, 30, 40)
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then return nil end
	model.Name = BOT_NAMES[(i - 1) % #BOT_NAMES + 1]
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = C.Bot.speed
		hum.DisplayName = model.Name
		hum.BreakJointsOnDeath = false
	end
	model:PivotTo(cf)
	model.Parent = arena() or workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then pcall(function() root:SetNetworkOwner(nil) end) end
	return model
end

local function knockModel(model: Model, vel: Vector3)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not root then return end
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	root.AssemblyLinearVelocity = vel
end

-- hədəfi itələ: oyunçu öz personajına sahibdir -> client tətbiq edir; bot -> server
local function knock(target, fromPos: Vector3, power: number, lift: number, by: Player?)
	local root: BasePart?
	if typeof(target) == "Instance" and target:IsA("Player") then
		root = rootOf(target)
	else
		root = target:FindFirstChild("HumanoidRootPart")
	end
	if not root then return end
	local out = Vector3.new(root.Position.X - fromPos.X, 0, root.Position.Z - fromPos.Z)
	out = out.Magnitude > 0.1 and out.Unit or Vector3.new(1, 0, 0)
	local vel = out * power + Vector3.new(0, lift, 0)
	if typeof(target) == "Instance" and target:IsA("Player") then
		remote:FireClient(target, "Knock", vel)
		local e = M and M.players[target]
		if e then e.lastBy, e.lastAt = by, os.clock() end
	else
		knockModel(target, vel)
		local b = M and M.bots[target]
		if b then b.lastBy, b.lastAt = by, os.clock() end
	end
end

---------------------------------------------------------------- döyüş
local function eliminate(p: Player, reason: string)
	local e = M and M.players[p]
	if not e then return end
	p:SetAttribute("ToP", "Out")
	if e.lastBy and e.lastBy ~= p and os.clock() - (e.lastAt or 0) < 8 and M.players[e.lastBy] then
		M.players[e.lastBy].kos += 1
		Notify.Send(e.lastBy, "💥 You knocked " .. p.DisplayName .. " off the stage!", "success")
	end
	Notify.Send(p, reason, "error")
	task.delay(1.5, function()
		if p.Parent and rootOf(p) then sendTo(p, homeCF()) end
	end)
end

local function endMatch()
	if not M then return end
	local m = M
	M = nil
	local winners = {}
	for p in pairs(m.players) do
		if p.Parent and p:GetAttribute("ToP") == "Fight" then table.insert(winners, p) end
	end
	local botsLeft = 0
	for b in pairs(m.bots) do botsLeft += 1 b:Destroy() end
	for p, e in pairs(m.players) do
		if p.Parent then
			local inc = tonumber(api("GetIncome", p)) or 0
			local won = table.find(winners, p) ~= nil
			local secs = C.Reward.joinSeconds + C.Reward.koSeconds * e.kos + (won and C.Reward.winSeconds or 0)
			local ki = math.max(C.Reward.minKi, math.floor(inc * secs))
			api("AddKi", p, ki)
			if won then api("AddTraitShards", p, C.Reward.winShards) end
			remote:FireClient(p, "End", { won = won, kos = e.kos, ki = ki, shards = won and C.Reward.winShards or 0, survivors = #winners, bots = botsLeft })
			Notify.Send(p, won and ("🏆 You SURVIVED the Tournament of Power! +" .. GameConfig.FormatKi(ki, p) .. " Ki, +" .. C.Reward.winShards .. " Trait Shards")
				or ("Tournament of Power over. +" .. GameConfig.FormatKi(ki, p) .. " Ki for fighting (" .. e.kos .. " knockouts)"), won and "success" or "info")
			local wasIn = p:GetAttribute("ToP") == "Fight"
			p:SetAttribute("ToP", nil)
			if wasIn and rootOf(p) then sendTo(p, homeCF()) end
		end
	end
	workspace:SetAttribute("ToP_Alive", 0)
	setState("Idle", now() + C.Interval)
end

local function startMatch()
	local a = arena()
	local list = {}
	for p in pairs(queue) do
		if p.Parent and rootOf(p) then table.insert(list, p) end
	end
	queue = {}
	if #list == 0 or not a then
		setState("Idle", now() + C.Interval)
		return
	end
	M = { players = {}, bots = {}, ends = now() + C.MatchTime }
	workspace:SetAttribute("ToP_Ends", M.ends)
	setState("Fight")
	local spawns = {}
	for i = 1, 12 do
		local s = a:FindFirstChild("Spawn" .. i)
		if s then table.insert(spawns, s.CFrame) end
	end
	for i, p in ipairs(list) do
		M.players[p] = { kos = 0 }
		p:SetAttribute("ToP", "Fight")
		sendTo(p, spawns[(i - 1) % #spawns + 1] + Vector3.new(0, 2, 0))
		Notify.Send(p, "⚔ TOURNAMENT OF POWER! Knock everyone off the stage - click to punch. Last ones standing win!", "success")
	end
	local nBots = math.clamp(C.MinFighters - #list, 0, C.MaxBots)
	for i = 1, nBots do
		local cf = spawns[(#list + i - 1) % #spawns + 1]
		local b = makeBot(cf + Vector3.new(0, 3, 0), i)
		if b then M.bots[b] = { nextHit = os.clock() + 2 } end
	end
end

-- client zərbəsi
remote.OnServerEvent:Connect(function(p: Player, kind, look)
	if kind ~= "Hit" or not M or not M.players[p] or p:GetAttribute("ToP") ~= "Fight" then return end
	local t = os.clock()
	if t - (lastHit[p] or 0) < C.Hit.cooldown then return end
	lastHit[p] = t
	local root = rootOf(p)
	if not root then return end
	local dir = typeof(look) == "Vector3" and Vector3.new(look.X, 0, look.Z) or Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, -1)
	local function inFront(pos: Vector3): boolean
		local rel = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z)
		if rel.Magnitude > C.Hit.range or math.abs(pos.Y - root.Position.Y) > 8 then return false end
		return rel.Magnitude < 2.5 or rel.Unit:Dot(dir) >= C.Hit.arc
	end
	for o in pairs(M.players) do
		local orr = o ~= p and o:GetAttribute("ToP") == "Fight" and rootOf(o)
		if orr and inFront(orr.Position) then knock(o, root.Position, C.Hit.knock, C.Hit.lift, p) end
	end
	for b in pairs(M.bots) do
		local br = b:FindFirstChild("HumanoidRootPart") :: BasePart?
		if br and inFront(br.Position) then knock(b, root.Position, C.Hit.knock, C.Hit.lift, p) end
	end
	remote:FireAllClients("Fx", root.Position + dir * 4)
end)

-- qeydiyyat promptu (Tenkaichi Budokai meydançası)
local function setupPrompt()
	for _ = 1, 60 do
		local t = workspace:FindFirstChild("InfinityTower")
		local ring = t and t:FindFirstChild("RingBase")
		if ring then
			local old = ring:FindFirstChild("JoinToP")
			if old then old:Destroy() end
			local pp = Instance.new("ProximityPrompt")
			pp.Name = "JoinToP"
			pp.ActionText = "Sign up"
			pp.ObjectText = C.PromptText
			pp.HoldDuration = 0.4
			pp.MaxActivationDistance = 22
			pp.RequiresLineOfSight = false
			pp.KeyboardKeyCode = Enum.KeyCode.G
			pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			pp.Parent = ring
			pp.Triggered:Connect(function(p: Player)
				if state == "Signup" then
					queue[p] = true
					Notify.Send(p, "✅ Signed up for the Tournament of Power! Stay ready...", "success")
				elseif state == "Fight" then
					Notify.Send(p, "The Tournament of Power is already running - wait for the next one", "error")
				else
					local left = math.max(0, (tonumber(workspace:GetAttribute("ToP_At")) or now()) - now())
					Notify.Send(p, ("Sign-up for the Tournament of Power opens in %d:%02d"):format(left // 60, math.floor(left % 60)), "info")
				end
			end)
			return pp
		end
		task.wait(2)
	end
	warn("[ToP] InfinityTower.RingBase not found - no sign-up prompt")
	return nil
end

local prompt
task.spawn(function() prompt = setupPrompt() end)

Players.PlayerRemoving:Connect(function(p)
	queue[p] = nil
	lastHit[p] = nil
	if M then M.players[p] = nil end
end)

-- əsas dövr
setState("Idle", now() + C.FirstDelay)
task.spawn(function()
	while true do
		task.wait(0.2)
		local t = now()
		if state == "Idle" and t >= (tonumber(workspace:GetAttribute("ToP_At")) or 0) then
			setState("Signup", t + C.SignupTime)
			for _, p in ipairs(Players:GetPlayers()) do
				Notify.Send(p, "⚔ The TOURNAMENT OF POWER sign-up is open! Go to the Tenkaichi Budokai ring (G) - " .. C.SignupTime .. "s", "success")
			end
		elseif state == "Signup" and t >= (tonumber(workspace:GetAttribute("ToP_At")) or 0) then
			startMatch()
		elseif state == "Fight" and M then
			local floorY = C.Origin.Y - C.FallDepth
			for p in pairs(M.players) do
				if p.Parent and p:GetAttribute("ToP") == "Fight" then
					local rt = rootOf(p)
					if not rt then
						eliminate(p, "You were knocked out of the Tournament of Power!")
					elseif rt.Position.Y < floorY or (rt.Position - C.Origin).Magnitude > 600 then
						eliminate(p, "💨 You fell off the stage! Eliminated from the Tournament of Power.")
					end
				end
			end
			-- botlar: hərəkət, zərbə, düşmə
			local clock = os.clock()
			for b, info in pairs(M.bots) do
				local br = b:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = b:FindFirstChildOfClass("Humanoid")
				if not br or not hum or br.Position.Y < floorY or hum.Health <= 0 then
					if info.lastBy and M.players[info.lastBy] and clock - (info.lastAt or 0) < 8 then
						M.players[info.lastBy].kos += 1
						Notify.Send(info.lastBy, "💥 You knocked a " .. b.Name .. " off the stage!", "success")
					end
					M.bots[b] = nil
					b:Destroy()
				else
					local best, bd
					for p in pairs(M.players) do
						local rt = p:GetAttribute("ToP") == "Fight" and rootOf(p)
						if rt then
							local d = (rt.Position - br.Position).Magnitude
							if not bd or d < bd then best, bd = p, d end
						end
					end
					if best then
						local rt = rootOf(best) :: BasePart
						hum:MoveTo(rt.Position)
						if bd <= C.Bot.range and clock >= info.nextHit then
							info.nextHit = clock + C.Bot.hitEvery
							knock(best, br.Position, C.Bot.knock, C.Bot.lift, nil)
							remote:FireAllClients("Fx", br.Position + (rt.Position - br.Position).Unit * 3)
						end
					end
				end
			end
			workspace:SetAttribute("ToP_Alive", aliveCount())
			-- bitmə: vaxt bitdi, oyunçu qalmadı, ya da yalnız 1 döyüşçü qaldı
			local playersAlive = 0
			for p in pairs(M.players) do if p.Parent and p:GetAttribute("ToP") == "Fight" then playersAlive += 1 end end
			if t >= M.ends or playersAlive == 0 or aliveCount() <= 1 then
				endMatch()
			end
		end
		if prompt then
			if state == "Signup" then
				prompt.ActionText = ("Sign up (%ds)"):format(math.ceil(math.max(0, (tonumber(workspace:GetAttribute("ToP_At")) or t) - t)))
			elseif state == "Fight" then
				prompt.ActionText = "In progress"
			else
				local left = math.max(0, (tonumber(workspace:GetAttribute("ToP_At")) or t) - t)
				prompt.ActionText = ("Opens in %d:%02d"):format(left // 60, math.floor(left % 60))
			end
		end
	end
end)

-- admin
local bf = Instance.new("BindableFunction")
bf.Name = "ToPAdmin"
bf.OnInvoke = function(p: Player, mode)
	if mode == "start" then
		if state == "Fight" then return false, "Already running" end
		queue[p] = true
		setState("Signup", now() + 3)
		return true, "Tournament of Power starts in 3s (you are signed up)"
	elseif mode == "end" then
		if not M then return false, "No match" end
		endMatch()
		return true, "Match ended"
	end
	return false, "Unknown mode"
end
bf.Parent = ServerStorage
