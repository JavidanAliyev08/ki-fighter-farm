-- LocalScript: StarterPlayer/StarterPlayerScripts/FarmDuel
-- The living farm: every placed fighter near the camera fights a foe on its own pad.
-- Picture only. The server pays Ki as before and raises the plot attribute KiTick once per payout; each pad's fighter folder
-- carries KiRate (what that pad was paid) and Uid. A main hit shows exactly the payouts since the last one.
-- Also: fighters drop in when placed, fade out when removed, slots break open when unlocked (Shared/Combat/SlotFx).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = Shared:WaitForChild("Combat")
local Config = require(Shared:WaitForChild("GameConfig"))
local VisualSettings = require(Shared:WaitForChild("VisualSettings"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local Vfx = require(Shared:WaitForChild("Vfx")) :: any
local CombatFx = require(Shared:WaitForChild("CombatFx")) :: any
local HpBar = require(Shared:WaitForChild("HpBar"))
local KiOrbs = require(Shared:WaitForChild("KiOrbs"))
local Plan = require(Combat:WaitForChild("DuelPlan"))
local Loop = require(Combat:WaitForChild("ActorLoop"))
local Actor = require(Combat:WaitForChild("Actor"))
local Abilities = require(Combat:WaitForChild("Abilities"))
local FoeBuilder = require(Combat:WaitForChild("FoeBuilder"))
local SlotFx = require(Combat:WaitForChild("SlotFx"))
local RevealPlan = require(Shared:WaitForChild("RevealPlan"))

local V = Vector3.new
local GOLD = Color3.fromRGB(255, 215, 90)
local HEAL = 1.2 -- a fighter that was swapped out this long ago counts as new
local folder = Instance.new("Folder")
folder.Name = "KFF_Foes"
folder.Parent = workspace

local pads = {} -- [pad] = state (every pad of every plot)

local function chest(a): Vector3
	return a:muzzle("chest")
end

-- pad state ----------------------------------------------------------------------
local function fighterOf(st): (Model?, Instance?)
	local holder = st.pad:FindFirstChild("Fighter")
	return holder and holder:FindFirstChildWhichIsA("Model"), holder
end

local function mine(st): boolean
	return st.plot:GetAttribute("OwnerUserId") == player.UserId
end

-- the name/Ki label stays over the pad while the fighter moves around
local function pinLabel(st, model: Model, home: CFrame)
	local info = model:FindFirstChild("Info") :: BillboardGui?
	local head = model:FindFirstChild("Head") :: BasePart?
	if not info or not head then return end
	local p = st.labelPart
	if not p then
		p = Instance.new("Part")
		p.Name = "LabelAnchor"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Transparency, p.Size = 1, V(1, 1, 1)
		p.Parent = folder
		st.labelPart = p
	end
	p.CFrame = home * CFrame.new(0, 5.9 * model:GetScale(), 0)
	info.Adornee = p
end

local function dropFoe(st, how: string?)
	if st.bar then st.bar:destroy() st.bar = nil end
	local foe = st.foe
	st.foe, st.foeReady = nil, false
	if not foe then return end
	if how == "leave" then
		foe:leave(function() foe:destroy() end)
	else
		foe:destroy()
	end
end

local function spawnFoe(st)
	local a = st.actor
	if not a then return end
	st.foeN += 1
	local big = Plan.isBig(st.foeN) or st.forceBig == true
	st.forceBig = nil
	local f = Config.FighterById[st.id]
	local order = f and Config.RarityById[f.rarity].order or 1
	local family = Plan.family(order)
	local model = FoeBuilder.Build(family, st.foeN + st.slot, st.foeHome, big)
	model.Parent = folder
	local foe = Actor.new(model, FoeBuilder.Families[family].style)
	if not foe then
		model:Destroy()
		return
	end
	st.foe, st.big = foe, big
	st.hpMax = big and 12 or 6
	st.hp = st.hpMax
	st.foeReady = false
	foe:enter(big and "drop" or "walk", function() st.foeReady = st.foe == foe end)
	local head = model:FindFirstChild("Head") :: BasePart
	st.bar = HpBar.new(head, { width = big and 120 or 84, height = big and 13 or 10, offset = 1.7 * foe.scale, color = big and Color3.fromRGB(255, 90, 70) or nil })
end

-- end a battle: the fighter goes back to the middle of the pad and to FighterIdle
local function stop(st, how: string?)
	if not st.on then return end
	st.on = false
	st.startAt = nil
	dropFoe(st, how)
	local a = st.actor
	st.actor = nil
	if a then
		local info = a.model:FindFirstChild("Info") :: BillboardGui?
		local head = a.model:FindFirstChild("Head") :: BasePart?
		if info and head then info.Adornee = head end
		if a.model.Parent then a:release() else a:destroy() end
	end
	if st.labelPart then
		st.labelPart:Destroy()
		st.labelPart = nil
	end
end

local function adopt(st, model: Model): any
	local a = Actor.adopt(model, st.id, st.uid)
	if not a then return nil end
	local base = a.origin
	local side = (st.slot % 2 == 0 and 1 or -1) * base.RightVector
	local s = a.scale
	local d = 3.3 + math.max(0, s - 1) * 1.6
	st.home = CFrame.lookAlong(base.Position - side * d, side)
	st.foeHome = CFrame.lookAlong(base.Position + side * 3.6, -side)
	a:setHome(st.home)
	pinLabel(st, model, st.home)
	return a
end

local function start(st)
	local model, holder = fighterOf(st)
	if not model or not holder or not Loop.Rigs[model] or Loop.Owns(model) then return end
	st.model, st.id, st.uid = model, model:GetAttribute("FighterId"), holder:GetAttribute("Uid")
	st.actor = adopt(st, model)
	if not st.actor then return end
	st.on = true
	st.foeN = st.foeN or 0
	st.owed, st.pend, st.n = 0, 0, 0
	st.busy = os.clock() + 0.4
	spawnFoe(st)
	if st.fresh then -- first battle after this fighter was placed
		st.fresh = nil
		if mine(st) then SlotFx.Start(st.pad) end
	end
end

-- the hit that shows the payout ----------------------------------------------------
local function land(st, foe)
	if not st.on or st.foe ~= foe then return end
	local owed, n = st.owed, st.pend
	st.owed, st.pend = 0, 0
	local cam = workspace.CurrentCamera
	local pos = chest(foe)
	local near = cam and (cam.CFrame.Position - pos).Magnitude < Plan.NumberRange
	if owed > 0 and near and mine(st) and VisualSettings.Get("MyFX") then
		CombatFx.damageNumber(pos + V(0, 2.2 * foe.scale, 0), "+" .. Config.FormatKi(owed), GOLD, false, 0.62)
		KiOrbs.Fly(pos, 1)
	end
	st.hp -= math.max(n, 1)
	if st.bar then st.bar:set(st.hp / st.hpMax) end
	if st.hp > 0 then return end
	-- knock-out
	local a = st.actor
	if st.bar then st.bar:destroy() st.bar = nil end
	st.foe, st.foeReady = nil, false
	if VisualSettings.FxAllowed(st.pad) then
		Vfx.burst("ember", pos, foe.color, st.big and 22 or 12, st.big and 1.5 or 1)
		Vfx.groundRing(V(pos.X, st.foeHome.Y + 0.2, pos.Z), foe.color, st.big and 8 or 5, 0.45)
	end
	if near and mine(st) and VisualSettings.Get("MyFX") then KiOrbs.Fly(pos, st.big and 5 or 3, foe.color) end
	foe:fall(foe.home.Position - a.home.Position, function() foe:destroy() end)
	task.delay(0.3, function()
		if st.on and not st.foe then spawnFoe(st) end
	end)
end

local function strike(st, now: number)
	local a, foe = st.actor, st.foe
	st.startAt = nil
	st.n += 1
	local target = chest(foe)
	local dir = foe.home.Position - a.home.Position
	local function onHit(_pos, k: number)
		GameAudio.sfx("farmPunch", { pos = target, vol = mine(st) and 1 or 0.6, world = true })
		if st.foe == foe then foe:hurt(dir, k) end
	end
	local function onContact() land(st, foe) end
	local len
	if (st.n % Plan.SignatureEvery == 0 or st.forceSignature) and a:ability(target, onHit, onContact) then
		len = Abilities.Of(st.id).dur + 0.1
	else
		len = a:attack(target, onHit, onContact) + 0.22
	end
	st.forceSignature = nil
	st.busy = now + len
	-- the foe strikes back now and then (no effect on anything, it only looks alive)
	if st.n % Plan.FoeAttackEvery == 2 then
		st.busy += 0.35
		task.delay(len + 0.02, function()
			if not st.on or st.foe ~= foe or not st.foeReady or st.hp <= 0 then return end
			foe:attack(chest(a), function(_p, k)
				if st.actor == a and not a.act then a:hurt(-dir, k * 0.6) end
			end)
		end)
	end
end

-- payout tick of a plot -------------------------------------------------------------
local function tick(plot: Instance)
	local now = os.clock()
	for _, st in pairs(pads) do
		if st.on and st.plot == plot then
			local _, holder = fighterOf(st)
			local rate = holder and tonumber(holder:GetAttribute("KiRate")) or 0
			if rate > 0 then
				st.owed += rate
				st.pend += 1
				if not st.startAt or st.pend == Plan.cadence(st.actor.style.id) then st.startAt = now + Plan.delay(st.slot) end
			end
		end
	end
end

-- every frame: follow rebuilt models, start attacks ----------------------------------
local function step()
	local now = os.clock()
	for _, st in pairs(pads) do
		if st.on then
			local model, holder = fighterOf(st)
			if model ~= st.model then
				if model and holder and holder:GetAttribute("Uid") == st.uid and model:GetAttribute("FighterId") == st.id then
					-- same fighter, rebuilt by a level-up: the new model takes over where the old one stood
					if Loop.Rig(model) then
						local old = st.actor
						st.model = model
						st.actor = adopt(st, model)
						if st.actor and old then st.actor:inherit(old) end
						if old then old:destroy() end
						st.busy = now + 0.15
						if not st.actor then stop(st) end
					elseif not st.lostAt then
						st.lostAt = now
					elseif now - st.lostAt > 0.5 then
						st.lostAt = nil
						stop(st)
					end
				elseif model or not st.lostAt then
					if model then stop(st, "leave") else st.lostAt = now end
				elseif now - st.lostAt > 0.15 then
					st.lostAt = nil
					stop(st, "leave")
				end
			else
				st.lostAt = nil
				if st.startAt and now >= st.startAt and now >= st.busy and st.foeReady and st.foe and st.pend >= Plan.cadence(st.actor.style.id) then
					strike(st, now)
				end
			end
		end
	end
end
RunService.PreRender:Connect(step)

-- which pads fight --------------------------------------------------------------------
local function choose()
	local list = {}
	local cam = workspace.CurrentCamera
	if cam and VisualSettings.Get("FarmBattles") then
		local eye = cam.CFrame.Position
		for pad, st in pairs(pads) do
			local model, holder = fighterOf(st)
			if model and holder and (tonumber(holder:GetAttribute("KiRate")) or 0) > 0 and not st.introUntil and VisualSettings.FighterVisible(pad) then
				local d = (pad.Position - eye).Magnitude
				if d < Plan.Range then
					local _, seen = cam:WorldToViewportPoint(pad.Position + V(0, 4, 0))
					table.insert(list, { key = pad, dist = d, seen = seen, mine = mine(st), active = st.on })
				end
			end
		end
	end
	local picked = Plan.pick(list, Vfx.low() and Loop.Limit.Phone or Loop.Limit.PC)
	for pad, st in pairs(pads) do
		if picked[pad] and not st.on then
			start(st)
		elseif st.on and not picked[pad] then
			stop(st)
		end
	end
end
task.spawn(function()
	while true do
		task.wait(0.4)
		local ok, err = pcall(choose)
		if not ok then warn("[FarmDuel]", err) end
	end
end)
VisualSettings.Changed:Connect(function(key)
	if key == "FarmBattles" or key == "OtherFighters" then choose() end
end)

-- fighters come and go ------------------------------------------------------------------
local function arrived(st, holder: Instance)
	local uid = holder:GetAttribute("Uid")
	local t = os.clock()
	local known = t - st.born > 3 and t - (st.plotSince or t) > 3 -- not while joining or when a plot gets its owner
	local same = st.lastUid ~= nil and st.lastUid == uid and t - (st.lastGone or 0) < HEAL
	st.lastUid = uid
	if not known or same then return end
	st.fresh = true
	st.foeN = 0
	if not VisualSettings.FighterVisible(st.pad) then return end
	-- wait for the rig, then let the fighter drop onto its pad
	local hatched = holder:GetAttribute("Hatched") == true
	local waits = hatched and mine(st) -- my own hatch stays hidden until RevealPresenter shows it
	st.introUntil = t + (waits and RevealPlan.Timeout + 2 or 2)
	task.spawn(function()
		local model
		repeat
			model = fighterOf(st)
			if model and Loop.Rigs[model] then break end
			RunService.PreRender:Wait()
		until os.clock() > t + 1.5 or holder.Parent == nil
		if not model or not Loop.Rigs[model] or Loop.Owns(model) then
			st.introUntil = nil
			return
		end
		local a = Actor.adopt(model, model:GetAttribute("FighterId"), uid)
		if not a then
			st.introUntil = nil
			return
		end
		if waits then
			a:hide(true)
			repeat RunService.PreRender:Wait() until RevealPlan.IsShown(uid) or os.clock() > t + RevealPlan.Timeout or not model.Parent
			if not model.Parent then
				a:destroy()
				st.introUntil = nil
				return
			end
			a:hide(false)
		elseif hatched and VisualSettings.FxAllowed(st.pad) then
			-- a neighbour's hatch: pillar in the rarity colour, no screen effects
			local f = Config.FighterById[model:GetAttribute("FighterId")]
			local r = f and Config.RarityById[f.rarity]
			if r then SlotFx.Pillar(st.pad, r.color, r.order) end
		end
		a:enter(hatched and "warp" or "drop", function()
			if model.Parent then a:release() else a:destroy() end
			st.introUntil = nil
		end)
		task.delay(1.2, function()
			if Loop.Owns(model) and not st.on then a:release() end
			st.introUntil = nil
		end)
	end)
end

local function addPad(plot: Instance, pad: Instance)
	local slot = tonumber(string.match(pad.Name, "^Pad(%d+)$"))
	if not slot or not pad:IsA("BasePart") or pads[pad] then return end
	local st = { pad = pad, plot = plot, slot = slot, on = false, foeN = 0, born = os.clock(), plotSince = os.clock(), owed = 0, pend = 0, n = 0, busy = 0 }
	pads[pad] = st
	local holder = pad:FindFirstChild("Fighter")
	if holder then st.lastUid = holder:GetAttribute("Uid") end
	pad.ChildAdded:Connect(function(c)
		if c.Name == "Fighter" then arrived(st, c) end
	end)
	pad.ChildRemoved:Connect(function(c)
		if c.Name ~= "Fighter" then return end
		st.lastGone = os.clock()
		local uid = c:GetAttribute("Uid")
		task.delay(0.2, function() -- a rebuild puts the same fighter back at once
			local _, h = fighterOf(st)
			if (not h or h:GetAttribute("Uid") ~= uid) and os.clock() - st.plotSince > 3 then SlotFx.Leave(pad) end
		end)
	end)
	SlotFx.WatchLock(pad, slot, function() return mine(st) and os.clock() - st.plotSince > 3 end)
end

local function addPlot(plot: Instance)
	local folderPads = plot:WaitForChild("Pads", 30)
	if not folderPads then return end
	for _, p in ipairs(folderPads:GetChildren()) do addPad(plot, p) end
	folderPads.ChildAdded:Connect(function(p) addPad(plot, p) end)
	plot:GetAttributeChangedSignal("KiTick"):Connect(function() tick(plot) end)
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		for _, st in pairs(pads) do
			if st.plot == plot then
				st.plotSince, st.lastUid = os.clock(), nil
				stop(st)
			end
		end
	end)
end
local plots = workspace:WaitForChild("Plots")
for _, p in ipairs(plots:GetChildren()) do task.spawn(addPlot, p) end
plots.ChildAdded:Connect(addPlot)

-- admin panel ------------------------------------------------------------------------------
local function each(fn: (any) -> ())
	for _, st in pairs(pads) do
		if st.on and mine(st) then fn(st) end
	end
end
function Plan.Hooks.Signature() each(function(st) st.forceSignature = true end) end
function Plan.Hooks.Big()
	each(function(st)
		st.forceBig = true
		st.hp = 1
	end)
end
function Plan.Hooks.Stats()
	local on, foes = 0, 0
	for _, st in pairs(pads) do
		if st.on then on += 1 end
		if st.foe then foes += 1 end
	end
	return { on = on, foes = foes, actors = Loop.Count(), ms = Loop.LastMs, parts = #folder:GetChildren() }
end
function Plan.Hooks.SlotFx()
	for _, st in pairs(pads) do
		if mine(st) and st.slot <= 4 then
			local fns = { SlotFx.Unlock, SlotFx.Start, SlotFx.Leave, SlotFx.Rank }
			fns[st.slot](st.pad, st.slot == 1 and 1 or "S", GOLD)
		end
	end
end
