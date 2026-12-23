-- LocalScript: StarterPlayer/StarterPlayerScripts/FriezaCutscene
-- Invasion intro (~16 s, local): a round invasion ship (Cutscene/InvasionShip) comes down out of the sky over the Plaza,
-- the hatch opens, the soldiers drop out one by one to the very spots where the server spawned them, then their leader
-- (the game's own LordBast fighter sculpt, same Aster art as the Beerus event) floats down in the hatch light, the camera
-- focuses on him (depth of field) and he says "It's time for my revenge." Starts when Invasion.server.lua sets workspace
-- attr INV_IntroAt (enemies stand still for EventConfig.Invasion.introTime). The ship then hovers over the Plaza for the
-- whole invasion (everyone sees it, also players who skipped or joined late) and flies away when INV_State goes back to
-- "Idle". Admin: Invasion "start".
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cutscene = Shared:WaitForChild("Cutscene")
local MiniCutscene = require(Cutscene:WaitForChild("MiniCutscene"))
local InvasionShip = require(Cutscene:WaitForChild("InvasionShip"))
local FighterBuilder = require(Shared:WaitForChild("FighterBuilder"))
local CollectionService = game:GetService("CollectionService")
local CalamityModels = require(Shared:WaitForChild("CalamityModels"))
local Rig = require(Shared:WaitForChild("FighterRig"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))
local Soldiers = require(Shared:WaitForChild("InvasionSoldiers"))

local V = Vector3.new
local RGB = Color3.fromRGB
local PURPLE = RGB(190, 90, 240)
local HATCH = RGB(255, 225, 160)
local HOVER = 52 -- ship centre above the Plaza ground
local T_SETTLE, T_OPEN, T_DROP, T_FRIEZA, T_LAND, T_CLOSE, T_END = 5.2, 5.6, 6.2, 9.6, 12.6, 12.8, 16.0
local LEADER_ID = "LordBast" -- the leader's look = this fighter (Aster sculpt)
local LEADER_NAME = "LORD BAST"
local LEADER_GROW = 1.45

local function easeOut(x: number): number
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) ^ 3
end
local function easeInOut(x: number): number
	x = math.clamp(x, 0, 1)
	return x < 0.5 and 4 * x * x * x or 1 - (-2 * x + 2) ^ 3 / 2
end

local function sceneParams(): RaycastParams
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	for _, pl in ipairs(Players:GetPlayers()) do if pl.Character then table.insert(ex, pl.Character) end end
	for _, n in ipairs({ "FriezaForce", "KFF_FriezaShip", "KFF_FriezaIntro" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ex, f) end
	end
	rp.FilterDescendantsInstances = ex
	return rp
end

-- The leader's landing spot: an open patch of floor near the Plaza centre (the centre has the fountain).
-- Returns the spot and the way the leader faces (away from the centre). Same result on every client.
local landingCache: { pos: Vector3, front: Vector3 }? = nil
local function findLanding(): (Vector3, Vector3)
	if landingCache then return landingCache.pos, landingCache.front end
	local tp = workspace:FindFirstChild("TeleportPoints")
	local p = tp and tp:FindFirstChild("Plaza")
	local c = (p and p:IsA("BasePart")) and p.Position or V(0, 2, 116)
	local rp = sceneParams()
	local cands = {}
	local floorY = math.huge
	for _, r in ipairs({ 22, 30, 38, 46 }) do
		for i = 0, 15 do
			local a = i / 16 * math.pi * 2 + math.pi / 2 -- start at +Z
			local xz = c + V(math.cos(a) * r, 0, math.sin(a) * r)
			local hit = workspace:Raycast(V(xz.X, c.Y + 80, xz.Z), V(0, -160, 0), rp)
			if hit then
				table.insert(cands, { pos = hit.Position, r = r, i = i })
				floorY = math.min(floorY, hit.Position.Y)
			end
		end
	end
	local best
	for _, cd in ipairs(cands) do
		if cd.pos.Y <= floorY + 1.5 then
			-- nothing standing in a 12 x 14 x 12 box above the spot
			local box = workspace:GetPartBoundsInBox(CFrame.new(cd.pos + V(0, 8, 0)), V(12, 14, 12), (function()
				local op = OverlapParams.new()
				op.FilterType = Enum.RaycastFilterType.Exclude
				op.FilterDescendantsInstances = rp.FilterDescendantsInstances
				return op
			end)())
			local blocked = false
			for _, b in ipairs(box) do
				if b.CanCollide or b.Transparency < 0.9 then blocked = true break end
			end
			if not blocked then
				local score = cd.r + math.min(cd.i, 16 - cd.i) * 2 -- close to the centre, prefer the +Z side
				if not best or score < best.score then best = { pos = cd.pos, score = score } end
			end
		end
	end
	local pos = best and best.pos or (cands[1] and cands[1].pos or c)
	local out = V(pos.X - c.X, 0, pos.Z - c.Z)
	local front = out.Magnitude > 1 and out.Unit or V(0, 0, 1)
	landingCache = { pos = pos, front = front }
	return pos, front
end

---------------------------------------------------------------- persistent ship
local ship: any = nil
local shipFolder: Folder? = nil
local shipHome: CFrame? = nil
local shipDriven = false -- the cutscene moves it
local leaving: number? = nil

local function ensureShip(): any
	if ship then return ship end
	local g = findLanding()
	shipHome = CFrame.new(g + V(0, HOVER, 0))
	shipFolder = Instance.new("Folder")
	shipFolder.Name = "KFF_FriezaShip"
	shipFolder.Parent = workspace
	ship = InvasionShip.new(shipHome :: CFrame)
	ship.model.Parent = shipFolder
	return ship
end

local function dropShip()
	if shipFolder then shipFolder:Destroy() end
	ship, shipFolder, shipHome, leaving = nil, nil, nil, nil
end

RunService.Heartbeat:Connect(function()
	if not ship or shipDriven then return end
	local t = os.clock()
	local home = shipHome :: CFrame
	if leaving then
		local k = (t - leaving) / 4
		if k >= 1 then dropShip() return end
		ship.Update(t, home + V(0, 400 * k * k, 0) + V(-120, 0, -160) * k * k)
	else
		ship.Update(t, home + V(0, math.sin(t * 0.8) * 1.2, 0))
	end
end)

local function onState()
	local st = workspace:GetAttribute("INV_State")
	if st == "Soldiers" or st == "Frieza" then
		ensureShip()
		leaving = nil
	elseif ship and not leaving then
		ship.SetHatch(0)
		ship.SetBeam(0)
		leaving = os.clock()
	end
end
workspace:GetAttributeChangedSignal("INV_State"):Connect(onState)
task.defer(onState)

---------------------------------------------------------------- cutscene
local function setHidden(root: Instance, hidden: boolean, store: { [Instance]: any })
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = hidden and 1 or 0
		elseif d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Light") then
			if hidden then
				if store[d] == nil then store[d] = d.Enabled end
				d.Enabled = false
			elseif store[d] ~= nil then
				d.Enabled = store[d]
			end
		end
	end
end

local function localCopy(m: Model): Model?
	local was = m.Archivable
	m.Archivable = true
	local c = m:Clone()
	m.Archivable = was
	if not c then return nil end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BillboardGui") or d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	return c
end

-- the leader's stance: arms crossed, chin up
local function crossedPose()
	local p = Rig.RestPose()
	p.uaR, p.laR = V(0.35, 0.6, -0.2), V(1.5, 0, 0)
	p.uaL, p.laL = V(0.35, -0.6, 0.2), V(1.5, 0, 0)
	p.head = V(-0.1, 0, 0)
	p.chest = V(-0.04, 0, 0)
	return p
end

local playing = false
local function play()
	if playing then return end
	-- wait for the soldiers to replicate (count stops growing)
	local force = workspace:WaitForChild("FriezaForce", 3)
	if not force then return end
	local last, stable = -1, 0
	for _ = 1, 20 do
		local n = #force:GetChildren()
		if n == last and n > 0 then
			stable += 1
			if stable >= 2 then break end
		else
			stable = 0
		end
		last = n
		task.wait(0.1)
	end
	if not MiniCutscene.canPlay() then return end
	local cs = MiniCutscene.start("FriezaIntro")
	if not cs then return end
	playing = true

	local fx = Instance.new("Folder")
	fx.Name = "KFF_FriezaIntro"
	fx.Parent = workspace
	local store = {}
	setHidden(force, true, store)
	local hideConn = force.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
	end)

	local g, front = findLanding()
	local sh = ensureShip()
	shipDriven = true
	local home = shipHome :: CFrame
	local hatchPos = home.Position + V(0, -12, 0)
	local right = front:Cross(V(0, 1, 0)).Unit
	cs:keepVisible(fx)
	cs:keepVisible(shipFolder :: Folder)

	-- soldiers: local copies drop from the hatch to where the server put them
	local troops = {}
	local i = 0
	for _, m in ipairs(force:GetChildren()) do
		if m:IsA("Model") then
			local look = m:GetAttribute("SoldierLook")
			local body = look and Soldiers.New(look, m:GetAttribute("SoldierElite") == true)
			local c = body and body.model or localCopy(m)
			if c then
				local target = m:GetPivot()
				local flat = V(g.X - target.Position.X, 0, g.Z - target.Position.Z)
				local face = flat.Magnitude > 0.5 and -flat.Unit or front
				local hit = workspace:Raycast(target.Position + V(0, 20, 0), V(0, -60, 0))
				local feetY = (hit and hit.Position.Y or target.Position.Y - 3)
				local _, size = c:GetBoundingBox()
				local up = body and 0 or size.Y / 2 -- sculpted soldiers have their pivot at the feet
				local stand = CFrame.lookAlong(V(target.Position.X, feetY + up, target.Position.Z), face)
				c:PivotTo(CFrame.new(0, -5000, 0))
				c.Parent = fx
				table.insert(troops, { model = c, body = body, up = up, ph = i * 1.7, stand = stand, at = T_DROP + i * 0.26, landed = false })
				i += 1
			end
		end
	end

	-- the leader (the game's LordBast fighter), arms crossed
	local landCF = CFrame.lookAt(V(g.X, g.Y, g.Z), V(g.X, g.Y, g.Z) + front)
	local ok, frieza = pcall(FighterBuilder.Build, LEADER_ID, 1, landCF)
	if not ok or not frieza then frieza = Instance.new("Model") end
	CollectionService:RemoveTag(frieza, "KFF_Fighter")
	for _, d in ipairs(frieza:GetDescendants()) do
		if d:IsA("BillboardGui") or d.Name == "RarityRing" then d:Destroy() end
	end
	pcall(function() frieza:ScaleTo(frieza:GetScale() * LEADER_GROW) end)
	frieza:PivotTo(landCF)
	frieza.Parent = fx
	-- head height above the feet (measured once, standing)
	local friezaHead = V(0, 7, 0)
	do
		local top
		for _, d in ipairs(frieza:GetDescendants()) do
			if d:IsA("BasePart") and (d:GetAttribute("Bone") == "Head" or d.Name == "Head") and d.Transparency < 1 then
				if not top or d.Position.Y > top.Position.Y then top = d end
			end
		end
		if top then friezaHead = V(0, top.Position.Y - landCF.Position.Y - top.Size.Y * 0.2, 0) end
	end
	local poser = CalamityModels.Poser(frieza)
	local pose = crossedPose()
	local function placeFrieza(cf: CFrame)
		if poser then poser.Apply(pose, cf) else frieza:PivotTo(cf) end
	end
	placeFrieza(landCF + V(0, -5000, 0))

	-- focus (depth of field) + a darker, colder look while the ship hangs over the Plaza
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "KFF_FriezaIntroDOF"
	dof.FarIntensity = 0
	dof.NearIntensity = 0
	dof.InFocusRadius = 8
	dof.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KFF_FriezaIntroCC"
	cc.Parent = Lighting

	local START = home * CFrame.new(-260, 320, -380)
	local t0 = os.clock()
	local settled, spoke = false, false
	local score = GameAudio.scene("FriezaIntro")
	score:bind(fx)
	score:music("invasion", { fade = 2 })
	score:loop("shipHover", { fade = 2.5 })
	local hatchHeard, leaderHeard = false, false
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local now = os.clock()
		-- mood
		local mood = math.clamp(t / 2, 0, 1) * (1 - math.clamp((t - (T_END - 1)) / 1, 0, 1))
		cc.TintColor = Color3.new(1, 1, 1):Lerp(RGB(230, 225, 255), mood)
		cc.Contrast = 0.15 * mood
		cc.Saturation = -0.1 * mood

		-- ship: curve in from the sky, settle with a little overshoot
		local k = easeOut(t / T_SETTLE)
		local pos = START.Position:Lerp(home.Position, k) + V(0, math.sin(k * math.pi) * 40, 0)
		local settleBob = t > T_SETTLE and math.sin((t - T_SETTLE) * 3) * 0.8 * math.exp(-(t - T_SETTLE)) or 0
		sh.Update(now, CFrame.new(pos + V(0, settleBob, 0)) * CFrame.Angles(0, 0, (1 - k) * 0.25))
		if not settled and t >= T_SETTLE then
			settled = true
			score:sfx("shipLand") score:sfx("bass", { vol = 0.6 })
			cs:shake(4, 1.2)
			Vfx.groundRing(g + V(0, 0.4, 0), RGB(240, 230, 210), 48, 1.4, 3)
			for a = 0, 5 do
				local ang = a / 6 * math.pi * 2
				Vfx.burst("dust", g + V(math.cos(ang) * 22, 1, math.sin(ang) * 22), RGB(225, 215, 200), 12, 4)
			end
		end
		local open = math.clamp((t - T_OPEN) / 0.8, 0, 1)
		if not hatchHeard and t >= T_OPEN then
			hatchHeard = true
			score:sfx("shipDoor")
			score:fade("shipHover", 0.4, 1.5)
		end
		if not leaderHeard and t >= T_FRIEZA then
			leaderHeard = true
			score:sfx("gong", { pitch = 0.75 })
		end
		sh.SetHatch(open)
		sh.SetBeam(open * (1 - math.clamp((t - T_FRIEZA - 0.8) / 1.4, 0, 1)), g.Y)

		-- soldiers drop out of the hatch in an arc
		for _, tr in ipairs(troops) do
			local u = (t - tr.at) / 0.9
			if u >= 0 then
				local from = hatchPos
				local to = tr.stand.Position
				local p = from:Lerp(to, math.clamp(u, 0, 1)) + V(0, math.sin(math.clamp(u, 0, 1) * math.pi) * 6, 0)
				local dust = not tr.landed and u >= 1
				if tr.body then
					local pose = Soldiers.Stance(now, tr.ph)
					if u < 1 then
						Soldiers.Crouch(pose, 0.4 * u)
						tr.body:Apply(pose, CFrame.lookAlong(p, tr.stand.LookVector) * CFrame.Angles((1 - u) * 0.7, 0, 0))
					else
						tr.landed = true
						Soldiers.Crouch(pose, 1 - easeInOut((u - 1) / 0.5)) -- stand up from the landing crouch
						tr.body:Apply(pose, tr.stand)
					end
				elseif u < 1 then
					tr.model:PivotTo(CFrame.lookAt(p, p + tr.stand.LookVector) * CFrame.Angles((1 - u) * 1.2, 0, 0))
				elseif not tr.landed then
					tr.landed = true
					tr.model:PivotTo(tr.stand * CFrame.new(0, -0.6, 0))
				else
					local s = math.clamp((u - 1) / 0.25, 0, 1) -- stand up from the landing crouch
					tr.model:PivotTo(tr.stand * CFrame.new(0, -0.6 * (1 - s), 0))
				end
				if dust then score:sfx("land", { vol = 1.6 }) end
				if dust then Vfx.burst("dust", to - V(0, tr.up - 0.3, 0), RGB(220, 210, 195), 10, 2.5) end
			end
		end

		-- the leader floats down in the hatch light
		local fy = 0
		if t >= T_FRIEZA then
			local f = easeInOut((t - T_FRIEZA) / (T_LAND - T_FRIEZA))
			local topY = hatchPos.Y - friezaHead.Y - 1
			fy = (topY - g.Y) * (1 - f)
			local spin = (1 - f) * 0.6
			placeFrieza(landCF * CFrame.new(0, fy + math.sin(t * 2) * 0.15 * f, 0) * CFrame.Angles(0, spin, 0))
		end
		local fHead = landCF.Position + V(0, fy, 0) + friezaHead

		-- camera
		if t < 2.6 then
			local camPos = g + front * 110 + right * 50 + V(0, 18, 0)
			cs:cam(CFrame.lookAt(camPos, pos), 60, pos)
			dof.FarIntensity = 0
		elseif t < T_SETTLE + 0.2 then
			local a = easeInOut((t - 2.6) / (T_SETTLE + 0.2 - 2.6))
			local camPos = g + front * (72 - 10 * a) + right * (24 - 8 * a) + V(0, 9, 0)
			cs:cam(CFrame.lookAt(camPos, pos + V(0, -4, 0)), 58, pos)
		elseif t < T_FRIEZA then
			local a = easeInOut((t - T_SETTLE - 0.2) / (T_FRIEZA - T_SETTLE - 0.2))
			local camPos = g + front * (64 - 8 * a) + right * (-16 + 8 * a) + V(0, 10, 0)
			local look = g + V(0, 14 + 4 * a, 0)
			cs:cam(CFrame.lookAt(camPos, look), 60, look)
		elseif t < T_CLOSE then
			-- follow him down, focus pulls onto the leader
			local a = easeInOut((t - T_FRIEZA) / (T_CLOSE - T_FRIEZA))
			local target = fHead - V(0, 3.5, 0)
			local camPos = V(g.X, g.Y, g.Z) + front * (26 - 8 * a) + right * 5 + V(0, 4 + (target.Y - g.Y) * 0.55, 0)
			cs:cam(CFrame.lookAt(camPos, target), 46 - 8 * a, target)
			dof.FarIntensity = 0.55 * a
			dof.FocusDistance = (camPos - target).Magnitude
		else
			-- close-up on his face
			local a = easeInOut((t - T_CLOSE) / (T_END - T_CLOSE))
			local camPos = fHead + front * (6.2 - 1.6 * a) + right * 1.1 - V(0, 0.9, 0)
			cs:cam(CFrame.lookAt(camPos, fHead - V(0, 0.4, 0)), 32 - 4 * a, fHead)
			dof.FarIntensity = 0.7
			dof.FocusDistance = (camPos - fHead).Magnitude
			if not spoke and t >= T_CLOSE + 0.5 then
				spoke = true
				cs:say(LEADER_NAME, "It's time for my revenge.", PURPLE, 2.4)
				score:sfx("evilLaugh", { pitch = 1.15, vol = 0.8 })
			end
		end
	end)

	cs:wait(T_END)
	conn:Disconnect()
	hideConn:Disconnect()
	cs:finish()
	dof:Destroy()
	cc:Destroy()
	shipDriven = false
	if ship then
		ship.SetBeam(0)
		ship.SetHatch(0)
	end
	fx:Destroy()
	if force.Parent then setHidden(force, false, store) end
	playing = false
end

workspace:GetAttributeChangedSignal("INV_IntroAt"):Connect(function()
	local at = tonumber(workspace:GetAttribute("INV_IntroAt")) or 0
	if workspace:GetServerTimeNow() - at > 2.5 then return end
	task.spawn(play)
end)
