-- LocalScript: StarterPlayer/StarterPlayerScripts/BeerusCutscene
-- Beerus event intro (~10.5 s, local): the sky turns violet, Beerus and Whis come down from the sky inside Whis's light
-- road, land in the air over the Plaza, close-up on Beerus: "Bring me food!". Starts when Beerus.server.lua sets
-- workspace attr BEE_IntroAt (the server timer waits EventConfig.Beerus.introTime). Uses local clones of the server's
-- Beerus (the game's Beerus fighter) and Whis; the real ones are hidden locally until the end. Admin: Beerus "arrive".
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MiniCutscene = require(Shared:WaitForChild("Cutscene"):WaitForChild("MiniCutscene"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local GameAudio = require(Shared:WaitForChild("GameAudio"))

local V = Vector3.new
local RGB = Color3.fromRGB
local PURPLE = RGB(190, 120, 240)
local LIGHT = RGB(200, 240, 255)
local T_LAND, T_MID, T_CLOSE, T_END = 4.2, 7.0, 10.6, 10.6

local function easeOut(x: number): number
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) ^ 3
end
local function easeInOut(x: number): number
	x = math.clamp(x, 0, 1)
	return x < 0.5 and 4 * x * x * x or 1 - (-2 * x + 2) ^ 3 / 2
end

-- hide / show the real (server) models on this client
local function setHidden(root: Instance, hidden: boolean, store: { [Instance]: any })
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = hidden and 1 or 0
		elseif d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BillboardGui") or d:IsA("Beam") or d:IsA("Trail") then
			if hidden then
				if store[d] == nil then store[d] = d.Enabled end
				d.Enabled = false
			elseif store[d] ~= nil then
				d.Enabled = store[d]
			end
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = not hidden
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
		if d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("Script") or d:IsA("LocalScript") then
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

local function headPos(m: Model): Vector3
	local best, by
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and (d:GetAttribute("Bone") == "Head" or d.Name == "Head") and d.Transparency < 1 then
			if not by or d.Position.Y > by then best, by = d, d.Position.Y end
		end
	end
	if best then return best.Position - V(0, (best :: BasePart).Size.Y * 0.3, 0) end
	local cf, size = m:GetBoundingBox()
	return cf.Position + V(0, size.Y * 0.35, 0)
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do (p :: any)[k] = v end
	return p
end

local playing = false
local function play()
	if playing then return end
	local visit = workspace:WaitForChild("BeerusVisit", 3)
	local beerus = visit and visit:WaitForChild("Beerus", 3)
	local whis = visit and visit:WaitForChild("Whis", 3)
	if not beerus or not whis or not MiniCutscene.canPlay() then return end
	local cs = MiniCutscene.start("BeerusIntro")
	if not cs then return end
	playing = true

	local store = {}
	setHidden(visit, true, store)
	local fx = Instance.new("Folder")
	fx.Name = "KFF_BeerusIntro"
	local score = GameAudio.scene("BeerusIntro")
	score:bind(fx)
	score:music("beerus", { fade = 2 })
	score:loop("magic", { fade = 1 })
	fx.Parent = workspace
	local b = localCopy(beerus :: Model)
	local w = localCopy(whis :: Model)
	local bEnd = (beerus :: Model):GetPivot()
	local wEnd = (whis :: Model):GetPivot()
	local flat = V(bEnd.LookVector.X, 0, bEnd.LookVector.Z) -- the way Beerus faces
	local front
	front = flat.Magnitude > 0.1 and flat.Unit or V(0, 0, -1)
	bEnd = CFrame.lookAt(bEnd.Position, bEnd.Position + front)
	wEnd = CFrame.lookAt(wEnd.Position, wEnd.Position + front)
	local right = front:Cross(V(0, 1, 0)).Unit
	local center = (bEnd.Position + wEnd.Position) / 2
	local ground = center.Y - 10
	do
		local hit = workspace:Raycast(center, V(0, -80, 0), (function()
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { fx, visit }
			return rp
		end)())
		if hit then ground = hit.Position.Y end
	end
	cs:keepVisible(fx)
	cs:keepVisible(visit)
	if b then b.Parent = fx end
	if w then w.Parent = fx end
	local RISE = 260

	-- violet sky
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KFF_BeerusIntroCC"
	cc.Parent = Lighting
	-- Whis's light road + glow around the travellers
	local road = part({ Shape = Enum.PartType.Cylinder, Color = LIGHT, Transparency = 1, Size = V(RISE + 200, 9, 9),
		CFrame = CFrame.new(center + V(0, (RISE + 200) / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Parent = fx })
	local orb = part({ Shape = Enum.PartType.Ball, Color = LIGHT, Material = Enum.Material.ForceField, Transparency = 1, Size = V(16, 16, 16), Parent = fx })
	local orbLight = Instance.new("PointLight")
	orbLight.Color = LIGHT
	orbLight.Range = 40
	orbLight.Brightness = 0
	orbLight.Parent = orb

	local t0 = os.clock()
	local landed = false
	local spoke = false
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		-- sky tint in, out at the end
		local sky = math.clamp(t / 1.2, 0, 1) * (1 - math.clamp((t - (T_END - 1)) / 1, 0, 1))
		cc.TintColor = Color3.new(1, 1, 1):Lerp(RGB(225, 200, 255), sky)
		cc.Saturation = -0.15 * sky
		cc.Contrast = 0.12 * sky
		-- descent
		local k = easeOut((t - 0.4) / (T_LAND - 0.4))
		local bob = math.sin(t * 2) * 0.35 * math.clamp(t - T_LAND, 0, 1)
		local off = V(0, RISE * (1 - k) + bob, 0)
		if b then b:PivotTo(bEnd + off) end
		if w then w:PivotTo(wEnd + off + V(0, math.sin(t * 2 + 1) * 0.2, 0)) end
		local roadA = math.clamp((t - 0.2) / 0.5, 0, 1) * (1 - math.clamp((t - T_LAND) / 0.8, 0, 1))
		road.Transparency = 1 - 0.55 * roadA
		orb.CFrame = CFrame.new(center + off)
		orb.Transparency = 1 - 0.7 * roadA
		orb.Size = V(16, 16, 16) * (1 + 0.08 * math.sin(t * 12))
		orbLight.Brightness = 6 * roadA

		if not landed and t >= T_LAND then
			landed = true
			score:fade("magic", 0, 0.8)
			score:sfx("sparkle") score:sfx("deepHit")
			cs:flash(LIGHT, 0.5)
			cs:shake(3, 0.8)
			Vfx.groundRing(V(center.X, ground + 0.4, center.Z), PURPLE, 34, 1.2, 2)
			Vfx.burst("dust", V(center.X, ground + 1, center.Z), RGB(230, 220, 240), 30, 3)
			Vfx.burst("spark", center, LIGHT, 30, 1.6)
			Vfx.light(center, PURPLE, 60, 5, 1.2)
		end

		-- camera
		local cur = center + off
		if t < T_LAND + 0.3 then
			-- low, looking up the light road as they come down
			local camPos = V(center.X, ground + 12, center.Z) + front * 46 + right * 12
			cs:cam(CFrame.lookAt(camPos, cur + V(0, 4, 0)), 62 - 8 * easeInOut(t / T_LAND), cur)
		elseif t < T_MID then
			-- slow arc around both of them
			local a = easeInOut((t - T_LAND - 0.3) / (T_MID - T_LAND - 0.3))
			local dir = (front * math.cos(-0.55 + a * 0.9) + right * math.sin(-0.55 + a * 0.9))
			local camPos = cur + dir * 22 + V(0, 1.5, 0)
			cs:cam(CFrame.lookAt(camPos, cur + V(0, 3, 0)), 50, cur + V(0, 3, 0))
		else
			-- close-up on Beerus
			local hp = b and headPos(b) or cur + V(0, 6, 0)
			local a = easeInOut((t - T_MID) / (T_CLOSE - T_MID))
			local camPos = hp + front * (12 - 2 * a) + right * 1.6 - V(0, 1.4, 0)
			cs:cam(CFrame.lookAt(camPos, hp + V(0, -0.6, 0)), 36 - 4 * a, hp)
			if not spoke and t >= T_MID + 0.3 then
				spoke = true
				score:sfx("purr", { pitch = 0.8 })
				cs:say("BEERUS", "I'm hungry... Bring me food!", PURPLE, 2.2)
			end
		end
	end)

	cs:wait(T_END)
	conn:Disconnect()
	cs:finish()
	cc:Destroy()
	fx:Destroy()
	if visit.Parent then setHidden(visit, false, store) end
	playing = false
end

workspace:GetAttributeChangedSignal("BEE_IntroAt"):Connect(function()
	local at = tonumber(workspace:GetAttribute("BEE_IntroAt")) or 0
	if workspace:GetServerTimeNow() - at > 2.5 then return end
	task.spawn(play)
end)
