-- ModuleScript: ServerScriptService/Modules/GolemSkills
-- Meteor Golem (raid) bəzən yaxındakı oyunçulara skill atır: əllə Ground Slam, Fist Smash, Meteor Throw, Meteor Rain.
-- Golem = workspace-də adında "golem" olan Model (EventsServer yaradır, bu modul ona toxunmur).
-- Server: hədəf seçir, zərər + geri itələmə vurur. Görüntü: Remotes.GolemFX -> GolemFX.client.lua
--   ("Cast", { name, origin, top, right, t0, shapes = { { c, r, t } } })  t = workspace:GetServerTimeNow() zərbə anı
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local E = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EventConfig"))
local C = E.GolemSkills

local GolemSkills = {}

local rng = Random.new()
local golem: Model? = nil
local fx: RemoteEvent

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function nameIsGolem(inst: Instance): boolean
	return string.find(string.lower(inst.Name), "golem", 1, true) ~= nil
end

-- adında "golem" olan ən üst Model (golemin içindəki "GolemArm" kimi alt modellər sayılmır)
local function isGolem(inst: Instance): boolean
	if not inst:IsA("Model") or not nameIsGolem(inst) then return false end
	local p = inst.Parent
	while p and p ~= Workspace do
		if p:IsA("Model") and nameIsGolem(p) then return false end
		p = p.Parent
	end
	return true
end

local function alive(m: Model?): boolean
	if not m or not m.Parent then return false end
	local hum = m:FindFirstChildOfClass("Humanoid")
	return not hum or hum.Health > 0
end

-- golemin yer səviyyəsindəki mərkəzi, üfüqi radiusu, hündürlüyü, sağ istiqaməti
local function golemInfo(m: Model): (Vector3, number, number, Vector3)
	local cf, size = m:GetBoundingBox()
	local ground = Vector3.new(cf.X, cf.Y - size.Y / 2, cf.Z)
	local right = flat(m:GetPivot().RightVector)
	if right.Magnitude < 0.01 then right = Vector3.xAxis end
	return ground, math.max(size.X, size.Z) / 2, size.Y, right.Unit
end

type Target = { player: Player, root: BasePart, hum: Humanoid }

local function targets(center: Vector3): { Target }
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and hum.Health > 0 and (flat(root.Position) - flat(center)).Magnitude <= C.range then
			table.insert(out, { player = p, root = root, hum = hum })
		end
	end
	return out
end

-- dairənin içindəki oyunçulara zərər + mərkəzdən kənara itələmə (ForceField TakeDamage-i özü bloklayır)
local function hitCircle(c: Vector3, r: number, dmg: number, knock: number)
	if not alive(golem) then return end
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and hum.Health > 0 then
			local d = flat(root.Position) - flat(c)
			if d.Magnitude <= r and math.abs(root.Position.Y - c.Y) < 16 then
				hum:TakeDamage(dmg)
				if knock > 0 then
					local dir = d.Magnitude > 0.1 and d.Unit or flat(root.CFrame.LookVector).Unit
					local att = Instance.new("Attachment")
					att.Parent = root
					local lv = Instance.new("LinearVelocity")
					lv.Attachment0 = att
					lv.RelativeTo = Enum.ActuatorRelativeTo.World
					lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
					lv.VectorVelocity = dir * knock + Vector3.new(0, knock * 0.45, 0)
					lv.ForceLimitsEnabled = true
					lv.MaxForce = 1e5
					lv.Parent = root
					Debris:AddItem(att, 0.18)
					Debris:AddItem(lv, 0.18)
				end
			end
		end
	end
end

local function pick(list: { Target }, n: number): { Target }
	local pool = table.clone(list)
	local out = {}
	for _ = 1, math.min(n, #pool) do
		table.insert(out, table.remove(pool, rng:NextInteger(1, #pool)))
	end
	return out
end

local function onGround(pos: Vector3, groundY: number): Vector3
	return Vector3.new(pos.X, groundY, pos.Z)
end

---------------------------------------------------------------- skill-lər: zərbə dairələrini qaytarır
local Skills = {}

Skills.GroundSlam = function(sk, ground: Vector3, gR: number, list: { Target }, t0: number)
	return { { c = ground, r = math.max(sk.radius, gR + 10), t = t0 + sk.windup } }
end

Skills.FistSmash = function(sk, ground: Vector3, _gR: number, list: { Target }, t0: number)
	local shapes = {}
	for i, tg in ipairs(pick(list, sk.count or 1)) do
		table.insert(shapes, { c = onGround(tg.root.Position, ground.Y), r = sk.radius, t = t0 + sk.windup + (i - 1) * 0.45 })
	end
	return shapes
end

Skills.MeteorThrow = function(sk, ground: Vector3, _gR: number, list: { Target }, t0: number)
	local shapes = {}
	for i, tg in ipairs(pick(list, sk.count or 1)) do
		-- hərəkət edən hədəfin bir az qabağına atır
		local lead = flat(tg.root.AssemblyLinearVelocity) * 0.35
		table.insert(shapes, { c = onGround(tg.root.Position + lead, ground.Y), r = sk.radius, t = t0 + sk.windup + (i - 1) * 0.3 })
	end
	return shapes
end

Skills.MeteorRain = function(sk, ground: Vector3, gR: number, list: { Target }, t0: number)
	local shapes = {}
	for i = 1, sk.count or 8 do
		local c
		if #list > 0 and rng:NextNumber() < 0.6 then
			local tg = list[rng:NextInteger(1, #list)]
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, 10)
			c = tg.root.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		else
			local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(gR + 6, C.range * 0.7)
			c = ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		end
		table.insert(shapes, { c = onGround(c, ground.Y), r = sk.radius, t = t0 + sk.windup + (i - 1) * (sk.stagger or 0.15) })
	end
	return shapes
end

-- skill atır; qaytarır: bitmə vaxtı (son zərbə) və ya nil
local function cast(name: string): number?
	local m = golem
	local sk = C.Skills[name]
	if not alive(m) or not sk or not Skills[name] then return nil end
	local ground, gR, height, right = golemInfo(m :: Model)
	local list = targets(ground)
	if #list == 0 then return nil end -- yaxında oyunçu yoxdursa skill atmır
	local t0 = now()
	local shapes = Skills[name](sk, ground, gR, list, t0)
	if #shapes == 0 then return nil end
	fx:FireAllClients("Cast", {
		name = name, origin = ground, top = ground + Vector3.new(0, height, 0), right = right,
		halfWidth = gR, t0 = t0, shapes = shapes,
	})
	local last = t0
	for _, s in ipairs(shapes) do
		last = math.max(last, s.t)
		task.delay(math.max(0, s.t - now()), hitCircle, s.c, s.r, sk.dmg, sk.knockback or 0)
	end
	return last
end

local function chooseSkill(): string
	local total = 0
	for _, sk in pairs(C.Skills) do total += sk.weight end
	local roll = rng:NextNumber(0, total)
	for name, sk in pairs(C.Skills) do
		roll -= sk.weight
		if roll <= 0 then return name end
	end
	return "GroundSlam"
end

-- Admin: skill-i dərhal at
function GolemSkills.Cast(name: string): boolean
	return cast(name) ~= nil
end

function GolemSkills.HasGolem(): boolean
	return alive(golem)
end

-- Admin: RaidCrater-də sınaq üçün sadə daş golem (120 s sonra silinir)
function GolemSkills.SpawnTestGolem(): boolean
	if alive(golem) then return false end
	local places = Workspace:FindFirstChild("EventPlaces")
	local crater = places and places:FindFirstChild("RaidCrater")
	local meteor = crater and crater:FindFirstChild("Meteor") :: BasePart?
	local base = meteor and meteor.Position or Vector3.new(-264, 2, -637)
	local m = Instance.new("Model")
	m.Name = "TestMeteorGolem"
	local function part(name: string, size: Vector3, offset: Vector3, color: Color3, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(base + offset)
		p.Color = color
		p.Material = mat
		p.Anchored = true
		p.Parent = m
		return p
	end
	local rock, lava = Color3.fromRGB(70, 58, 52), Color3.fromRGB(255, 110, 30)
	m.PrimaryPart = part("Body", Vector3.new(12, 14, 9), Vector3.new(0, 15, 0), rock, Enum.Material.Basalt)
	part("Head", Vector3.new(7, 6, 7), Vector3.new(0, 25, 0), rock, Enum.Material.Basalt)
	part("Core", Vector3.new(4, 4, 0.5), Vector3.new(0, 16, -4.6), lava, Enum.Material.Neon)
	part("LeftArm", Vector3.new(5, 13, 5), Vector3.new(-9, 13, 0), rock, Enum.Material.Basalt)
	part("RightArm", Vector3.new(5, 13, 5), Vector3.new(9, 13, 0), rock, Enum.Material.Basalt)
	part("LeftLeg", Vector3.new(5, 8, 5), Vector3.new(-3.5, 4, 0), rock, Enum.Material.Basalt)
	part("RightLeg", Vector3.new(5, 8, 5), Vector3.new(3.5, 4, 0), rock, Enum.Material.Basalt)
	m.Parent = Workspace
	Debris:AddItem(m, 120)
	return true
end

local function watch(inst: Instance)
	if isGolem(inst) and inst ~= golem then
		golem = inst :: Model
	end
end

function GolemSkills.Init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local ev = remotes:FindFirstChild("GolemFX")
	if not ev then
		ev = Instance.new("RemoteEvent")
		ev.Name = "GolemFX"
		ev.Parent = remotes
	end
	fx = ev :: RemoteEvent

	Workspace.DescendantAdded:Connect(watch)
	for _, d in ipairs(Workspace:GetDescendants()) do watch(d) end

	task.spawn(function()
		local current: Model? = nil
		local nextCast = 0
		while true do
			task.wait(0.25)
			if not alive(golem) then
				current = nil
				continue
			end
			local t = now()
			if golem ~= current then
				current = golem
				nextCast = t + C.firstDelay
			end
			if t >= nextCast then
				local finish = cast(chooseSkill())
				nextCast = (finish or t) + rng:NextNumber(C.gapMin, C.gapMax)
			end
		end
	end)
end

return GolemSkills
