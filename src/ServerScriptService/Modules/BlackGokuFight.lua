-- ModuleScript: ServerScriptService/Modules/BlackGokuFight (BlackGokuService idarə edir)
-- Goku Black boss döyüşünün server məntiqi (avtoritet): HP, Divine Wrath (rage), əsgər zərəri, skill-lər, qələbə / məğlubiyyət.
-- Boss serverdə yalnız görünməz "Anchor" hissəsidir (BlackGokuArena.BlackGokuBoss.Anchor); modeli və VFX-i client çəkir
-- (BlackGokuBoss.client.lua). Anchor atributları: HP, MaxHP, Rage, RageUntil, EndsAt, Phase, Kills, Board, Blink.
-- Remotes.BlackGokuFX (server -> client-lər): ("Skill", data) / ("Quote", text, kind) / ("Rage", until) / ("Defeat") / ("Escape")
-- Oyunçu atributları: BlackGokuState = "Fight", LegendarySquad (əsgərlər, JSON — LegendarySquad.client.lua çəkir), BlackGokuDamage.
-- Super Saiyan Rose (Phase 2) hələ yoxdur: HP 0 = qələbə.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local Notify = require(script.Parent:WaitForChild("Notify"))
local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BlackGokuBossConfig"))
local WeaponConfig = require(ReplicatedStorage.Shared:WaitForChild("WeaponConfig"))
local Chests = require(script.Parent:WaitForChild("LegendaryChests"))
-- hava döyüşü: shape müstəviləri (ys), havadakı hədəflər, boss uçuşu (S.hover)
local AirCombat = require(ReplicatedStorage.Shared:WaitForChild("AirCombat"))
local AirCfg = require(ReplicatedStorage.Shared:WaitForChild("FlightConfig")).Air
local HOVER_ENABLED = false -- Goku Black havaya qalxmır (yalnız yerdə döyüşür)

local Fight = {}

local fx: RemoteEvent
local rng = Random.new()
local S = nil
local onEnd: ((string) -> ())? = nil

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
		-- S.frozen: Rose cutscene-inə hələ baxan oyunçu (başqası skip edib) nə vurur, nə vurulur, nə də hədəf olur
		if p:GetAttribute("BlackGokuState") == "Fight" and not S.frozen[p] then
			local root = rootOf(p)
			if root and (flat(root.Position, 0) - flat(S.center, 0)).Magnitude < C.FightRange then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function clearPlayer(p: Player)
	p:SetAttribute("BlackGokuState", nil)
	p:SetAttribute("LegendarySquad", nil)
	p:SetAttribute("BlackGokuDamage", nil)
end

---------------------------------------------------------------- zərər (oyunçulara)
-- öldürmələrlə güclənmə: ölçü, zərər, AoE ölçüsü
local function sizeOf(): number
	return math.min(C.KillScale.sizeMax, 1 + C.KillScale.size * (S and S.kills or 0))
end
local function aoeMult(): number
	return math.min(C.KillScale.aoeMax, 1 + C.KillScale.aoe * (S and S.kills or 0))
end
-- hər öldürmədə skill fasiləsi bir az qısalır (tempo artır), ən çox C.KillScale.tempoMax qədər
local function gapKillMult(): number
	return math.max(1 - C.KillScale.tempoMax, 1 - C.KillScale.tempo * (S and S.kills or 0))
end

-- oyunçu öldürüləndə: can bərpası (KillHeal), ölçü +10% (client "Size" atributunu oxuyur)
local function onKill()
	if not S or S.phase ~= "Fight" then return end
	S.kills += 1
	S.hp = math.min(S.maxHp, S.hp + S.maxHp * C.KillHeal)
	S.anchor:SetAttribute("HP", S.hp)
	S.anchor:SetAttribute("Kills", S.kills)
	S.anchor:SetAttribute("Size", sizeOf())
end

local function hitPlayers(test: (Vector3) -> boolean, dmg: number)
	for _, p in ipairs(fighters()) do
		local root = rootOf(p)
		if root and p:GetAttribute("GodMode") ~= true and not (S.clash and S.clash.p == p) and test(root.Position) then
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				local before = hum.Health
				hum:TakeDamage(dmg)
				if before > 0 and hum.Health <= 0 then
					onKill()
					quote("Kill", true)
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

local function scheduleHit(shape, dmg: number)
	local delay = math.max(0, shape.t - now())
	task.delay(delay, function()
		if not S or S.phase ~= "Fight" or S.transforming then return end
		local test
		if shape.kind == "circle" then
			test = inCircle(shape.c, shape.r)
		elseif shape.kind == "ring" then
			test = inRing(shape.c, shape.r0, shape.r1)
		elseif shape.kind == "half" then
			-- Divine Scythe: bossun ÖN yarısı (arxasında olan sağ qalır)
			test = function(pos: Vector3)
				local rel = flat(pos, 0) - flat(shape.c, 0)
				return rel.Magnitude <= shape.r and rel:Dot(shape.d) >= 0 -- yarım-müstəvi: d tərəfi (ön) vurulur, arxası sağ qalır
			end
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

local function aimPos(p: Player, windup: number): Vector3?
	local root = rootOf(p)
	if not root then return nil end
	local v = flat(root.AssemblyLinearVelocity, 0)
	if v.Magnitude > 40 then v = v.Unit * 40 end
	return clampArena(root.Position + v * windup * C.Aim.lead)
end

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

-- Instant Transmission: ani teleport (client "Blink" atributunun dəyişməsini görüb afterimage çəkir)
-- pos.Y = ayaq hündürlüyü: havadakı hədəfin yanına havada çıxır, yerdəkinə yerdə (və ya S.hover hündürlüyündə)
local function blinkTo(pos: Vector3, lookAt: Vector3)
	if not S or S.phase ~= "Fight" or S.clash or S.transforming then return end
	local y = AirCombat.BossY(pos.Y, S.center.Y, S.hover)
	pos = clampArena(pos)
	pos = Vector3.new(pos.X, y, pos.Z)
	local t = flat(lookAt, pos.Y)
	if (t - pos).Magnitude < 0.5 then t = pos + S.cf.LookVector end
	setBossCF(CFrame.lookAt(pos, t))
	S.anchor:SetAttribute("Blink", (S.anchor:GetAttribute("Blink") or 0) + 1)
end

local function blinkNear(p: Player?, dist: number)
	local root = p and rootOf(p)
	if not root then return end
	-- kənara yaxın hədəfdə boss mərkəz tərəfdə (içəridə) dayanır ki, arena sərhədinə görə yaxınlaşması kəsilməsin
	local inward = flat(S.center - root.Position, 0)
	local base = inward.Magnitude > 0.5 and math.atan2(inward.Z, inward.X) or rng:NextNumber(0, math.pi * 2)
	local a = base + rng:NextNumber(-1.2, 1.2)
	blinkTo(feetOf(root) + Vector3.new(math.cos(a) * dist, 0, math.sin(a) * dist), root.Position)
end

local function reposition(rage: boolean)
	local n = rng:NextInteger(3, rage and C.Reposition.rageBlinks or C.Reposition.blinks)
	local id = S.castId
	for _ = 1, n do
		if not S or S.phase ~= "Fight" or S.clash or S.castId ~= id then return end -- yeni skill başladı: teleport dayanır
		local p = pickTarget(fighters())
		local root = p and rootOf(p)
		if not root then return end
		local dir = flat(S.center - root.Position, 0) -- hədəfin mərkəz tərəfi (içəridə): kənarda da boss çatır
		local a = (dir.Magnitude > 0.5 and math.atan2(dir.Z, dir.X) or rng:NextNumber(0, math.pi * 2)) + rng:NextNumber(-1.3, 1.3)
		local r = rng:NextNumber(C.Reposition.minDist, C.Reposition.maxDist)
		blinkTo(feetOf(root) + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), root.Position)
		task.wait(C.Reposition.gap)
	end
	if rng:NextNumber() < 0.3 then quote("Blink") end
end

---------------------------------------------------------------- SKILL-LƏR
local Skills = {}

local function dirTo(target: Vector3): Vector3
	local d = flat(target - S.cf.Position, 0)
	return d.Magnitude > 0.1 and d.Unit or S.cf.LookVector
end

Skills.KiBladeSlash = function(sk, target: Vector3, t0: number)
	local o = S.cf.Position
	local d = dirTo(target)
	-- kəsik bossun bir az arxasından başlayır (yanındakını da tutur)
	return { { kind = "line", o = o - d * 4, d = d, len = sk.length, w = sk.width, t = t0 + sk.windup } }
end

Skills.TransmissionBarrage = function(sk, target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	local start = rng:NextInteger(1, math.max(1, #list))
	for i = 1, sk.count do
		local p = list[((start + i - 2) % math.max(1, #list)) + 1]
		local hitT = t0 + sk.windup + (i - 1) * sk.stagger
		local pos = flat((p and aimPos(p, hitT - t0)) or target, S.center.Y)
		local shape = { kind = "circle", c = pos, r = sk.radius, t = hitT }
		table.insert(shapes, shape)
		task.delay(math.max(0, hitT - 0.2 - now()), function()
			-- shape.c AirCombat.Lift-dən sonra havadakı hədəfin hündürlüyündə ola bilər: boss da oraya çıxır
			local c = shape.c
			local a = rng:NextNumber(0, math.pi * 2)
			blinkTo(c + Vector3.new(math.cos(a) * 5, 0, math.sin(a) * 5), c)
		end)
	end
	return shapes
end

Skills.KiBlastVolley = function(sk, _target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	for i = 1, sk.count do
		local p = list[((i - 1) % math.max(1, #list)) + 1]
		local hitT = t0 + sk.windup + (i - 1) * sk.stagger
		local base = (p and aimPos(p, hitT - t0)) or S.center
		local a = rng:NextNumber(0, math.pi * 2)
		local r = i % 2 == 1 and rng:NextNumber(0, 3) or rng:NextNumber(4, 14)
		table.insert(shapes, { kind = "circle", c = flat(clampArena(base + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)), S.center.Y), r = sk.radius, t = hitT })
	end
	return shapes
end

Skills.BlackKamehameha = function(sk, target: Vector3, t0: number)
	return { { kind = "line", o = S.cf.Position, d = dirTo(target), len = sk.length, w = sk.width, t = t0 + sk.windup } }
end

Skills.BladeCrescent = function(sk, target: Vector3, t0: number)
	local o = S.cf.Position
	local d0 = dirTo(target)
	local base = math.atan2(d0.Z, d0.X)
	local spread = math.rad(sk.spread)
	local shapes = {}
	for i = 0, sk.beams - 1 do
		local a = base - spread / 2 + spread * (i / math.max(1, sk.beams - 1))
		table.insert(shapes, { kind = "line", o = o, d = Vector3.new(math.cos(a), 0, math.sin(a)), len = sk.length, w = sk.width, t = t0 + sk.windup + i * 0.05 })
	end
	return shapes
end

local function rings(sk, t0: number)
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
Skills.DivineBurst = function(sk, _target: Vector3, t0: number)
	return rings(sk, t0)
end

Skills.GodlyCleave = function(sk, target: Vector3, t0: number)
	local c = flat(clampArena(target), S.center.Y)
	local d0 = dirTo(target)
	local base = math.atan2(d0.Z, d0.X)
	local shapes = {}
	local n = sk.lines or 2
	for i = 1, n do
		local off = math.pi / 4 + (i - 1) * math.pi / n
		local d = Vector3.new(math.cos(base + off), 0, math.sin(base + off))
		table.insert(shapes, { kind = "line", o = c - d * sk.length / 2, d = d, len = sk.length, w = sk.width, t = t0 + sk.windup + (i - 1) * 0.1 })
	end
	return shapes
end

Skills.MeteorVolley = function(sk, _target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	for i = 1, sk.count do
		local c
		if #list > 0 and i % 3 ~= 0 then
			local p = list[((i - 1) % #list) + 1]
			c = aimPos(p, sk.windup + i * sk.stagger)
			if c then
				local a = rng:NextNumber(0, math.pi * 2)
				c = clampArena(c + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(0, 6))
			end
		end
		if not c then
			local a = rng:NextNumber(0, math.pi * 2)
			c = S.center + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(0, C.ArenaRadius)
		end
		table.insert(shapes, { kind = "circle", c = flat(c, S.center.Y), r = sk.radius, t = t0 + sk.windup + (i - 1) * sk.stagger })
	end
	return shapes
end

-- 3 teleport, hər birindən hədəfə şüa (şüanın başlanğıcı teleport yeridir)
Skills.InstantKamehameha = function(sk, target: Vector3, t0: number)
	local shapes = {}
	local list = fighters()
	for i = 1, sk.count do
		local p = pickTarget(list)
		local hitT = t0 + sk.windup + (i - 1) * sk.stagger
		local aim = (p and aimPos(p, hitT - t0)) or target
		local a = rng:NextNumber(0, math.pi * 2)
		local from = clampArena(aim + Vector3.new(math.cos(a), 0, math.sin(a)) * 40)
		local d = flat(aim - from, 0)
		d = d.Magnitude > 0.1 and d.Unit or Vector3.new(1, 0, 0)
		local shape = { kind = "line", o = flat(from, S.center.Y), d = d, len = sk.length, w = sk.width, t = hitT }
		table.insert(shapes, shape)
		-- stagger-dən qısa olmalıdır, yoxsa boss şüa çıxmamış növbəti yerə qaçır
		task.delay(math.max(0, hitT - math.min(sk.windup * 0.8, sk.stagger * 0.6) - now()), function()
			-- şüa havadakı hədəfə qalxıbsa (Lift) boss da həmin hündürlükdən atır
			blinkTo(Vector3.new(from.X, shape.o.Y, from.Z), aim)
		end)
	end
	return shapes
end

Skills.ShadowDance = function(sk, target: Vector3, t0: number)
	return Skills.TransmissionBarrage(sk, target, t0)
end

Skills.FuryBurst = function(sk, _target: Vector3, t0: number)
	return { { kind = "circle", c = S.cf.Position, r = sk.radius, t = t0 + sk.windup } }
end

-- Divine Scythe (Rose ultisi): bossun baxdığı tərəfdəki yarım arena (shape "half")
Skills.DivineScythe = function(sk, _target: Vector3, t0: number)
	local d = flat(S.cf.LookVector, 0).Unit
	-- mərkəzdən ölçülür (blink rədd olunsa belə kənardakı oyunçular da düşür), radius arena kənarını tam örtür
	return { { kind = "half", c = S.center, d = d, r = sk.radius + 30, t = t0 + sk.windup } }
end

-- Judgment Pulse: əvvəl hədəfin altında nəhəng dairə, sonra onun ətrafında nəhəng halqa
Skills.JudgmentPulse = function(sk, target: Vector3, t0: number)
	local c = flat(clampArena(target), S.center.Y)
	return {
		{ kind = "circle", c = c, r = sk.inner, t = t0 + sk.windup },
		{ kind = "ring", c = c, r0 = sk.inner, r1 = sk.outer, t = t0 + sk.windup + sk.ringDelay },
	}
end

-- Sorrow Sweep: bossun ətrafında saat əqrəbi kimi fırlanan kəsiklər (hər biri bir az sonra)
Skills.SorrowSweep = function(sk, target: Vector3, t0: number)
	local o = S.cf.Position
	local d0 = dirTo(target)
	local base = math.atan2(d0.Z, d0.X)
	local dirSign = rng:NextNumber() < 0.5 and 1 or -1
	local shapes = {}
	for i = 0, sk.beams - 1 do
		local a = base + dirSign * i * (math.pi * 2 / sk.beams)
		table.insert(shapes, { kind = "line", o = o, d = Vector3.new(math.cos(a), 0, math.sin(a)), len = sk.length, w = sk.width, t = t0 + sk.windup + i * sk.sweep })
	end
	return shapes
end

-- Divine Lattice: şahmat taxtası — A xanaları, sonra B xanaları partlayır
Skills.DivineLattice = function(sk, _target: Vector3, t0: number)
	local shapes = {}
	local n = math.floor(sk.extent / sk.spacing)
	for ix = -n, n do
		for iz = -n, n do
			local c = S.center + Vector3.new(ix * sk.spacing, 0, iz * sk.spacing)
			if (flat(c, 0) - flat(S.center, 0)).Magnitude <= C.ArenaRadius + sk.radius then
				local wave = (ix + iz) % 2 == 0 and 0 or 1
				table.insert(shapes, { kind = "circle", c = c, r = sk.radius, t = t0 + sk.windup + wave * sk.waveDelay })
			end
		end
	end
	return shapes
end

-- havadakı döyüşçülərin hündürlükləri shape-lərə əlavə olunur (AirCombat.Lift); air skill-lər hamıya dəyir
local function liftShapes(shapes, sk)
	local roots = {}
	for _, p in ipairs(fighters()) do
		local r = rootOf(p)
		if r then table.insert(roots, r.Position) end
	end
	return AirCombat.Lift(shapes, sk, roots, S.center.Y)
end

-- ayrıca kiçik zərbə hadisəsi (Hunting Ki): zərər + client görüntüsü (sub = xəbərdarlıq yazısı yox)
local function subCast(name: string, sk, shapes, t0: number, dmg: number)
	liftShapes(shapes, sk)
	for _, shape in ipairs(shapes) do
		scheduleHit(shape, dmg)
	end
	fx:FireAllClients("Skill", { name = name, label = sk.label, start = t0, windup = sk.windup, sub = true,
		rage = t0 < S.rageUntil, from = S.cf.Position, shapes = shapes })
end

-- Hunting Ki: count dəfə, hər oyunçunun o anki yerinə partlayış (dayanan vurulur)
Skills.HuntingKi = function(sk, _target: Vector3, t0: number, dmg: number)
	for i = 1, sk.count do
		task.delay((i - 1) * sk.every, function()
			if not S or S.phase ~= "Fight" or S.clash or S.transforming then return end
			local shapes = {}
			local tt = now()
			for _, p in ipairs(fighters()) do
				local pos = aimPos(p, sk.windup)
				if pos then table.insert(shapes, { kind = "circle", c = flat(pos, S.center.Y), r = sk.radius, t = tt + sk.windup }) end
			end
			if #shapes > 0 then subCast("HuntingKi", sk, shapes, tt, dmg) end
		end)
	end
	return {}
end

-- AoE ölçüsü öldürmələrlə böyüyür
local function scaled(sk)
	local m = aoeMult()
	if sk.aoe and C.KillScale.aoeWindup then
		-- AoE skill-lər bir az gec başlasın (xəbərdarlıq daha uzun)
		local o = table.clone(sk)
		o.windup = (o.windup or 0) + C.KillScale.aoeWindup
		if m <= 1 then return o end
		for _, k in ipairs({ "radius", "width", "length", "inner", "outer" }) do
			if o[k] then o[k] *= m end
		end
		if o.rings then
			local rs = {}
			for i, r in ipairs(o.rings) do rs[i] = { r[1] * m, r[2] * m } end
			o.rings = rs
		end
		return o
	end
	if m <= 1 then return sk end
	local o = table.clone(sk)
	for _, k in ipairs({ "radius", "width", "length", "inner", "outer" }) do
		if o[k] then o[k] *= m end
	end
	if o.rings then
		local rs = {}
		for i, r in ipairs(o.rings) do rs[i] = { r[1] * m, r[2] * m } end
		o.rings = rs
	end
	return o
end

-- skill-in son zərbəsi t0-dan neçə saniyə sonradır (növbəti skill / teleport ondan əvvəl başlamasın)
local function lastHit(sk, shapes, t0: number): number
	local last = sk.windup + (sk.every and (sk.count - 1) * sk.every or 0)
	for _, s in ipairs(shapes) do last = math.max(last, s.t - t0) end
	return last
end

local function cast(name: string, target: Vector3?): number?
	local base = C.Skills[name]
	if not base or not S or S.transforming then return nil end
	S.castId = (S.castId or 0) + 1
	local sk = scaled(base)
	local t0 = now()
	local list = fighters()
	if not target then
		local p = pickTarget(list)
		target = (p and aimPos(p, sk.windup)) or (S.cf.Position + S.cf.LookVector * 20)
		if p and C.LockOn.preCast[name] then
			blinkNear(p, name == "GodlyCleave" and 24 or C.LockOn.dist)
			S.lockAt = now() + C.LockOn.every
		end
	end
	faceTarget(target :: Vector3)
	local rage = t0 < S.rageUntil
	local dmg = sk.dmg * (C.PlayerDmgMult or 1) * (rage and C.Rage.damageMult or 1) * (1 + C.KillScale.dmg * S.kills) * (S.stage == 2 and C.Phase2.damageMult or 1)
	local shapes = Skills[name](sk, target, t0, dmg)
	liftShapes(shapes, sk)
	for _, shape in ipairs(shapes) do
		scheduleHit(shape, dmg)
	end
	S.lastUsed[name] = t0
	S.busyUntil = math.max(S.busyUntil or 0, t0 + sk.windup + (sk.busy or 0) + 0.4)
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
	for name, sk in pairs(C.Skills) do
		local ready = t - (S.lastUsed[name] or -1e9) >= sk.cd * (rage and C.Rage.cooldownMult or 1) * (S.stage == 2 and C.Phase2.cooldownMult or 1)
		if sk.weight > 0 and ready and (rage or not sk.rageOnly) then
			-- öldürdükcə AoE skill-lər daha tez-tez seçilir
			local w = sk.weight * (sk.aoe and (1 + C.KillScale.aoeWeight * S.kills) or 1)
			total += w
			table.insert(pool, { name, w })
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

---------------------------------------------------------------- Divine Wrath (rage)
local function enterRage()
	if not S or now() < S.rageUntil then return end
	S.rageUntil = now() + C.Rage.duration
	-- rage bitəndən sonra dinclənmə: bu müddətdə Rage dolmur, oyunçu bossun canını azalda bilsin
	S.rageReadyAt = S.rageUntil + C.Rage.rest
	S.rage = 0
	S.anchor:SetAttribute("RageUntil", S.rageUntil)
	fx:FireAllClients("Rage", S.rageUntil)
	quote("Rage", true)
	-- Rose (Phase 2): ULTİ — mərkəzə teleport, Divine Scythe ilə arenanın ön yarısını kəsir (öz uzun cooldown-u var)
	local sk = C.Skills.DivineScythe
	if S.stage == 2 and now() - (S.lastUlt or -1e9) >= C.Phase2.ultCooldown then
		S.lastUlt = now()
		S.combo = {}
		local hold = 0.15 + sk.windup + (sk.busy or 0) + 0.3
		S.nextSkill = now() + hold
		S.busyUntil = now() + hold -- lock-on mərkəzdən aparmasın
		task.delay(0.15, function()
			if not S or S.phase ~= "Fight" or S.clash or S.transforming then return end
			local p = pickTarget(fighters())
			local root = p and rootOf(p)
			blinkTo(S.center, root and root.Position or (S.center + S.cf.LookVector * 10))
			cast("DivineScythe", S.cf.Position + S.cf.LookVector * 20)
		end)
		return
	end
	cast("FuryBurst")
	task.delay(0.8, function()
		if S and S.phase == "Fight" then
			local last = cast("InstantKamehameha")
			if last then S.nextSkill = math.max(S.nextSkill, now() + last + 0.1) end
		end
	end)
	S.nextSkill = now() + 2.6
end

---------------------------------------------------------------- Clash (boğma)
-- Black oyunçunun üstünə teleport olur, boğazından tutub qaldırır. Oyunçu klikləyir (Remotes.BlackGokuClash "Click"),
-- Black geri basır. Anchor atributları: ClashTarget (UserId), ClashV (0..1, 1 = oyunçu qurtulur).
-- fx: ("Clash", { state = "Start"|"Escape"|"Kill"|"Cancel", uid, name, t0, duration }) / ("ClashQuote", text)
local function clashQuote(kind: string)
	local list = C.Quotes[kind]
	if list and fx then fx:FireAllClients("ClashQuote", pick(list)) end
end

-- tutulan oyunçunun HumanoidRootPart-ının yeri: Black-in qaldırılmış sağ əlində (boğazından)
local function holdCF(): CFrame
	local s = C.ModelScale * sizeOf()
	local feet = S.cf * CFrame.new(0, 0.35 * s, 0) -- client-dəki süzülmə
	local hand = (feet * CFrame.new(1.3 * s, 6.15 * s, -1.95 * s)).Position
	local head = (feet * CFrame.new(0, 5.9 * s, 0)).Position
	local pos = hand - Vector3.new(0, 1.9, 0) + feet.LookVector * 0.6
	return CFrame.lookAt(pos, Vector3.new(head.X, pos.Y, head.Z))
end

local function endClash(win: boolean?)
	local c = S and S.clash
	if not c then return end
	S.clash = nil
	S.anchor:SetAttribute("ClashTarget", nil)
	local p = c.p
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then root.Anchored = false end
	if win == true then
		if root then
			local out = flat(root.Position - S.cf.Position, 0)
			out = out.Magnitude > 0.1 and out.Unit or -S.cf.LookVector
			local rel = flat(root.Position - S.center, 0)
			if rel.Magnitude > C.KnockEdge and out:Dot(rel.Unit) > 0 then out = -rel.Unit end -- kənardadırsa içəriyə
			root.AssemblyLinearVelocity = out * C.Clash.escapeKnock + Vector3.new(0, 45, 0)
		end
		S.nextSkill = now() + C.Clash.winStun
		S.busyUntil = now() + C.Clash.winStun
		fx:FireAllClients("Clash", { state = "Escape", uid = p.UserId, name = p.DisplayName })
		clashQuote("ClashEscape")
	elseif win == false then
		fx:FireAllClients("Clash", { state = "Kill", uid = p.UserId, name = p.DisplayName })
		clashQuote("ClashKill")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and p:GetAttribute("GodMode") ~= true then
			hum.Health = 0
			onKill()
		end
	else
		fx:FireAllClients("Clash", { state = "Cancel", uid = p.UserId, name = p.DisplayName })
	end
	S.nextClash = now() + rng:NextNumber(C.Clash.every[1], C.Clash.every[2])
end

local function startClash(p: Player)
	if not S or S.clash or S.phase ~= "Fight" then return end
	local root = rootOf(p)
	if not root then return end
	S.grabs[p] = (S.grabs[p] or 0) + 1
	S.combo = {}
	-- instant teleport: düz oyunçunun qarşısına
	local pos = root.Position
	local dir = flat(pos - S.cf.Position, 0)
	dir = dir.Magnitude > 0.5 and dir.Unit or S.cf.LookVector
	local s = C.ModelScale * sizeOf()
	blinkTo(feetOf(root) - dir * (1.95 * s + 0.6), pos) -- havadadırsa havada tutur
	local token = {}
	S.clash = { p = p, v = C.Clash.start, t0 = now(), lastClick = 0, token = token, lastQuote = now() }
	root.Anchored = true
	root.CFrame = holdCF()
	S.anchor:SetAttribute("ClashV", C.Clash.start)
	S.anchor:SetAttribute("ClashTarget", p.UserId)
	fx:FireAllClients("Clash", { state = "Start", uid = p.UserId, name = p.DisplayName, t0 = now(), duration = C.Clash.duration })
	clashQuote("ClashStart")
	task.spawn(function()
		local last = os.clock()
		while S and S.clash and S.clash.token == token do
			task.wait(0.05)
			if not S or not S.clash or S.clash.token ~= token then break end
			local c = S.clash
			local dt = os.clock() - last
			last = os.clock()
			local el = now() - c.t0
			local push = C.Clash.bossPush + C.Clash.pushGrow * el + C.Clash.pushPerKill * S.kills
			c.v = math.clamp(c.v - push * dt, 0, 1)
			S.anchor:SetAttribute("ClashV", c.v)
			local r = rootOf(c.p)
			if not r or not c.p.Parent then
				endClash(nil)
				break
			end
			r.CFrame = holdCF()
			if now() - c.lastQuote > C.Clash.quoteEvery then
				c.lastQuote = now()
				clashQuote("Clash")
			end
			if c.v >= 1 then
				endClash(true)
				break
			elseif c.v <= 0 then
				endClash(false)
				break
			elseif el >= C.Clash.duration then
				endClash(c.v >= 0.5)
				break
			end
		end
	end)
end

-- tutula biləcək oyunçu (hər biri ən çox maxPerPlayer dəfə)
local function clashTarget(list: { Player }): Player?
	local pool = {}
	for _, p in ipairs(list) do
		if (S.grabs[p] or 0) < C.Clash.maxPerPlayer then table.insert(pool, p) end
	end
	return #pool > 0 and pool[rng:NextInteger(1, #pool)] or nil
end

local function onClick(p: Player)
	local c = S and S.clash
	if not c or c.p ~= p then return end
	local t = os.clock()
	if t - c.lastClick < 1 / C.Clash.maxCps then return end
	c.lastClick = t
	c.v = math.min(1, c.v + C.Clash.click)
end

---------------------------------------------------------------- Phase 2: Super Saiyan Rose
-- can triggerHp-yə düşür -> transformasiya cutscene-i (client: BlackGokuRoseCutscene.client.lua, fx "Transform"),
-- boss ölümsüz, oyunçular yerində (CutsceneWalk 0). Sonra canı tam dolur, Stage = 2.
local function unfreeze()
	for p in pairs(S and S.frozen or {}) do
		if p.Parent then p:SetAttribute("CutsceneWalk", nil) end
	end
	if S then S.frozen = {} end
end

local function enterPhase2(quiet: boolean?)
	if not S or not S.transforming then return end
	local t = now()
	S.transforming = false
	S.stage = 2
	S.hp = S.maxHp
	S.rage = 0
	S.rageUntil = 0
	S.lastUsed = {}
	S.combo = {}
	S.busyUntil = 0
	S.nextSkill = t + 2
	S.lockAt = t + 1.5
	-- taymer Phase 1 sonunda donmuşdu: qalan vaxt Phase 2 döyüşü başlayanda yenidən işləyir
	S.endsAt = t + (S.timeLeft or 0)
	S.timeLeft = nil
	-- Rose da clash-a girir: hər oyunçunun grab limiti Phase 2-də yenidən başlayır, ilk clash tez gəlir
	S.grabs = {}
	S.clashStarted = true
	S.nextClash = t + (C.Clash.phase2Delay or 6)
	if not quiet then unfreeze() end -- quiet (fərdi skip): digər oyunçular cutscene-də qalır
	S.anchor:SetAttribute("EndsAt", S.endsAt)
	S.anchor:SetAttribute("TimePaused", false)
	S.anchor:SetAttribute("HP", S.hp)
	S.anchor:SetAttribute("Rage", 0)
	S.anchor:SetAttribute("RageUntil", 0)
	S.anchor:SetAttribute("Stage", 2)
	S.anchor:SetAttribute("Phase", "Fight")
	if not quiet then fx:FireAllClients("Phase2") end
	quote("Phase2", true)
	for _, p in ipairs(fighters()) do
		Notify.Send(p, "GOKU BLACK reached SUPER SAIYAN ROSÉ! Full HP - stronger and faster!", "error")
	end
end

local function beginTransform()
	if not S or S.stage ~= 1 or S.transforming then return end
	endClash(nil)
	-- transformasiya yerdə olur (havadadırsa enir)
	S.hover = nil
	S.anchor:SetAttribute("Air", false)
	-- krater kənarında kamera yamacın / platformaların içinə düşürdü: səhnə mərkəzdən ən çox 90 stud aralı qurulur
	local fromC = flat(S.cf.Position - S.center, 0)
	if fromC.Magnitude > 90 then fromC = fromC.Unit * 90 end
	setBossCF(CFrame.new(flat(S.center + fromC, S.center.Y)) * S.cf.Rotation)
	S.transforming = true
	S.transformAt = now()
	-- Phase 1-də qalan vaxt donur (Phase 2 başlayanda davam edir)
	S.timeLeft = math.max(0, S.endsAt - S.transformAt)
	S.anchor:SetAttribute("TimeLeft", S.timeLeft)
	S.anchor:SetAttribute("TimePaused", true)
	S.combo = {}
	S.hp = math.max(S.hp, 1)
	S.anchor:SetAttribute("HP", S.hp)
	S.anchor:SetAttribute("Phase", "Transform")
	S.frozen = {}
	for _, p in ipairs(fighters()) do
		S.frozen[p] = true
		p:SetAttribute("CutsceneWalk", 0)
	end
	-- Rose-un scythe slash-ının yarığı: krater mərkəzinin üstündə, Rose-dan mərkəzə doğru uzanır (Phase 2 boyu qalır)
	local d = flat(S.center - S.cf.Position, 0)
	d = d.Magnitude > 20 and d.Unit or flat(S.cf.LookVector, 0).Unit
	local riftPos = S.center + Vector3.new(0, C.Phase2.riftHeight, 0)
	local riftCF = CFrame.lookAt(riftPos, riftPos + d)
	S.anchor:SetAttribute("RiftCF", riftCF)
	fx:FireAllClients("Transform", { t0 = now(), cf = S.cf, duration = C.Phase2.cutsceneTime, size = sizeOf(), riftCF = riftCF })
	local token = {}
	S.transformToken = token
	task.delay(C.Phase2.cutsceneTime, function()
		if S and S.transformToken == token then
			if S.transforming then
				enterPhase2()
			else
				-- fərdi skip ilə Phase 2 artıq başlayıb: qalan cutscene-i izləyənləri azad et, cutscene-i bitir
				unfreeze()
				fx:FireAllClients("Phase2")
			end
		end
	end)
end

---------------------------------------------------------------- bitmə
local function cleanup()
	unfreeze()
	if S and S.clash then
		local root = S.clash.p.Character and S.clash.p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then root.Anchored = false end
		S.clash = nil
	end
	if S and S.model then S.model:Destroy() end
	S = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("BlackGokuState") then clearPlayer(p) end
	end
end

local function giveRewards()
	local total = 0
	for _, d in pairs(S.damage) do total += d end
	for player in pairs(S.damage) do
		if player.Parent then
			api("GrantWrath", player, C.Wrath.duration)
			Notify.Send(player, "Calamity Slayer! 2x Ki, Rankings, Trait Luck, Speed & Damage for " .. math.floor(C.Wrath.duration / 60) .. " minutes", "success")
		end
	end
	local fmt = require(ReplicatedStorage.Shared.GameConfig).FormatKi
	local CC = C.Chests
	local from = S.cf.Position + Vector3.new(0, 10, 0)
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
			table.insert(rewards, { rarity = CC.shards, label = "+" .. C.Reward.shards .. " Trait Shards", grant = function() api("AddTraitShards", player, C.Reward.shards) end })
			local zShare = total > 0 and d / total or 1
			table.insert(rewards, { rarity = Chests.TierFor(CC.zenkaiTiers, zShare), label = "Zenkai XP x" .. C.SquadOwn .. " fighters", grant = function() api("LegendaryZenkai", player, zShare, C.SquadOwn) end })
			local wid = api("LegendaryWeaponRoll", player, zShare)
			local w = wid and WeaponConfig.ById[wid]
			if w then
				table.insert(rewards, { rarity = CC.weaponTier[w.tier] or "Epic", label = w.name, grant = function() api("LegendaryWeaponGrant", player, wid) end })
			end
			-- King Kai Evolution: Potara Earrings (Zamasu -> Vegito)
			local evo = api("EvoEventRoll", player, "blackgoku", zShare)
			local evoId, evoN = evo and evo.id, evo and evo.n or 1
			local it = evoId and require(ReplicatedStorage.Shared.EvolutionConfig).ItemById[evoId]
			if it then
				table.insert(rewards, { rarity = "Mythic", label = it.icon .. " " .. it.name .. (evoN > 1 and (" x" .. evoN) or ""), grant = function() api("EvoGrant", player, evoId, evoN) end })
			end
			Chests.Spawn(player, from, rewards)
			Notify.Send(player, ("GOKU BLACK DEFEATED! You dealt %d%% of the damage - %d reward chests dropped, open them!"):format(
				math.floor(share * 100 + 0.5), #rewards), "success")
		end
	end
end

local function finish(phase: string)
	if not S or S.phase ~= "Fight" then return end
	endClash(nil)
	S.hover = nil
	S.anchor:SetAttribute("Air", false)
	setBossCF(CFrame.new(flat(S.cf.Position, S.center.Y)) * S.cf.Rotation) -- diz çökmə / qaçış yerdə
	S.phase = phase
	S.anchor:SetAttribute("Phase", phase)
	if phase == "Defeated" then
		fx:FireAllClients("Defeat")
		quote("Defeat", true)
		giveRewards()
	else
		fx:FireAllClients("Escape")
		quote("Escape", true)
		for _, p in ipairs(fighters()) do
			Notify.Send(p, "Goku Black vanished through time... Get stronger and summon him again!", "error")
		end
	end
	task.delay(phase == "Defeated" and C.EndDelay or C.EscapeDelay, function()
		cleanup()
		if onEnd then onEnd(phase) end
	end)
end

---------------------------------------------------------------- əsas dövr
local function applyBonus()
	if not S or S.bonusApplied then return end
	S.bonusApplied = true
	local extra = C.MaxHP * C.PlayerHpBonus.bonus
	S.maxHp += extra
	S.hp += extra
	S.anchor:SetAttribute("MaxHP", S.maxHp)
	S.anchor:SetAttribute("HP", S.hp)
end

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

local function resetBoss()
	endClash(nil)
	-- wipe: həmişə Phase 1-ə qayıdır (Broly kimi); Rose forması və göydəki yarıq silinir
	S.stage = 1
	S.transforming = false
	S.transformToken = nil
	unfreeze()
	S.rageReadyAt = nil
	S.lastUlt = nil
	S.anchor:SetAttribute("Stage", 1)
	S.anchor:SetAttribute("Phase", "Fight")
	S.anchor:SetAttribute("RiftCF", nil)
	S.grabs = {}
	S.combo = {}
	S.hover = nil
	S.clashStarted = false
	S.fightT = nil
	S.maxHp = C.MaxHP
	S.hp = C.MaxHP
	S.bonusApplied = false
	S.rage = 0
	S.rageUntil = 0
	S.kills = 0
	S.damage = {}
	S.names = {}
	S.lastUsed = {}
	S.busyUntil = 0
	S.nextSkill = now() + 4
	S.anchor:SetAttribute("MaxHP", S.maxHp)
	S.anchor:SetAttribute("HP", S.hp)
	S.anchor:SetAttribute("Rage", 0)
	S.anchor:SetAttribute("RageUntil", 0)
	S.anchor:SetAttribute("Kills", 0)
	S.anchor:SetAttribute("Size", 1)
	S.anchor:SetAttribute("Board", "[]")
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("BlackGokuDamage", nil)
	end
	quote("Taunt", true)
end

-- Rose cutscene-inə baxan canlı oyunçu varmı (varsa wipe sayılmır)
local function anyWatching(): boolean
	for p in pairs(S.frozen) do
		if p.Parent and p:GetAttribute("BlackGokuState") == "Fight" and rootOf(p) then return true end
	end
	return false
end

local function loop()
	local powerCache: { [Player]: { number } } = {}
	local lowQuoted = false
	while S and S.phase == "Fight" do
		task.wait(C.Tick)
		if not S or S.phase ~= "Fight" then break end
		local t = now()
		if S.transforming then continue end -- Rose cutscene-i gedir: zərər / skill yoxdur
		local immune = t < S.rageUntil

		-- ölən / krater-dən uzaqlaşan oyunçu döyüşdən çıxır (qurbangahdan yenidən qoşula bilər)
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("BlackGokuState") == "Fight" then
				local root = rootOf(p)
				local rel = root and (flat(root.Position, 0) - flat(S.center, 0))
				if not root or rel.Magnitude > C.LeaveRange then
					clearPlayer(p)
				elseif not root.Anchored and (rel.Magnitude > C.RescueRadius or root.Position.Y < S.center.Y - C.RescueDepth) then
					-- knockback / fizika kraterdən çölə atıb (və ya döşəmədən aşağı düşüb): döşəmənin içinə qaytar
					local dir = rel.Magnitude > 0.5 and rel.Unit or -S.cf.LookVector
					local pos = Vector3.new(S.center.X, S.center.Y + 4, S.center.Z) + flat(dir, 0) * math.min(rel.Magnitude, C.ArenaRadius - 25)
					p.Character:PivotTo(CFrame.lookAt(pos, Vector3.new(S.center.X, pos.Y, S.center.Z)))
					root.AssemblyLinearVelocity = Vector3.zero
				end
			end
		end
		local list = fighters()

		-- wipe: döyüşə qoşulanların hamısı çıxıb -> Black tam canına qayıdır
		if #list == 0 and next(S.damage) ~= nil and not anyWatching() then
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
			-- clash (boğma) gedərkən boss zərər almır
			if not immune and not S.clash and dmg > 0 then
				dealt += dmg
				S.damage[p] = (S.damage[p] or 0) + dmg
				S.names[p] = p.DisplayName
				p:SetAttribute("BlackGokuDamage", math.floor(S.damage[p]))
			end
		end
		if dealt > 0 then
			local before = S.hp / S.maxHp
			S.hp = math.max(0, S.hp - dealt)
			local after = S.hp / S.maxHp
			S.rage += (before - after) * 100 * C.Rage.perHpPercent * (1 + C.Rage.lowHpBoost * (1 - after)) * (S.stage == 2 and C.Phase2.rageMult or 1)
			for _, th in ipairs(C.Rage.thresholds) do
				if before > th and after <= th then S.rage = 100 end
			end
			if after < 0.15 and not lowQuoted then
				lowQuoted = true
				quote("LowHP", true)
			end
		end
		S.anchor:SetAttribute("HP", S.hp)

		if immune then
			S.anchor:SetAttribute("Rage", 100 * math.max(0, S.rageUntil - t) / C.Rage.duration)
		elseif t < (S.rageReadyAt or 0) then
			-- dinclənmə: Rage dolmur, boss yenidən rage-ə keçə bilmir
			S.rage = 0
			S.anchor:SetAttribute("Rage", 0)
		elseif #list > 0 then -- boş kraterdə Rage dolmur
			S.rage = math.min(100, S.rage + C.Rage.perSecond * C.Tick * (S.stage == 2 and C.Phase2.rageMult or 1))
			S.anchor:SetAttribute("Rage", S.rage)
			-- cari skill-in son zərbəsi gözlənilir, yoxsa boss öz zərbəsinin ortasında teleport olur
			if S.rage >= 100 and #list > 0 and not S.clash and t >= (S.hitsUntil or 0) then enterRage() end
		end

		if not S.bonusApplied and #list >= C.PlayerHpBonus.players then applyBonus() end
		updateBoard()

		-- Phase 2: triggerHp -> Super Saiyan Rose cutscene (clash gedirsə, clash bitəndən sonra)
		if S.stage == 1 and S.hp <= C.Phase2.triggerHp and not S.clash then
			beginTransform()
			continue
		end
		if S.hp <= 0 then
			finish("Defeated")
			break
		elseif t >= S.endsAt then
			finish("Escaped")
			break
		end

		-- Clash: döyüşün əvvəlində bir oyunçunu tutur, sonra arada bir (eyni oyunçu ən çox 2 dəfə)
		if #list > 0 and not S.clash then
			if not S.clashStarted then
				S.fightT = S.fightT or t
				if t - S.fightT >= C.Clash.startDelay then
					S.clashStarted = true
					local p = clashTarget(list)
					if p then startClash(p) end
				end
			elseif t >= (S.nextClash or math.huge) and t >= S.busyUntil then
				local p = clashTarget(list)
				if p then
					startClash(p)
				else
					S.nextClash = t + 15
				end
			end
		end
		if S.clash then continue end -- tutanda skill / teleport yoxdur

		-- kombo: böyük skill-dən sonra fasiləsiz davam
		if #list > 0 and #S.combo > 0 and t >= S.nextSkill then
			local name = table.remove(S.combo, 1)
			local last = cast(name) or 0
			local sk = C.Skills[name]
			S.nextSkill = t + math.max(sk.windup + (sk.busy or 0) * 0.8 + 0.05, last + 0.1)
		-- skill spam
		elseif #list > 0 and t >= S.nextSkill then
			local name = chooseSkill()
			if name then
				local last = cast(name) or 0
				local sk = C.Skills[name]
				local rage = t < S.rageUntil
				local after = sk.windup + (sk.busy or 0)
				local combos = C.Combos[name]
				if combos then
					S.combo = table.clone(combos[rng:NextInteger(1, #combos)])
					S.nextSkill = t + math.max(after * 0.9, last + 0.1)
				else
					S.nextSkill = t + after + C.SkillGap * (rage and C.Rage.gapMult or 1) * gapKillMult() * rng:NextNumber(0.7, 1.2)
					S.nextSkill = math.max(S.nextSkill, t + last + 0.3)
					if name ~= "TransmissionBarrage" and name ~= "ShadowDance" and name ~= "InstantKamehameha"
						and rng:NextNumber() < C.Reposition.chance then
						local id = S.castId -- bu arada başqa skill (rage) başlasa, teleport ləğv olunur
						task.delay(math.max(after + 0.25, last + 0.05), function()
							if S and S.phase == "Fight" and S.castId == id and now() < S.nextSkill then reposition(rage) end
						end)
					end
				end
			end
		end

		-- havaya qalxma: arada bir boss özü havaya qalxır (S.hover) və skill-ləri havadan atır, sonra enir
		if #list > 0 and t >= (S.airCheckAt or 0) and t >= S.busyUntil then
			if S.hover then
				S.hover = nil
				S.airCheckAt = t + rng:NextNumber(AirCfg.hoverEvery[1], AirCfg.hoverEvery[2])
			elseif HOVER_ENABLED and rng:NextNumber() < AirCfg.hoverChance then
				S.hover = rng:NextNumber(AirCfg.hover[1], AirCfg.hover[2])
				S.airCheckAt = t + rng:NextNumber(AirCfg.hoverTime[1], AirCfg.hoverTime[2])
				if rng:NextNumber() < 0.4 then quote("Blink") end
			else
				S.airCheckAt = t + rng:NextNumber(AirCfg.hoverEvery[1], AirCfg.hoverEvery[2])
			end
			S.anchor:SetAttribute("Air", S.hover ~= nil)
			blinkTo(Vector3.new(S.cf.X, S.center.Y, S.cf.Z), S.cf.Position + S.cf.LookVector * 10)
		end

		-- lock-on: hədəfdən uzaqdırsa dərhal yanına (hündürlük də sayılır: havadakı hədəfin yanına uçur)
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
				blinkNear(pickTarget(list), C.LockOn.dist)
			end
		end

		if #list > 0 and t >= S.nextTaunt then
			S.nextTaunt = t + rng:NextNumber(C.Taunt.min, C.Taunt.max)
			quote("Taunt")
		end
	end
end

---------------------------------------------------------------- API
-- remote = BlackGokuFX, clashRemote = BlackGokuClash (client -> server klik)
function Fight.Init(remote: RemoteEvent, endCallback: ((string) -> ())?, clashRemote: RemoteEvent?)
	fx = remote
	onEnd = endCallback
	if clashRemote then
		clashRemote.OnServerEvent:Connect(function(p: Player, kind)
			if kind == "Click" then onClick(p) end
		end)
	end
end

-- Admin: Black bu oyunçunu dərhal tutur (sınaq)
function Fight.ForceClash(player: Player): boolean
	if not S or S.phase ~= "Fight" or S.clash then return false end
	S.grabs[player] = 0
	startClash(player)
	return S.clash ~= nil
end

function Fight.IsActive(): boolean
	return S ~= nil and S.phase == "Fight"
end

-- Döyüşü başladır. parent = arena modeli, center = krater mərkəzi, spawn = Black-in çıxdığı yer
function Fight.Start(parent: Instance, center: Vector3, spawn: CFrame)
	if S then return S.model end
	local model = Instance.new("Model")
	model.Name = "BlackGokuBoss"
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
		model = model, anchor = anchor, center = center, cf = spawn,
		hp = C.MaxHP, maxHp = C.MaxHP, rage = 0, rageUntil = 0,
		endsAt = t + C.TimeLimit, phase = "Fight", damage = {}, lastUsed = {},
		names = {}, kills = 0, bonusApplied = false,
		nextSkill = t + 3, nextTaunt = t + 20, busyUntil = 0, lockAt = t + 2,
		grabs = {}, combo = {}, clash = nil, clashStarted = false, fightT = nil, nextClash = nil,
		stage = 1, transforming = false, frozen = {},
	}
	anchor:SetAttribute("Size", 1)
	anchor:SetAttribute("Stage", 1)
	setBossCF(CFrame.new(flat(spawn.Position, center.Y)) * spawn.Rotation)
	anchor:SetAttribute("MaxHP", C.MaxHP)
	anchor:SetAttribute("HP", C.MaxHP)
	anchor:SetAttribute("Rage", 0)
	anchor:SetAttribute("RageUntil", 0)
	anchor:SetAttribute("EndsAt", S.endsAt)
	anchor:SetAttribute("Phase", "Fight")
	anchor:SetAttribute("Kills", 0)
	anchor:SetAttribute("Board", "[]")
	anchor:SetAttribute("Blink", 0)
	model.Parent = parent
	quote("Start", true)
	task.spawn(loop)
	return model
end

-- Oyunçu döyüşə qoşulur (krater-ə teleport ediləndən sonra)
function Fight.Join(player: Player)
	if not S then return end
	player:SetAttribute("BlackGokuState", "Fight")
	S.frozen[player] = nil
	S.damage[player] = S.damage[player] or 0
	S.names[player] = player.DisplayName
	local squad = api("GetSquad", player, C.SquadOwn) or {}
	local ok, json = pcall(HttpService.JSONEncode, HttpService, squad)
	player:SetAttribute("LegendarySquad", ok and json or "[]")
end

-- Döyüşü dərhal dayandırır (admin reset); onEnd çağırılmır
-- Fərdi skip (Rose transformasiyası): skip edən oyunçu dərhal Phase 2 döyüşünə keçir; boss Rose olur.
-- Digər oyunçular transformasiya cutscene-ini izləməyə davam edir (frozen qalır), sonra azad olunur.
function Fight.SkipTransform(player: Player)
	if not S or not S.frozen[player] then return end
	S.frozen[player] = nil
	player:SetAttribute("CutsceneWalk", nil)
	-- ikinci və sonrakı skip-lər: boss artıq Rose-dur, oyunçu sadəcə döyüşə qoşulur
	if S.transforming then enterPhase2(true) end
end

function Fight.Stop()
	cleanup()
end

-- Admin / test
function Fight.SetHP(fraction: number): boolean
	if not S then return false end
	S.hp = S.maxHp * math.clamp(fraction, 0, 1)
	S.anchor:SetAttribute("HP", S.hp)
	return true
end
function Fight.ForceRage(): boolean
	if not S then return false end
	S.rageUntil = 0
	enterRage()
	return true
end
-- Admin: canı 250B-dən aşağı salır -> Super Saiyan Rose cutscene-i (növbəti tick-də)
function Fight.ForceRose(): boolean
	if not S or S.stage ~= 1 or S.transforming then return false end
	S.hp = math.min(S.hp, C.Phase2.triggerHp - 1)
	S.anchor:SetAttribute("HP", S.hp)
	return true
end

-- 1-ci Kill: Phase 1 -> Super Saiyan Rose cutscene -> tam canla Phase 2. 2-ci Kill: həqiqi qələbə (mükafatlar).
function Fight.Kill(): (boolean, string)
	if not S then return false, "No active fight" end
	if S.transforming then return false, "Goku Black is transforming (cutscene is playing)" end
	if S.stage == 1 then
		S.hp = math.min(S.hp, C.Phase2.triggerHp)
		S.anchor:SetAttribute("HP", S.hp)
		beginTransform()
		return true, "Phase 1 down! Rose cutscene -> Super Saiyan Rose with full HP"
	end
	S.hp = 0
	S.anchor:SetAttribute("HP", 0)
	finish("Defeated")
	return true, "Super Saiyan Rose defeated (rewards given)"
end
function Fight.Cast(name: string): boolean
	if not S or not C.Skills[name] then return false end
	cast(name)
	return true
end

-- Spirit Bomb (SpiritBomb.server.lua): maxHP × frac zərər (transformasiya / Divine Wrath / clash zamanı işləmir)
function Fight.SpiritBomb(frac: number): (boolean, Vector3?)
	if not S or S.phase ~= "Fight" or S.transforming or S.clash then return false, S and S.cf and S.cf.Position or nil end
	if now() < S.rageUntil then return false, S.cf.Position end
	S.hp = math.max(1, S.hp - S.maxHp * math.clamp(frac, 0, 0.5)) -- son zərbəni (Phase 2 / qələbə) döyüş dövrü versin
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
	if not HOVER_ENABLED then return false, "Goku Black can't fly" end
	S.hover = (not S.hover) and AirCfg.hover[2] or nil
	S.airCheckAt = now() + AirCfg.hoverTime[2]
	S.anchor:SetAttribute("Air", S.hover ~= nil)
	blinkTo(Vector3.new(S.cf.X, S.center.Y, S.cf.Z), S.cf.Position + S.cf.LookVector * 10)
	return true, S.hover and "Goku Black took to the sky" or "Goku Black landed"
end

return Fight
