-- Script: ServerScriptService/Invasion
-- Frieza Force Invasion (EventConfig.Invasion): Plaza-ya Frieza əsgərləri enir, oyunçular klik ilə vurur (InvasionUI.client.lua),
-- əsgərlər bitəndə Golden Frieza çıxır. Remotes.Invasion: client -> server "Hit"; server -> hamı "Blast" (from, to), "Hit" (pos).
-- Vəziyyət: workspace atributları INV_State ("Idle"/"Soldiers"/"Frieza"), INV_At (növbəti / bitmə vaxtı), INV_Left, INV_HP, INV_Max.
-- Admin: ServerStorage.InvasionAdmin:Invoke(player, "start" | "frieza" | "end").
local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GameConfig"))
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local E = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventConfig")).Invasion
local Soldiers = require(ReplicatedStorage.Shared:WaitForChild("InvasionSoldiers"))
local Notify = require(script.Parent:WaitForChild("Modules"):WaitForChild("Notify"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local rr = remotes:FindFirstChild("Invasion") :: RemoteEvent?
if not rr then
	rr = Instance.new("RemoteEvent")
	rr.Name = "Invasion"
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
local function rootOf(p: Player): BasePart?
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not h or h.Health <= 0 or not r then return nil end
	return r
end

local function plazaPos(): Vector3
	local tp = workspace:FindFirstChild("TeleportPoints")
	local p = tp and tp:FindFirstChild("Plaza")
	if p and p:IsA("BasePart") then return p.Position end
	return Vector3.new(0, 2, 116)
end

local function groundAt(x: number, z: number, y: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
	local f = workspace:FindFirstChild("FriezaForce")
	if f then table.insert(ex, f) end
	params.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(Vector3.new(x, y + 120, z), Vector3.new(0, -260, 0), params)
	return hit and hit.Position.Y or y
end

---------------------------------------------------------------- NPC
-- Soldiers and Golden Frieza are sculpts from the fighter mesh library (Shared/InvasionSoldiers).
local RGB = Color3.fromRGB
local SKINS = { RGB(120, 200, 140), RGB(110, 150, 230), RGB(232, 140, 170), RGB(240, 170, 90), RGB(170, 120, 220), RGB(205, 205, 120) }
local SUIT = RGB(40, 42, 50)
local GOLD = RGB(246, 196, 58)

-- the Humanoid only walks and carries the HP bar; InvasionSoldiers.client.lua draws the sculpted body
local function hideBody(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Transparency = 1
		elseif d:IsA("Decal") then d:Destroy() end
	end
end

local function makeNpc(name: string, cf: CFrame, frieza: boolean): Model?
	local skin = SKINS[math.random(#SKINS)]
	local ok, model = pcall(function()
		local d = Instance.new("HumanoidDescription")
		if frieza then
			d.HeadColor = GOLD
			d.TorsoColor = GOLD
			d.LeftArmColor = GOLD
			d.RightArmColor = GOLD
			d.LeftLegColor = GOLD
			d.RightLegColor = GOLD
		else
			d.HeadColor = skin
			d.TorsoColor = SUIT
			d.LeftArmColor = SUIT
			d.RightArmColor = SUIT
			d.LeftLegColor = SUIT
			d.RightLegColor = SUIT
		end
		return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then return nil end
	if frieza then
		if Soldiers.Ready() then
			hideBody(model)
			model:SetAttribute("SoldierBoss", true)
		end
	else
		model:SetAttribute("SoldierElite", name:find("Elite") ~= nil)
		if Soldiers.Ready() then
			hideBody(model)
			model:SetAttribute("SoldierLook", math.random(#Soldiers.Looks))
		end
	end
	model.Name = name
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.WalkSpeed = frieza and 10 or 12
		hum.MaxHealth = 1e9 -- HP serverdə ayrıca sayılır (enemies[m].hp)
		hum.Health = 1e9
		hum.BreakJointsOnDeath = false
	end
	if frieza then pcall(function() model:ScaleTo(1.6) end) end
	model:PivotTo(cf)
	-- HP bar
	local head = model:FindFirstChild("Head")
	if head then
		local bb = Instance.new("BillboardGui")
		bb.Name = "InvBar"
		bb.Size = UDim2.fromOffset(frieza and 220 or 140, frieza and 44 or 34)
		bb.StudsOffset = Vector3.new(0, frieza and 6.5 or 3.6, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 160
		bb.Parent = head
		local t = Instance.new("TextLabel")
		t.Name = "Name"
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 0.55)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextStrokeTransparency = 0
		t.TextColor3 = frieza and Color3.fromRGB(255, 215, 90) or Color3.fromRGB(220, 180, 255)
		t.Text = name
		t.Parent = bb
		local bg = Instance.new("Frame")
		bg.Position = UDim2.fromScale(0, 0.62)
		bg.Size = UDim2.fromScale(1, 0.32)
		bg.BackgroundColor3 = Color3.fromRGB(30, 20, 40)
		bg.Parent = bb
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = frieza and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(200, 90, 255)
		fill.BorderSizePixel = 0
		fill.Parent = bg
	end
	local folder = workspace:FindFirstChild("FriezaForce")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "FriezaForce"
		folder.Parent = workspace
	end
	model.Parent = folder
	game:GetService("CollectionService"):AddTag(model, "SquadTarget") -- FollowSquad.client.lua: oyunçuların squad-ı hücum edir
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then pcall(function() root:SetNetworkOwner(nil) end) end
	return model
end

---------------------------------------------------------------- vəziyyət
local state = "Idle"
local enemies: { [Model]: { hp: number, max: number, frieza: boolean, nextShot: number } } = {}
local damage: { [Player]: number } = {}
local lastHit: { [Player]: number } = {}
local lastReflex: { [Player]: number } = {}
local endsAt = 0
local introUntil = 0 -- FriezaCutscene: enemies stand still until the intro is over

local function setState(s: string, at: number?)
	state = s
	workspace:SetAttribute("INV_State", s)
	if at then workspace:SetAttribute("INV_At", at) end
end

local function avgPower(): number
	local sum, n = 0, 0
	for _, p in ipairs(Players:GetPlayers()) do
		sum += tonumber(p:GetAttribute("PowerLevel")) or 0
		n += 1
	end
	return n > 0 and sum / n or 0
end

local function hitOf(p: Player): number
	return math.max(E.minHit, (tonumber(p:GetAttribute("PowerLevel")) or 0) * E.hitFraction)
end

local function publish()
	local left, hp, mx = 0, 0, 0
	for _, e in pairs(enemies) do
		left += 1
		if e.frieza then hp, mx = e.hp, e.max end
	end
	workspace:SetAttribute("INV_Left", left)
	workspace:SetAttribute("INV_HP", hp)
	workspace:SetAttribute("INV_Max", mx)
end

local function clear()
	for m in pairs(enemies) do m:Destroy() end
	enemies = {}
	local f = workspace:FindFirstChild("FriezaForce")
	if f then f:Destroy() end
end

local function finish(won: boolean)
	local total = 0
	for _, d in pairs(damage) do total += d end
	for p, d in pairs(damage) do
		if p.Parent and d > 0 then
			local share = total > 0 and d / total or 0
			local inc = tonumber(api("GetIncome", p)) or 0
			local secs = won and (E.baseSeconds + E.shareSeconds * share) or E.baseSeconds * 0.5
			local ki = math.max(E.minKi, math.floor(inc * secs))
			api("AddKi", p, ki)
			Notify.Send(p, won and ("🏆 Golden Frieza retreats! You dealt %d%% of the damage: +%s Ki"):format(math.floor(share * 100 + 0.5), GameConfig.FormatKi(ki, p))
				or ("Frieza escaped with his army... +%s Ki for fighting back"):format(GameConfig.FormatKi(ki, p)), won and "success" or "info")
			-- Frieza Namek Dragon Ball-larını ovlayırdı: qalibiyyətdə 10%+ ziyan verən hər kəsə 1 Namek top (FarmLife / Porunga)
			if won and share >= 0.1 then api("AddNamekBalls", p, 1, "Frieza Force") end
		end
	end
	damage = {}
	workspace:SetAttribute("INV_Won", won) -- the client lets a beaten boss fall
	clear()
	publish()
	setState("Idle", now() + E.interval)
end

local function spawnFrieza()
	local c = plazaPos()
	local y = groundAt(c.X, c.Z, c.Y)
	local m = makeNpc("Golden Frieza", CFrame.new(c.X, y + 6, c.Z), true)
	if not m then finish(true) return end
	local hp = math.max(E.minHit * E.friezaHitsPerPlayer, avgPower() * E.hitFraction * E.friezaHitsPerPlayer) * math.max(1, #Players:GetPlayers())
	enemies[m] = { hp = hp, max = hp, frieza = true, nextShot = os.clock() + 3 }
	setState("Frieza")
	publish()
	for _, p in ipairs(Players:GetPlayers()) do
		Notify.Send(p, "👑 GOLDEN FRIEZA has arrived at the Plaza! \"You monkeys will pay for this!\"", "error")
	end
end

local function startInvasion()
	if state ~= "Idle" then return end
	clear()
	damage = {}
	local c = plazaPos()
	local n = E.soldiers + E.soldiersPerPlayer * #Players:GetPlayers()
	local hp = math.max(E.minHit * E.soldierHits, avgPower() * E.hitFraction * E.soldierHits)
	local rng = Random.new()
	for i = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(8, E.spread)
		local x, z = c.X + math.cos(a) * d, c.Z + math.sin(a) * d
		local y = groundAt(x, z, c.Y)
		local m = makeNpc(i % 4 == 0 and "Frieza Force Elite" or "Frieza Soldier", CFrame.new(x, y + 4, z), false)
		if m then enemies[m] = { hp = hp, max = hp, frieza = false, nextShot = os.clock() + rng:NextNumber(2, 5) } end
	end
	introUntil = now() + (E.introTime or 0)
	endsAt = introUntil + E.duration
	workspace:SetAttribute("INV_IntroAt", now())
	setState("Soldiers", endsAt)
	publish()
	for _, p in ipairs(Players:GetPlayers()) do
		Notify.Send(p, "🛸 FRIEZA FORCE INVASION! Soldiers landed at the Plaza - go there and click to punch them!", "error")
	end
end

local function damageEnemy(m: Model, amount: number, by: Player?)
	local e = enemies[m]
	if not e then return end
	e.hp = math.max(0, e.hp - amount)
	if by then damage[by] = (damage[by] or 0) + amount end
	local head = m:FindFirstChild("Head")
	local bar = head and head:FindFirstChild("InvBar")
	local fill = bar and bar:FindFirstChild("Fill", true)
	if fill then (fill :: Frame).Size = UDim2.fromScale(e.hp / e.max, 1) end
	if e.hp <= 0 then
		enemies[m] = nil
		m:Destroy()
		if e.frieza then
			finish(true)
			return
		end
		local left = 0
		for _ in pairs(enemies) do left += 1 end
		if left == 0 and state == "Soldiers" then spawnFrieza() end
	end
	publish()
end

remote.OnServerEvent:Connect(function(p: Player, kind)
	if (kind ~= "Hit" and kind ~= "Reflex") or state == "Idle" then return end
	local t = os.clock()
	local mult = 1
	if kind == "Reflex" then
		-- refleks düyməsi (InvasionUI): ayrıca cooldown, zərbə x reflexMult
		if t - (lastReflex[p] or 0) < (E.reflexCooldown or 0.5) then return end
		lastReflex[p] = t
		mult = E.reflexMult or 4
	else
		if t - (lastHit[p] or 0) < E.hitCooldown then return end
		lastHit[p] = t
	end
	local root = rootOf(p)
	if not root then return end
	local best, bd
	for m in pairs(enemies) do
		local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			local d = (r.Position - root.Position).Magnitude
			local reach = E.hitRange + (enemies[m].frieza and 6 or 0) + (kind == "Reflex" and 10 or 0)
			if d <= reach and (not bd or d < bd) then best, bd = m, d end
		end
	end
	if best then
		local r = best:FindFirstChild("HumanoidRootPart") :: BasePart
		remote:FireAllClients("Hit", r.Position)
		damageEnemy(best, hitOf(p) * mult, p)
	end
end)

Players.PlayerRemoving:Connect(function(p)
	lastHit[p] = nil
	lastReflex[p] = nil
end)

-- Follow squad (SquadFollow): sahibin fighterləri yaxındakı düşmənə avtomatik zərər vurur (saniyədə 1 dəfə)
local function squadTick()
	if state == "Idle" or now() < introUntil then return end
	for _, p in ipairs(Players:GetPlayers()) do
		local root = rootOf(p)
		local json = p:GetAttribute("FollowSquad")
		if root and type(json) == "string" and #json > 2 then
			local best, bd
			for m in pairs(enemies) do
				local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r then
					local d = (r.Position - root.Position).Magnitude
					if d <= (E.squadRange or 45) and (not bd or d < bd) then best, bd = m, d end
				end
			end
			if best then damageEnemy(best, hitOf(p) * (E.squadHitsPerSec or 1.5), p) end
		end
	end
end
task.spawn(function()
	while true do
		task.wait(1)
		pcall(squadTick)
	end
end)

-- əsas dövr: düşmənlər hərəkət edir və Ki atır
setState("Idle", now() + E.firstDelay)
task.spawn(function()
	while true do
		task.wait(0.3)
		local t = now()
		if state == "Idle" then
			if t >= (tonumber(workspace:GetAttribute("INV_At")) or math.huge) then startInvasion() end
		else
			if t >= endsAt then
				finish(false)
			elseif t < introUntil then
				workspace:SetAttribute("INV_At", endsAt)
			else
				local clock = os.clock()
				for m, e in pairs(enemies) do
					local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
					local hum = m:FindFirstChildOfClass("Humanoid")
					if r and hum then
						local best, bd
						for _, p in ipairs(Players:GetPlayers()) do
							local pr = rootOf(p)
							if pr then
								local d = (pr.Position - r.Position).Magnitude
								if d <= E.shootRange and (not bd or d < bd) then best, bd = p, d end
							end
						end
						if best then
							local pr = rootOf(best) :: BasePart
							hum:MoveTo(bd > 12 and pr.Position or r.Position) -- stop in front of the player
							if clock >= e.nextShot then
								e.nextShot = clock + (e.frieza and E.friezaShootEvery or E.shootEvery)
								local from = r.Position + Vector3.new(0, 1.5, 0)
								local flat = Vector3.new(pr.Position.X - r.Position.X, 0, pr.Position.Z - r.Position.Z)
								if flat.Magnitude > 0.1 then -- out of the arm cannon / the boss's hand
									local feet = r.Position - Vector3.new(0, hum.HipHeight + r.Size.Y / 2, 0)
									from = CFrame.lookAlong(feet, flat.Unit) * (e.frieza and Soldiers.BossMuzzle * Soldiers.BossScale
										or Soldiers.Muzzle * Soldiers.ScaleOf(m:GetAttribute("SoldierElite") == true))
								end
								remote:FireAllClients("Blast", from, pr.Position, m)
								local ph = best.Character and best.Character:FindFirstChildOfClass("Humanoid")
								if ph and best:GetAttribute("GodMode") ~= true then
									task.delay(0.35, function()
										if ph.Parent then ph:TakeDamage(e.frieza and E.friezaDamage or E.shootDamage) end
									end)
								end
							end
						end
					end
				end
				workspace:SetAttribute("INV_At", endsAt)
			end
		end
	end
end)

-- admin
local bf = Instance.new("BindableFunction")
bf.Name = "InvasionAdmin"
bf.OnInvoke = function(p: Player, mode)
	if mode == "start" then
		if state ~= "Idle" then return false, "Invasion already running" end
		startInvasion()
		return true, "Frieza Force invaded the Plaza"
	elseif mode == "frieza" then
		if state == "Idle" then startInvasion() end
		for m in pairs(enemies) do if not enemies[m].frieza then m:Destroy() enemies[m] = nil end end
		if state ~= "Frieza" then spawnFrieza() end
		return true, "Golden Frieza spawned"
	elseif mode == "end" then
		if state == "Idle" then return false, "No invasion" end
		finish(false)
		return true, "Invasion ended"
	end
	return false, "Unknown mode"
end
bf.Parent = ServerStorage
