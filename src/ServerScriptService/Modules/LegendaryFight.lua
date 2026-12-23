-- ModuleScript: ServerScriptService/Modules/LegendaryFight (LegendaryBossService idarə edir)
-- Legendary Super Saiyan boss döyüşünün server məntiqi (avtoritet): HP, Rage, əsgər zərəri, skill-lər, qələbə / məğlubiyyət.
-- Boss serverdə yalnız görünməz "Anchor" hissəsidir (yer + istiqamət + atributlar); modeli, animasiyanı və VFX-i client çəkir.
--   Anchor atributları: HP, MaxHP, Rage (0..100), RageUntil, EndsAt (server vaxtı), Phase ("Fight"/"Defeated"/"Escaped")
--   Remotes.LegendaryFX (server -> bütün client-lər): ("Skill", data) / ("Quote", text, kind) / ("Defeat") / ("Escape") / ("Rage")
-- Oyunçu atributları: LegendarySquad (əsgər siyahısı, JSON), LegendaryDamage (vurduğu zərər)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local Notify = require(script.Parent:WaitForChild("Notify"))
local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LegendaryBossConfig"))
local WeaponConfig = require(ReplicatedStorage.Shared:WaitForChild("WeaponConfig"))
local Chests = require(script.Parent:WaitForChild("LegendaryChests"))
-- hava döyüşü: shape müstəviləri (ys), havadakı hədəflər, boss uçuşu (S.hover)
local AirCombat = require(ReplicatedStorage.Shared:WaitForChild("AirCombat"))
local AirCfg = require(ReplicatedStorage.Shared:WaitForChild("FlightConfig")).Air

local Fight = {}

local fx: RemoteEvent
local rng = Random.new()
local S = nil -- aktiv döyüşün vəziyyəti

local function now(): number
	return workspace:GetServerTimeNow()
end

local function api(method: string, player: Player, ...)
	local fn = ServerStorage:FindFirstChild("KFF_ServerApi")
	if not fn then return nil end
	local ok, res = pcall(fn.Invoke, fn, method, player, ...)
	return ok and res or nil
end

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function flat(v: Vector3, y: number): Vector3
	return Vector3.new(v.X, y, v.Z)
end

local lastQuote = 0
-- force = vacib replikalar (Start/Rage/Defeat...) həmişə; digərləri 2.5 san-dən tez təkrarlanmır
local function quote(kind: string, force: boolean?)
	local list = C.Quotes[kind]
	if not list or not fx then return end
	local t = os.clock()
	if not force and t - lastQuote < 2.5 then return end
	lastQuote = t
	fx:FireAllClients("Quote", pick(list), kind)
end

---------------------------------------------------------------- döyüşçülər
local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root then return nil end
	return root :: BasePart
end

local function fighters(): { Player }
	local list = {}
	if not S then return list end
	for _, p in ipairs(Players:GetPlayers()) do
		-- S.watching: Rage cutscene-inə hələ baxan oyunçu (başqası skip edib) nə vurur, nə vurulur, nə də hədəf olur
		if p:GetAttribute("LegendaryState") == "Fight" and not (S.watching and S.watching[p]) then
			local root = rootOf(p)
			if root and (flat(root.Position, 0) - flat(S.center, 0)).Magnitude < C.FightRange then -- üfüqi (uçanlar da sayılır)
				table.insert(list, p)
			end
		end
	end
	return list
end

---------------------------------------------------------------- zərər (oyunçulara)
-- oyunçu öldürüləndə: bossun canı KillHeal qədər (faizlə) bərpa olunur, görünən ölçüsü böyüyür
local function onKill()
	if not S or S.phase ~= "Fight" then return end
	S.kills += 1
	S.hp = math.min(S.maxHp, S.hp + S.maxHp * C.KillHeal)
	S.anchor:SetAttribute("HP", S.hp)
	S.anchor:SetAttribute("Kills", S.kills)
	S.anchor:SetAttribute("Scale", math.min(1 + C.VisualPerKill * S.kills, C.VisualMax))
end

local function hitPlayers(test: (Vector3) -> boolean, dmg: number)
	for _, p in ipairs(fighters()) do
		local root = rootOf(p)
		if root and p:GetAttribute("GodMode") ~= true and test(root.Position) then
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				local before = hum.Health
				hum:TakeDamage(dmg)
				if before > 0 and hum.Health <= 0 then
					onKill()
					-- bizi öldürəndən sonra çox vaxt Gogeta-nın dalınca düşəcəyini qışqırır
					quote(rng:NextNumber() < C.Taunt.gogetaOnKill and "Gogeta" or "Kill", true)
				end
			end
		end
	end
end

local function inCircle(c: Vector3, r: number)
	return function(pos: Vector3)
		return (flat(pos, 0) - flat(c, 0)).Magnitude <= r
	end
end
local function inRing(c: Vector3, r0: number, r1: number)
	return function(pos: Vector3)
		local d = (flat(pos, 0) - flat(c, 0)).Magnitude
		return d >= r0 and d <= r1
	end
end
local function inLine(o: Vector3, dir: Vector3, len: number, w: number)
	return function(pos: Vector3)
		local rel = flat(pos, 0) - flat(o, 0)
		local along = rel:Dot(dir)
		if along < 0 or along > len then return false end
		return (rel - dir * along).Magnitude <= w / 2
	end
end

-- shape: { kind = "circle"|"ring"|"line", t = zərbə vaxtı (server), ... }
local function scheduleHit(shape, dmg: number)
	local delay = math.max(0, shape.t - now())
	task.delay(delay, function()
		if not S or S.phase ~= "Fight" or S.transforming then return end
		local test
		if shape.kind == "circle" then
			test = inCircle(shape.c, shape.r)
		elseif shape.kind == "ring" then
			test = inRing(shape.c, shape.r0, shape.r1)
		else
			test = inLine(shape.o, shape.d, shape.len, shape.w)
		end
		-- hündürlük: yalnız müstəviyə yaxın olanlar (air skill-lər hamıya)
		local flatTest = test
		test = function(pos: Vector3)
			return flatTest(pos) and AirCombat.InBand(shape, pos)
		end
		hitPlayers(test, dmg)
	end)
end

---------------------------------------------------------------- boss hərəkəti
local function setBossCF(cf: CFrame)
	S.cf = cf
	if S.anchor and S.anchor.Parent then
		S.anchor.CFrame = cf * CFrame.new(0, 7, 0)
	end
end

local function faceTarget(pos: Vector3)
	local p = S.cf.Position
	local t = flat(pos, p.Y)
	if (t - p).Magnitude > 0.5 then
		setBossCF(CFrame.lookAt(p, t))
	end
end

local function clampArena(pos: Vector3): Vector3
	local rel = flat(pos, 0) - flat(S.center, 0)
	if rel.Magnitude > C.ArenaRadius then
		rel = rel.Unit * C.ArenaRadius
	end
	-- hündürlük saxlanılır (havadakı hədəflər), yerdən bossMaxAlt-a qədər
	return Vector3.new(S.center.X + rel.X, math.clamp(pos.Y, S.center.Y, S.center.Y + AirCfg.bossMaxAlt + 3), S.center.Z + rel.Z)
end

local function feetOf(root: BasePart): Vector3
	return root.Position - Vector3.new(0, 3, 0)
end

-- oyunçunun gələcək yerini təxmin et (qaçana doğru nişan alır)
local function aimPos(p: Player, windup: number): Vector3?
	local root = rootOf(p)
	if not root then return nil end
	local v = flat(root.AssemblyLinearVelocity, 0)
	if v.Magnitude > 40 then v = v.Unit * 40 end
	return clampArena(root.Position + v * windup * C.Aim.lead)
end

-- hədəf: şans ilə ən zəif (az canlı) oyunçu, yoxsa təsadüfi
local function pickTarget(list: { Player }): Player?
	if #list == 0 then return nil end
	if rng:NextNumber() < C.Aim.weakest then
		local best, bh = nil, math.huge
		for _, p in ipairs(list) do
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health < bh then best, bh = p, hum.Health end
		end
		if best then return best end
	end
	return list[rng:NextInteger(1, #list)]
end

-- ani teleport (client böyük sıçrayışı görüb afterimage VFX çəkir)
-- pos.Y = ayaq hündürlüyü: havadakı hədəfin yanına havada çıxır, yerdəkinə yerdə (və ya S.hover hündürlüyündə)
local function blinkTo(pos: Vector3, lookAt: Vector3)
	if not S or S.phase ~= "Fight" or S.transforming then return end -- cutscene gedəndə boss yerində qalır
	local y = AirCombat.BossY(pos.Y, S.center.Y, S.hover)
	pos = clampArena(pos)
	pos = Vector3.new(pos.X, y, pos.Z)
	local t = flat(lookAt, pos.Y)
	if (t - pos).Magnitude < 0.5 then t = pos + S.cf.LookVector end
	setBossCF(CFrame.lookAt(pos, t))
	S.anchor:SetAttribute("Blink", (S.anchor:GetAttribute("Blink") or 0) + 1)
end

-- skill-lər arası sürətli yer dəyişmə: oyunçunun ətrafında zig-zag blink-lər
local function reposition(rage: boolean)
	local n = rage and C.Reposition.rageBlinks or C.Reposition.blinks
	n = rng:NextInteger(1, n)
	local id = S.castId
	for _ = 1, n do
		if not S or S.phase ~= "Fight" or S.castId ~= id then return end -- yeni skill başladı: teleport dayanır
		local p = pickTarget(fighters())
		local root = p and rootOf(p)
		if not root then return end
		-- oyunçunun arxasına (bossun baxış istiqamətindən o biri tərəfə) dash: uzun, hiss olunan məsafə
		local dir = flat(root.Position - S.cf.Position, 0)
		local a = (dir.Magnitude > 0.5 and math.atan2(dir.Z, dir.X) or rng:NextNumber(0, math.pi * 2)) + rng:NextNumber(-1.1, 1.1)
		local r = rng:NextNumber(C.Reposition.minDist, C.Reposition.maxDist)
		blinkTo(feetOf(root) + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), root.Position)
		task.wait(C.Reposition.gap * (S.stage == 2 and C.Phase2.blinkGapMult or 1))
	end
	if rng:NextNumber() < 0.25 then quote("Blink") end
end

---------------------------------------------------------------- SKILL-LƏR
local Skills = {}

Skills.EraserCannon = function(sk, target: Vector3, t0: number)
	local c = flat(target, S.center.Y)
	return { { kind = "circle", c = c, r = sk.radius, t = t0 + sk.windup } }
end

Skills.OmegaBlaster = function(sk, target: Vector3, t0: number)
	local o = S.cf.Position
	local d = flat(target - o, 0)
	d = d.Magnitude > 0.1 and d.Unit or S.cf.LookVector
	return { { kind = "line", o = o, d = d, len = sk.length, w = sk.width, t = t0 + sk.windup } }
end

Skills.LariatRush = function(sk, target: Vector3, t0: number)
	local o = S.cf.Position
	local d = flat(target - o, 0)
	local dist = d.Magnitude
	d = dist > 0.1 and d.Unit or S.cf.LookVector
	local len = math.clamp(dist + 12, 20, sk.maxLength)
	local finish = clampArena(o + d * len)
	len = (flat(finish, 0) - flat(o, 0)).Magnitude
	-- bossu zərbə anında hədəfə doğru sürüşdür
	task.delay(math.max(0, t0 + sk.windup - now()), function()
		local steps = 8
		for i = 1, steps do
			if not S or S.phase ~= "Fight" or S.transforming then return end
			local p = o:Lerp(finish, i / steps)
			setBossCF(CFrame.lookAt(p, p + d))
			task.wait(0.05)
		end
	end)
	return { { kind = "line", o = o, d = d, len = len, w = sk.width, t = t0 + sk.windup } }
end

Skills.GiganticMeteor = function(sk, target: Vector3, t0: number)
	return { { kind = "circle", c = flat(target, S.center.Y), r = sk.radius, t = t0 + sk.windup } }
end

Skills.PlanetCrusher = function(sk, _target: Vector3, t0: number)
	local c = S.cf.Position
	return {
		{ kind = "circle", c = c, r = sk.inner, t = t0 + sk.windup },
		{ kind = "ring", c = c, r0 = sk.inner, r1 = sk.outer, t = t0 + sk.windup + sk.ringDelay },
	}
end

Skills.BlasterBarrage = function(sk, _target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	for i = 1, sk.count do
		local p = list[((i - 1) % #list) + 1]
		local base = (p and aimPos(p, sk.windup + (i - 1) * sk.stagger)) or S.center
		local a = rng:NextNumber(0, math.pi * 2)
		local r = i <= #list and rng:NextNumber(0, 3) or rng:NextNumber(4, 13)
		local c = clampArena(base + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		table.insert(shapes, { kind = "circle", c = c, r = sk.radius, t = t0 + sk.windup + (i - 1) * sk.stagger })
	end
	return shapes
end

Skills.EraserRain = function(sk, _target: Vector3, t0: number)
	local shapes = {}
	local i = 0
	-- hər oyunçuya 2 dəfə (biri təxminli yerə)
	for round = 1, 2 do
		for _, p in ipairs(fighters()) do
			local pos = aimPos(p, round == 1 and 0 or sk.windup + sk.count * sk.stagger * 0.5)
			if pos then
				i += 1
				table.insert(shapes, { kind = "circle", c = flat(pos, S.center.Y), r = sk.radius, t = t0 + sk.windup + i * sk.stagger })
			end
		end
	end
	for _ = 1, sk.count do
		i += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(6, C.ArenaRadius)
		local c = S.center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		table.insert(shapes, { kind = "circle", c = c, r = sk.radius, t = t0 + sk.windup + i * sk.stagger })
	end
	return shapes
end

-- oyunçudan oyunçuya teleport olub yumruqla yerə çırpır
Skills.BlinkAssault = function(sk, target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	local start = rng:NextInteger(1, math.max(1, #list))
	for i = 1, sk.count do
		local p = list[((start + i - 2) % math.max(1, #list)) + 1]
		local hitT = t0 + sk.windup + (i - 1) * sk.stagger
		local pos = (p and aimPos(p, hitT - t0)) or target
		pos = flat(pos, S.center.Y)
		local shape = { kind = "circle", c = pos, r = sk.radius, t = hitT }
		table.insert(shapes, shape)
		task.delay(math.max(0, hitT - 0.3 - now()), function()
			-- shape.c AirCombat.Lift-dən sonra havadakı hədəfin hündürlüyündə ola bilər: boss da oraya çıxır
			local c = shape.c
			local a = rng:NextNumber(0, math.pi * 2)
			blinkTo(c + Vector3.new(math.cos(a) * 6, 0, math.sin(a) * 6), c)
		end)
	end
	return shapes
end

-- bossdan çölə doğru ardıcıl 3 nəhəng şok dalğası (bütün arena)
Skills.GreenNova = function(sk, _target: Vector3, t0: number)
	local c = S.cf.Position
	local shapes = {}
	for i, r in ipairs(sk.rings) do
		local t = t0 + sk.windup + (i - 1) * sk.ringDelay
		if r[1] <= 0 then
			table.insert(shapes, { kind = "circle", c = c, r = r[2], t = t })
		else
			table.insert(shapes, { kind = "ring", c = c, r0 = r[1], r1 = r[2], t = t })
		end
	end
	return shapes
end

-- ulduz şəklində hər tərəfə şüalar (biri hədəfə)
Skills.OmegaSweep = function(sk, target: Vector3, t0: number)
	local o = S.cf.Position
	local d0 = flat(target - o, 0)
	local base = d0.Magnitude > 0.1 and math.atan2(d0.Z, d0.X) or 0
	local shapes = {}
	for i = 0, sk.beams - 1 do
		local a = base + i / sk.beams * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		table.insert(shapes, { kind = "line", o = o, d = d, len = sk.length, w = sk.width, t = t0 + sk.windup + i * 0.06 })
	end
	return shapes
end

-- rage: göydən nəhəng meteor yağışı, oyunçuların üstünə və arenaya
Skills.MeteorStorm = function(sk, _target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	for i = 1, sk.count do
		local c
		if #list > 0 and i % 3 ~= 0 then
			local p = list[((i - 1) % #list) + 1]
			c = aimPos(p, sk.windup + i * sk.stagger)
			if c then
				local a = rng:NextNumber(0, math.pi * 2)
				local r = rng:NextNumber(0, 6)
				c = clampArena(c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			end
		end
		if not c then
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(0, C.ArenaRadius)
			c = S.center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		end
		table.insert(shapes, { kind = "circle", c = flat(c, S.center.Y), r = sk.radius, t = t0 + sk.windup + (i - 1) * sk.stagger })
	end
	return shapes
end

Skills.GiganticRoar = function(sk, _target: Vector3, t0: number)
	return { { kind = "circle", c = S.cf.Position, r = sk.radius, t = t0 + sk.windup } }
end

---------------------------------------------------------------- PHASE 2 skill-ləri (nəhəng AoE)
-- Giga Eraser: başı üstündə nəhəng Ki kürəsi, hədəfin üstünə düşür (çox böyük dairə)
Skills.GigaEraser = function(sk, target: Vector3, t0: number)
	return { { kind = "circle", c = flat(clampArena(target), S.center.Y), r = sk.radius, t = t0 + sk.windup } }
end

-- Cosmic Cross: bossdan 4 tərəfə xaç şəklində şüalar, sonra ətrafda halqa partlayışı
Skills.CosmicCross = function(sk, target: Vector3, t0: number)
	local o = S.cf.Position
	local d0 = flat(target - o, 0)
	local base = d0.Magnitude > 0.1 and math.atan2(d0.Z, d0.X) or 0
	local shapes = {}
	for i = 0, 3 do
		local a = base + i * math.pi / 2
		table.insert(shapes, { kind = "line", o = o, d = Vector3.new(math.cos(a), 0, math.sin(a)), len = sk.length, w = sk.width, t = t0 + sk.windup })
	end
	table.insert(shapes, { kind = "ring", c = o, r0 = sk.ringR0, r1 = sk.ringR1, t = t0 + sk.windup + sk.ringDelay })
	return shapes
end

-- Ki Dome Burst: bossun ətrafında günbəz, 3 dalğa ilə bütün arenaya yayılır
Skills.KiDomeBurst = function(sk, _target: Vector3, t0: number)
	local c = S.cf.Position
	local shapes = {}
	for i, r in ipairs(sk.rings) do
		local t = t0 + sk.windup + (i - 1) * sk.ringDelay
		if r[1] <= 0 then
			table.insert(shapes, { kind = "circle", c = c, r = r[2], t = t })
		else
			table.insert(shapes, { kind = "ring", c = c, r0 = r[1], r1 = r[2], t = t })
		end
	end
	return shapes
end

-- Pillar Barrage: hər oyunçunun altından + arenada yaşıl Ki sütunları çıxır
Skills.PillarBarrage = function(sk, _target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	for i = 1, sk.count do
		local c
		if #list > 0 and i % 2 == 1 then
			local p = list[((i - 1) // 2 % #list) + 1]
			c = aimPos(p, sk.windup + (i - 1) * sk.stagger)
		end
		if not c then
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(8, C.ArenaRadius)
			c = S.center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		end
		table.insert(shapes, { kind = "circle", c = flat(c, S.center.Y), r = sk.radius, t = t0 + sk.windup + (i - 1) * sk.stagger })
	end
	return shapes
end

-- skill-in son zərbəsi t0-dan neçə saniyə sonradır (növbəti skill / teleport ondan əvvəl başlamasın)
local function lastHit(sk, shapes, t0: number): number
	local last = sk.windup + (sk.every and (sk.count - 1) * sk.every or 0)
	for _, s in ipairs(shapes) do last = math.max(last, s.t - t0) end
	return last
end

local function cast(name: string, target: Vector3?): number?
	local sk = C.Skills[name]
	if not sk or not S or S.transforming then return nil end
	S.castId = (S.castId or 0) + 1
	-- yaxın döyüş zərbələri yerdədir: havadakı boss əvvəl enir
	if S.hover and (name == "LariatRush" or name == "PlanetCrusher" or name == "BlinkAssault") then
		S.hover = nil
		S.anchor:SetAttribute("Air", false)
	end
	local t0 = now()
	local list = fighters()
	if not target then
		local p = pickTarget(list)
		target = (p and aimPos(p, sk.windup)) or (S.cf.Position + S.cf.LookVector * 20)
		-- instant lock-on: yaxın məsafə skill-lərindən əvvəl hədəfin düz yanına teleport
		if p and C.LockOn.preCast[name] then
			local root = rootOf(p)
			if root then
				local a = rng:NextNumber(0, math.pi * 2)
				local d = name == "LariatRush" and 22 or C.LockOn.dist
				blinkTo(feetOf(root) + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), root.Position)
				S.lockAt = now() + C.LockOn.every
			end
		end
	end
	faceTarget(target :: Vector3)
	local shapes = Skills[name](sk, target, t0)
	-- havadakı döyüşçülərin hündürlükləri shape-lərə əlavə olunur; air skill-lər hamıya dəyir
	local roots = {}
	for _, p in ipairs(list) do
		local r = rootOf(p)
		if r then table.insert(roots, r.Position) end
	end
	AirCombat.Lift(shapes, sk, roots, S.center.Y)
	local rage = t0 < S.rageUntil
	local dmg = sk.dmg * (C.PlayerDmgMult or 1) * (rage and C.Rage.damageMult or 1) * (S.stage == 2 and C.Phase2.damageMult or 1)
	for _, shape in ipairs(shapes) do
		scheduleHit(shape, dmg)
	end
	S.lastUsed[name] = t0
	S.busyUntil = math.max(S.busyUntil or 0, t0 + sk.windup + (sk.busy or 0) + 0.6)
	fx:FireAllClients("Skill", {
		name = name, label = sk.label, start = t0, windup = sk.windup, rage = rage,
		from = S.cf.Position, target = target, shapes = shapes, knockback = sk.knockback,
	})
	local last = lastHit(sk, shapes, t0)
	S.hitsUntil = t0 + last
	return last
end

local function chooseSkill(): string?
	local t = now()
	local rage = t < S.rageUntil
	local total, pool = 0, {}
	local stage2 = S.stage == 2
	for name, sk in pairs(C.Skills) do
		local ready = t - (S.lastUsed[name] or -1e9) >= sk.cd * (rage and C.Rage.cooldownMult or 1) * (stage2 and C.Phase2.cooldownMult or 1)
		if sk.weight > 0 and ready and (rage or not sk.rageOnly) and (stage2 or not sk.phase2Only) then
			total += sk.weight
			table.insert(pool, { name, sk.weight })
		end
	end
	if total <= 0 then return nil end
	local r = rng:NextNumber() * total
	for _, e in ipairs(pool) do
		r -= e[2]
		if r <= 0 then return e[1] end
	end
	return pool[1][1]
end

---------------------------------------------------------------- rage
local function enterRage()
	if not S or now() < S.rageUntil then return end
	S.rageUntil = now() + C.Rage.duration
	S.rage = 0
	S.anchor:SetAttribute("RageUntil", S.rageUntil)
	fx:FireAllClients("Rage", S.rageUntil)
	quote("Rage", true)
	cast("GiganticRoar")
	-- Roar-dan dərhal sonra Green Nova kombo
	task.delay(0.9, function()
		if S and S.phase == "Fight" then
			local last = cast("GreenNova")
			if last then S.nextSkill = math.max(S.nextSkill, now() + last + 0.1) end
		end
	end)
	S.nextSkill = now() + 2.6
end

---------------------------------------------------------------- bitmə
local function clearFighters()
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("LegendaryState") == "Fight" then
			p:SetAttribute("LegendaryState", nil)
		end
		p:SetAttribute("LegendarySquad", nil)
		p:SetAttribute("LegendaryDamage", nil)
	end
end

-- BrolyRageCutsceneServer ilə əlaqə (ServerStorage BindableEvent-ləri)
local function rageBindable(name: string): BindableEvent?
	local b = ServerStorage:FindFirstChild(name)
	return (b and b:IsA("BindableEvent")) and b or nil
end

local function cleanup()
	local wasRage = S ~= nil and (S.stage == 2 or S.transforming == true)
	if S and S.model then S.model:Destroy() end
	S = nil
	clearFighters()
	-- Phase 2-nin kosmik səması / musiqisi bərpa olunur
	if wasRage then
		local b = rageBindable("BrolyRageTrigger")
		if b then b:Fire("Reset") end
	end
end

local function giveRewards()
	local total = 0
	for _, d in pairs(S.damage) do total += d end
	-- Broly's Wrath: döyüşə qoşulan HƏR oyunçuya (zərər vursa da, vurmasa da; admin Kill də daxil)
	for player in pairs(S.damage) do
		if player.Parent then
			api("GrantWrath", player, C.Wrath.duration)
			Notify.Send(player, "Broly's Wrath! 2x Ki, Rankings, Trait Luck, Speed & Damage for " .. math.floor(C.Wrath.duration / 60) .. " minutes", "success")
		end
	end
	-- mükafatlar birbaşa verilmir: hər oyunçunun yanına rarity-li sandıqlar düşür, açanda alınır
	local fmt = require(ReplicatedStorage.Shared.GameConfig).FormatKi
	local shards = require(ReplicatedStorage.Shared.TraitConfig).Shards.legendary
	local CC = C.Chests
	local from = (S.cf.Position + Vector3.new(0, 10, 0))
	for player, d in pairs(S.damage) do
		if player.Parent and d > 0 then
			local share = math.max(C.Reward.minShare, total > 0 and d / total or 1)
			local income = api("GetIncome", player) or 0
			local ki = math.max(C.Reward.minKi, math.floor(income * C.Reward.incomeSeconds * share))
			local rewards = {}
			if ki > 0 then
				table.insert(rewards, { rarity = Chests.TierFor(CC.kiTiers, share), label = "+" .. fmt(ki, player) .. " Ki", ki = ki, grant = function() api("AddKi", player, ki) end })
			end
			-- Dragon Ball mükafatı yoxdur (boss-lar yalnız Ki, Trait Shard, Zenkai, Weapon verir)
			table.insert(rewards, { rarity = CC.shards, label = "+" .. shards .. " Trait Shards", grant = function() api("AddTraitShards", player, shards) end })
			local zShare = total > 0 and d / total or 1
			table.insert(rewards, { rarity = Chests.TierFor(CC.zenkaiTiers, zShare), label = "Zenkai XP x" .. C.SquadOwn .. " fighters", grant = function() api("LegendaryZenkai", player, zShare, C.SquadOwn) end })
			local wid = api("LegendaryWeaponRoll", player, zShare)
			local w = wid and WeaponConfig.ById[wid]
			if w then
				table.insert(rewards, { rarity = CC.weaponTier[w.tier] or "Epic", label = w.name, grant = function() api("LegendaryWeaponGrant", player, wid) end })
			end
			-- King Kai Evolution: Metamoran Fusion Scroll (Broly -> Gogeta)
			local evo = api("EvoEventRoll", player, "legendary", zShare)
			local evoId, evoN = evo and evo.id, evo and evo.n or 1
			local it = evoId and require(ReplicatedStorage.Shared.EvolutionConfig).ItemById[evoId]
			if it then
				table.insert(rewards, { rarity = "Mythic", label = it.icon .. " " .. it.name .. (evoN > 1 and (" x" .. evoN) or ""), grant = function() api("EvoGrant", player, evoId, evoN) end })
			end
			Chests.Spawn(player, from, rewards)
			Notify.Send(player, ("VICTORY! You dealt %d%% of the damage - %d reward chests dropped near you, open them!"):format(
				math.floor(share * 100 + 0.5), #rewards), "success")
		end
	end
end

local function finish(phase: string)
	if not S or S.phase ~= "Fight" then return end
	S.hover = nil
	S.anchor:SetAttribute("Air", false)
	setBossCF(CFrame.new(flat(S.cf.Position, S.center.Y)) * S.cf.Rotation) -- məğlubiyyət / qaçış yerdə
	S.phase = phase
	S.anchor:SetAttribute("Phase", phase)
	if phase == "Defeated" then
		fx:FireAllClients("Defeat")
		quote("Defeat", true)
		giveRewards()
		task.delay(10, cleanup)
	else
		if S.endsAt then fx:FireAllClients("Escape") end
		if S.endsAt then quote("Escape", true) end
		for _, p in ipairs(fighters()) do
			Notify.Send(p, "The Legendary Super Saiyan was too strong... Get stronger and try again!", "error")
		end
		task.delay(6, cleanup)
	end
end

---------------------------------------------------------------- PHASE 2 (ölüm -> Broly Rage cutscene -> dirilmə)
local function enterPhase2(quiet: boolean?)
	if not S or not S.transforming then return end
	S.transforming = false
	S.stage = 2
	local t = now()
	S.hp = S.maxHp * C.Phase2.hpFrac
	S.rage = 0
	S.rageUntil = 0
	S.lastUsed = {}
	S.busyUntil = 0
	S.nextSkill = t + 2.5
	S.lockAt = t + 2
	if S.endsAt then
		-- qalan vaxt Phase 1 sonundan davam edir (+ Phase2.timeBonus)
		S.endsAt = t + (S.timeLeft or 0) + C.Phase2.timeBonus
		S.timeLeft = nil
		S.anchor:SetAttribute("EndsAt", S.endsAt)
		S.anchor:SetAttribute("TimePaused", false)
	end
	-- cutscene-in sonunda Broly-nin endiyi yer (BrolyPhase2Position), yoxdursa mərkəz
	local cut = workspace:FindFirstChild("Cutscenes")
	local rageFolder = cut and cut:FindFirstChild("BrolyRage")
	local p2 = rageFolder and rageFolder:FindFirstChild("BrolyPhase2Position")
	local pos = p2 and p2:IsA("BasePart") and Vector3.new(p2.Position.X, S.center.Y, p2.Position.Z) or S.center
	local look = pos + S.cf.LookVector
	local target = pickTarget(fighters())
	local root = target and rootOf(target)
	if root then look = root.Position end
	setBossCF(CFrame.lookAt(pos, flat(look, pos.Y)))
	S.anchor:SetAttribute("HP", S.hp)
	S.anchor:SetAttribute("Rage", 0)
	S.anchor:SetAttribute("RageUntil", 0)
	S.anchor:SetAttribute("Stage", 2)
	S.anchor:SetAttribute("Phase", "Fight")
	if not quiet then fx:FireAllClients("Phase2") end
	fx:FireAllClients("Quote", C.Phase2.quote, "Rage")
	for _, p in ipairs(fighters()) do
		Notify.Send(p, "BROLY REVIVED! Phase 2: 50% HP, bigger, stronger and faster!", "error")
	end
end

-- BrolyRageCutsceneServer: fərdi skip siqnalı (oyunçu) -> yalnız o oyunçu Phase 2-yə keçir
local skipBound = false
local function bindSkip()
	if skipBound then return end
	local sk = rageBindable("BrolyRageSkip")
	if sk then
		skipBound = true
		sk.Event:Connect(function(p: Player)
			Fight.SkipRage(p)
		end)
	end
end

local function beginTransform()
	if not S or S.stage ~= 1 or S.transforming then return end
	-- ölüm / cutscene yerdə (havadadırsa enir)
	S.hover = nil
	S.anchor:SetAttribute("Air", false)
	setBossCF(CFrame.new(flat(S.cf.Position, S.center.Y)) * S.cf.Rotation)
	S.transforming = true
	S.transformAt = now()
	bindSkip()
	-- Phase 1-də qalan vaxt donur (Phase 2 başlayanda davam edir)
	if S.endsAt then
		S.timeLeft = math.max(0, S.endsAt - S.transformAt)
		S.anchor:SetAttribute("TimeLeft", S.timeLeft)
		S.anchor:SetAttribute("TimePaused", true)
	end
	S.hp = 0
	S.rage = 0
	S.rageUntil = 0
	S.anchor:SetAttribute("HP", 0)
	S.anchor:SetAttribute("Rage", 0)
	S.anchor:SetAttribute("RageUntil", 0)
	S.anchor:SetAttribute("Phase", "Transform")
	-- Rage cutscene hər oyunçuya bu boss spawn-ında 1 dəfə: artıq görənlər (ölüb qayıdanlar) birbaşa Phase 2-yə keçir
	S.seenRage = S.seenRage or {}
	local viewers, skipped = {}, {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("LegendaryState") == "Fight" then
			if S.seenRage[p] then
				table.insert(skipped, p)
			else
				S.seenRage[p] = true
				table.insert(viewers, p)
			end
		end
	end
	S.watching = {}
	for _, p in ipairs(viewers) do S.watching[p] = true end
	local token = {}
	S.transformToken = token
	local done = false
	local conn: RBXScriptConnection? = nil
	local function go()
		if done then return end
		done = true
		if conn then conn:Disconnect() end
		if S and S.transformToken == token then
			S.watching = nil -- cutscene bitdi: hamı döyüşdədir
			enterPhase2()
			-- cutscene-i görməyənlərə kosmik səma + Phase 2 musiqisi
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local r = remotes and remotes:FindFirstChild("BrolyRageCutscene")
			if r and r:IsA("RemoteEvent") then
				for _, p in ipairs(skipped) do
					if p.Parent then r:FireClient(p, "Phase2Direct") end
				end
			end
		end
	end
	local sig = rageBindable("BrolyPhase2Started")
	if sig then
		conn = sig.Event:Connect(go)
	end
	local trig = rageBindable("BrolyRageTrigger")
	if trig and #viewers > 0 then
		trig:Fire("Start", viewers) -- cutscene yalnız döyüşçülərə (skip düyməsi ilə)
		task.delay(1.5, function()
			-- cutscene başlamadısa (məs. Workspace.Cutscenes.BrolyRage qurulmayıb) Phase 2 gözləmədən başlayır
			if not done and trig:GetAttribute("Running") ~= true then
				warn("[LegendaryFight] Broly Rage cutscene did not start - check Output for [BrolyRageCutsceneServer]; starting Phase 2 now")
				go()
			end
		end)
		task.delay(C.Phase2.cutsceneWait, go)
	elseif trig and #skipped > 0 then
		task.delay(2, go) -- hamı cutscene-i artıq görüb
	else
		warn("[LegendaryFight] " .. (trig and "no fighters to show the cutscene" or "ServerStorage.BrolyRageTrigger missing (BrolyRageCutsceneServer not running)") .. " - Phase 2 starts directly")
		task.delay(2, go)
	end
end

---------------------------------------------------------------- əsas dövr
-- 2-ci oyunçu döyüş zonasına girəndə bir dəfəlik: canın baza məbləğinin bonusu həm MaxHP-yə, həm cari HP-yə əlavə olunur
local function applyBonus()
	if not S or S.bonusApplied then return end
	S.bonusApplied = true
	local extra = C.MaxHP * C.PlayerHpBonus.bonus
	S.maxHp += extra
	S.hp += extra
	S.anchor:SetAttribute("MaxHP", S.maxHp)
	S.anchor:SetAttribute("HP", S.hp)
end

-- Damage cədvəli: hər oyunçunun vurduğu zərərin faizi (cəmi 100%), ən çox vuran yuxarıda, boss bar-ında göstərilir
local function updateBoard()
	local total, rows = 0, {}
	for p, d in pairs(S.damage) do
		total += d
		if d > 0 then table.insert(rows, { n = S.names[p] or "?", d = d }) end
	end
	table.sort(rows, function(a, b) return a.d > b.d end)
	local out = {}
	for i = 1, math.min(#rows, 8) do
		out[i] = { n = rows[i].n, p = total > 0 and math.floor(rows[i].d / total * 1000 + 0.5) / 10 or 0 }
	end
	local ok, json = pcall(HttpService.JSONEncode, HttpService, out)
	S.anchor:SetAttribute("Board", ok and json or "[]")
end

-- wipe: döyüşə qoşulanlar var, amma arenada döyüşən qalmayıb. Bazada dirilən oyunçu (RespawnTime 3 san) döyüşdə sayılmır;
-- cutscene-ə baxan varsa wipe deyil.
local function allDead(): boolean
	if next(S.damage) == nil then return false end
	for p in pairs(S.watching or {}) do
		if p.Parent and p:GetAttribute("LegendaryState") == "Fight" and rootOf(p) then return false end
	end
	return true
end

-- Wipe-dan sonra Broly tam canına qayıdır; rage, öldürmələr, zərər cədvəli və vaxt sıfırlanır (qələbə yoxdur)
local function resetBoss()
	-- Phase 2-də wipe olsa Broly ilk halına (Phase 1) qayıdır, kosmik səma bərpa olunur
	if S.stage == 2 or S.transforming then
		S.stage = 1
		S.transforming = false
		S.transformToken = nil
		S.anchor:SetAttribute("Stage", 1)
		S.anchor:SetAttribute("Phase", "Fight")
		local b = rageBindable("BrolyRageTrigger")
		if b then b:Fire("Reset") end
	end
	S.watching = nil
	S.maxHp = C.MaxHP
	S.hp = C.MaxHP
	S.bonusApplied = false
	S.hover = nil
	S.rage = 0
	S.rageUntil = 0
	S.kills = 0
	S.damage = {}
	S.names = {}
	S.lastUsed = {}
	S.busyUntil = 0
	S.endsAt = nil
	S.waitUntil = now() + C.WaitSeconds
	S.nextSkill = now() + 4
	S.nextTaunt = now() + 25
	S.anchor:SetAttribute("MaxHP", S.maxHp)
	S.anchor:SetAttribute("HP", S.hp)
	S.anchor:SetAttribute("Rage", 0)
	S.anchor:SetAttribute("RageUntil", 0)
	S.anchor:SetAttribute("EndsAt", nil)
	S.anchor:SetAttribute("Kills", 0)
	S.anchor:SetAttribute("Scale", 1)
	S.anchor:SetAttribute("Board", "[]")
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("LegendaryDamage", nil)
		Notify.Send(p, "Broly wiped the fighters and reset to full HP! Regroup and try again.", "error")
	end
	quote("Taunt", true)
end

local function loop()
	local powerCache: { [Player]: { number } } = {}
	local lowQuoted = false
	while S and S.phase == "Fight" do
		task.wait(C.Tick)
		if not S or S.phase ~= "Fight" then break end
		if S.transforming then continue end -- cutscene gedir: zərər / skill yoxdur
		local t = now()
		local immune = t < S.rageUntil
		local list = fighters()

		-- wipe: hamı ölüb C.WipeReset saniyə davam edirsə boss sıfırlanır (respawn üçün gözləmə)
		if #list == 0 and allDead() then
			S.wipeT = S.wipeT or t
			if t - S.wipeT >= C.WipeReset then
				S.wipeT = nil
				resetBoss()
				continue
			end
		else
			S.wipeT = nil
		end

		-- əsgərlərin zərəri
		local dealt = 0
		for _, p in ipairs(list) do
			local c = powerCache[p]
			if not c or t - c[2] > 3 then
				c = { tonumber(api("GetBossPower", p)) or 0, t }
				powerCache[p] = c
			end
			local dmg = C.EffectivePower(c[1]) * C.DpsPerPower * C.Tick -- zərər əyrisi (config)
			if not immune and dmg > 0 then
				dealt += dmg
				S.damage[p] = (S.damage[p] or 0) + dmg
				S.names[p] = p.DisplayName
				p:SetAttribute("LegendaryDamage", math.floor(S.damage[p]))
			end
		end
		if dealt > 0 then
			local before = S.hp / S.maxHp
			S.hp = math.max(0, S.hp - dealt)
			local after = S.hp / S.maxHp
			local lowHpMult = 1 + (C.Rage.lowHpBoost or 0) * (1 - after)
			S.rage += (before - after) * 100 * C.Rage.perHpPercent * lowHpMult
			for _, th in ipairs(C.Rage.thresholds) do
				if before > th and after <= th then
					S.rage = 100
				end
			end
			if after < 0.15 and not lowQuoted then
				lowQuoted = true
				quote("LowHP", true)
			end
		end
		S.anchor:SetAttribute("HP", S.hp)

		-- rage
		if immune then
			S.anchor:SetAttribute("Rage", 100 * math.max(0, S.rageUntil - t) / C.Rage.duration)
		elseif #list > 0 then -- boş arenada Rage dolmur
			S.rage = math.min(100, S.rage + C.Rage.perSecond * C.Tick)
			S.anchor:SetAttribute("Rage", S.rage)
			if S.rage >= 100 and t >= (S.hitsUntil or 0) then enterRage() end -- cari skill bitsin
		end

		if not S.bonusApplied and #fighters() >= C.PlayerHpBonus.players then
			applyBonus()
		end
		updateBoard()

		-- bitmə
		if S.hp <= 0 then
			if S.stage == 1 then
				beginTransform() -- 1-ci ölüm: cutscene, sonra Phase 2
				continue
			end
			finish("Defeated")
			break
		elseif (not S.endsAt and t >= S.waitUntil) or (S.endsAt and t >= S.endsAt) then
			finish("Escaped")
			break
		end

		-- skill
		if #list > 0 and t >= S.nextSkill then
			local name = chooseSkill()
			if name then
				local last = cast(name) or 0
				local sk = C.Skills[name]
				local rage = t < S.rageUntil
				local after = sk.windup + (sk.busy or 0)
				S.nextSkill = t + after + C.SkillGap * (rage and C.Rage.cooldownMult or 1) * (S.stage == 2 and C.Phase2.gapMult or 1) * rng:NextNumber(0.8, 1.2)
				S.nextSkill = math.max(S.nextSkill, t + last + 0.3)
				-- skill bitəndən sonra sürətli yer dəyişmə (Blink Assault özü teleport edir)
				if name ~= "BlinkAssault" and rng:NextNumber() < (rage and C.Reposition.rageChance or C.Reposition.chance) then
					local id = S.castId -- bu arada başqa skill (rage) başlasa, teleport ləğv olunur
					task.delay(math.max(after + 0.5, last + 0.1), function()
						if S and S.phase == "Fight" and S.castId == id and now() < S.nextSkill then reposition(rage) end
					end)
				end
			end
		end

		-- havaya qalxma: arada bir boss özü havaya qalxır (S.hover) və skill-ləri havadan atır, sonra enir
		if #list > 0 and t >= (S.airCheckAt or 0) and t >= S.busyUntil then
			if S.hover then
				S.hover = nil
				S.airCheckAt = t + rng:NextNumber(AirCfg.hoverEvery[1], AirCfg.hoverEvery[2])
			elseif rng:NextNumber() < AirCfg.hoverChance then
				S.hover = rng:NextNumber(AirCfg.hover[1], AirCfg.hover[2])
				S.airCheckAt = t + rng:NextNumber(AirCfg.hoverTime[1], AirCfg.hoverTime[2])
				if rng:NextNumber() < 0.4 then quote("Blink") end
			else
				S.airCheckAt = t + rng:NextNumber(AirCfg.hoverEvery[1], AirCfg.hoverEvery[2])
			end
			S.anchor:SetAttribute("Air", S.hover ~= nil)
			blinkTo(Vector3.new(S.cf.X, S.center.Y, S.cf.Z), S.cf.Position + S.cf.LookVector * 10)
		end

		-- instant lock-on: hədəfdən uzaq qalıbsa dərhal yanına teleport (hündürlük də sayılır: havadakı hədəfin yanına uçur)
		if #list > 0 and t >= (S.lockAt or 0) and t >= S.busyUntil then
			S.lockAt = t + C.LockOn.every
			local nearest = math.huge
			for _, p in ipairs(list) do
				local root = rootOf(p)
				if root then
					local feet = feetOf(root)
					local dy = AirCombat.BossY(feet.Y, S.center.Y, S.hover) - S.cf.Position.Y
					nearest = math.min(nearest, (flat(feet, 0) - flat(S.cf.Position, 0)).Magnitude + math.abs(dy))
				end
			end
			if nearest > C.LockOn.range then
				local p = pickTarget(list)
				local root = p and rootOf(p)
				if root then
					local a = rng:NextNumber(0, math.pi * 2)
					blinkTo(feetOf(root) + Vector3.new(math.cos(a) * C.LockOn.dist, 0, math.sin(a) * C.LockOn.dist), root.Position)
				end
			end
		end

		-- ara replikalar (Gogeta / təhdid)
		if #list > 0 and t >= S.nextTaunt then
			S.nextTaunt = t + rng:NextNumber(C.Taunt.min, C.Taunt.max)
			quote(rng:NextNumber() < 0.6 and "Gogeta" or "Taunt")
		end
	end
end

---------------------------------------------------------------- API
function Fight.Init(remote: RemoteEvent)
	fx = remote
end

function Fight.IsActive(): boolean
	return S ~= nil and S.phase == "Fight"
end

function Fight.Model(): Model?
	return S and S.model or nil
end

-- Döyüşü başladır (artıq gedirsə heç nə etmir)
function Fight.Start(arena: Instance, origin: CFrame)
	if S then return S.model end
	local model = Instance.new("Model")
	model.Name = "LegendaryBoss"
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Size = Vector3.new(6, 14, 6)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Parent = model
	model.PrimaryPart = anchor
	local t = now()
	S = {
		model = model, anchor = anchor, center = origin.Position, cf = origin,
		hp = C.MaxHP, maxHp = C.MaxHP, rage = 0, rageUntil = 0,
		endsAt = nil, phase = "Fight", damage = {}, lastUsed = {},
		names = {}, kills = 0, bonusApplied = false, waitUntil = t + C.WaitSeconds,
		nextSkill = t + 4, nextTaunt = t + 25, busyUntil = 0, lockAt = 0,
		stage = 1, transforming = false,
	}
	anchor:SetAttribute("Stage", 1)
	setBossCF(origin)
	anchor:SetAttribute("MaxHP", C.MaxHP)
	anchor:SetAttribute("HP", C.MaxHP)
	anchor:SetAttribute("Rage", 0)
	anchor:SetAttribute("RageUntil", 0)
	anchor:SetAttribute("EndsAt", S.endsAt)
	anchor:SetAttribute("Phase", "Fight")
	anchor:SetAttribute("Kills", 0)
	anchor:SetAttribute("Scale", 1)
	anchor:SetAttribute("Board", "[]")
	model.Parent = arena
	quote("Start", true)
	task.spawn(loop)
	return model
end

-- Oyunçu döyüşə qoşulur: əsgər siyahısı client-lərə atributla gedir
function Fight.Join(player: Player)
	if not S then return end
	-- vaxt limiti yalnız ilk döyüşçü girəndən sonra başlayır (boss GO basılana qədər gözləyir)
	if not S.endsAt then
		S.endsAt = now() + C.TimeLimit
		S.anchor:SetAttribute("EndsAt", S.endsAt)
	end
	if S.watching then S.watching[player] = nil end
	S.damage[player] = S.damage[player] or 0
	S.names[player] = player.DisplayName
	local squad = api("GetSquad", player, C.SquadOwn) or {}
	local ok, json = pcall(HttpService.JSONEncode, HttpService, squad)
	player:SetAttribute("LegendarySquad", ok and json or "[]")
end

-- Fərdi skip: skip edən oyunçu dərhal Phase 2 döyüşündədir; boss Phase 2-yə keçir, digərləri cutscene-i izləyir
function Fight.SkipRage(player: Player)
	if not S then return end
	if S.watching then S.watching[player] = nil end
	if not S.transforming then return end -- boss artıq Phase 2-dədir: oyunçu sadəcə döyüşə qoşulur
	-- baxanlar S.watching-dədir (fighters() onları saymır), ona görə boss gözləmədən skip edənlə döyüşür
	enterPhase2(true)
	fx:FireClient(player, "Phase2")
end

function Fight.Stop()
	cleanup()
end

-- Admin / test
function Fight.SetHP(fraction: number)
	if not S then return false end
	S.hp = S.maxHp * math.clamp(fraction, 0, 1)
	S.anchor:SetAttribute("HP", S.hp)
	return true
end
function Fight.ForceRage()
	if not S then return false end
	S.rageUntil = 0
	enterRage()
	return true
end
-- 1-ci Kill: Phase 1 ölür -> Broly Rage cutscene -> 50% HP ilə Phase 2. 2-ci Kill: həqiqi qələbə (mükafatlar).
function Fight.Kill(): (boolean, string)
	if not S then return false, "No active fight" end
	if S.transforming then return false, "Broly is transforming (cutscene is playing)" end
	S.hp = 0
	S.anchor:SetAttribute("HP", 0)
	if S.stage == 1 then
		beginTransform()
		return true, "Phase 1 down! Rage cutscene -> Broly revives with 50% HP"
	end
	finish("Defeated")
	return true, "Phase 2 down - boss defeated (rewards given)"
end
function Fight.Cast(name: string)
	if not S or not C.Skills[name] then return false end
	cast(name)
	return true
end

-- Spirit Bomb (SpiritBomb.server.lua): maxHP × frac zərər (cutscene / rage ölümsüzlüyündə işləmir). Qaytarır: ok, bossun mövqeyi
function Fight.SpiritBomb(frac: number): (boolean, Vector3?)
	if not S or S.phase ~= "Fight" or S.transforming then return false, nil end
	if now() < S.rageUntil then return false, S.cf.Position end
	S.hp = math.max(0, S.hp - S.maxHp * math.clamp(frac, 0, 0.5))
	S.anchor:SetAttribute("HP", S.hp)
	quote("Rage", true)
	return true, S.cf.Position
end
function Fight.BossPosition(): Vector3?
	return S and S.cf and S.cf.Position or nil
end

-- Admin: boss havaya qalxır / enir (növbəti air-check-ə qədər)
function Fight.ToggleAir(): (boolean, string)
	if not S or S.phase ~= "Fight" or S.transforming then return false, "No active fight" end
	S.hover = (not S.hover) and AirCfg.hover[2] or nil
	S.airCheckAt = now() + AirCfg.hoverTime[2]
	S.anchor:SetAttribute("Air", S.hover ~= nil)
	blinkTo(Vector3.new(S.cf.X, S.center.Y, S.cf.Z), S.cf.Position + S.cf.LookVector * 10)
	return true, S.hover and "Broly took to the sky" or "Broly landed"
end

return Fight
