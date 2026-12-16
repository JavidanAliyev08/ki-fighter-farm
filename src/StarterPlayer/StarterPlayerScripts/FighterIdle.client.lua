-- src-managed: Fighter animasiyaları (yalnız client görüntüsü; server modelinə toxunmur).
-- Rig v2 fighterlər (FighterRig): döyüş duruşu + nəfəs / ağırlıq dəyişmə / bəziləri yerində sıçrayır,
-- hərdən təsadüfi hərəkət: yumruq seriyası, təpik, Ki dalğası (şüa), güc toplama (şok dalğası), poza, ətrafa baxma.
-- Köhnə (rig-siz) modellər əvvəlki kimi yüngülcə yellənir.
-- Hərəkət keyfiyyəti: pozalar yay (spring) ilə izlənir (hədəfi bir az keçib oturur), zərbədən əvvəl geri çəkilmə
-- (anticipation), zərbə anında qısa dayanma (hit-stop) + işıq, yaxındakı oyunçuya başla baxma, plaş / bant yellənməsi.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FighterRig"))
local VisualSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VisualSettings"))

local RANGE = 150 -- bu məsafədən uzaqda animasiya dayanır
local NEAR = 70 -- bundan yaxında ~30 FPS, uzaqda ~15 FPS
local V = Vector3.new
local FIELDS = Rig.Fields
local HAND_R = V(1.33, 2.3, -0.1)
local HAND_L = V(-1.33, 2.3, -0.1)
local rng = Random.new()
local playerPos: Vector3? = nil -- yerli oyunçunun başı (look-at üçün), hər kadr yenilənir
local LOOK_RANGE = 26
local HITSTOP = 0.07

local fxFolder = Instance.new("Folder")
fxFolder.Name = "_KFF_FighterFX"
fxFolder.Parent = workspace

local tracked = {}

---------------------------------------------------------------------------
-- Köməkçilər
---------------------------------------------------------------------------
local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- [a, b] aralığında 0 -> 1 -> 0
local function pulse(u: number, a: number, b: number): number
	if u <= a or u >= b then
		return 0
	end
	return math.sin((u - a) / (b - a) * math.pi)
end

local function fxPart(shape: Enum.PartType, color: Color3, size: Vector3, cf: CFrame, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Shape = shape
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Transparency = transparency
	p.Parent = fxFolder
	return p
end

local function handWorld(info, solved, side: string): Vector3
	local cf = Rig.BoneWorld(info.cap, solved["LArm" .. side])
	return cf * ((side == "R" and HAND_R or HAND_L) * info.cap.scale)
end

---------------------------------------------------------------------------
-- Pozalar
---------------------------------------------------------------------------
local function idlePose(info, t: number)
	local p = Rig.GuardPose()
	local ph = info.ph
	local br = math.sin(t * 2.1 + ph) -- nəfəs
	local sway = math.sin(t * 1.15 + ph) -- ağırlığı ayaqdan-ayağa keçirmə
	local sway2 = math.sin(t * 2.3 + ph * 1.7)
	local roll = math.sin(t * 1.6 + ph * 0.6) -- çiyin yırğalanması
	local bob = info.bounce and math.abs(math.sin(t * 4.2 + ph)) * 0.16 or math.abs(sway) * 0.05
	-- çanaq: yana yırğalanır, enib-qalxır, bir az fırlanır
	p.pel += V(sway * 0.16, br * 0.04 + bob - math.abs(sway) * 0.06, sway2 * 0.04)
	p.pelR += V(0, sway * 0.12, -sway * 0.06)
	-- gövdə: çanağın əksinə əyilir (təbii balans), nəfəs, çiyin fırlanması
	p.chest += V(br * 0.04 + sway2 * 0.03, -sway * 0.1 + roll * 0.08, sway * 0.09)
	-- baş: rəqibə baxır, yüngül tərpənir
	p.head += V(-br * 0.02 + math.sin(t * 0.9 + ph) * 0.05, math.sin(t * 0.45 + ph) * 0.18 + sway * 0.08, -sway * 0.06)
	-- qollar: yumruqlar yuxarı-aşağı oynayır, bir-birindən fərqli tempdə
	p.uaR += V(br * 0.05 + roll * 0.08, 0, math.sin(t * 1.4 + ph) * 0.06)
	p.uaL += V(br * 0.05 - roll * 0.08, 0, -math.sin(t * 1.25 + ph) * 0.06)
	p.laR += V(math.sin(t * 1.9 + ph) * 0.12, 0, 0)
	p.laL += V(math.sin(t * 1.7 + ph + 1) * 0.12, 0, 0)
	-- ayaqlar: hərdən kiçik addım/çəki dəyişmə
	local step = math.sin(t * 0.55 + ph)
	p.fL += V(0, math.max(0, math.sin(t * 2.3 + ph)) * 0.08 * math.max(0, step), step * 0.08)
	p.fR += V(0, math.max(0, -math.sin(t * 2.3 + ph)) * 0.08 * math.max(0, -step), -step * 0.06)
	return p
end

local function punchR(p, k: number)
	p.uaR = p.uaR:Lerp(V(1.55, 0, -0.12), k)
	p.laR = p.laR:Lerp(V(0.08, 0, 0), k)
	p.chest += V(0, 0.5 * k, 0)
	p.pelR += V(0, 0.15 * k, 0)
end

-- zərbə əyrisi: əvvəl bir az geri çəkilir (anticipation), sonra irəli
local function jab(u: number, a: number, b: number): number
	return pulse(u, a, b) - 0.35 * pulse(u, a - 0.12, a + 0.03)
end

local function punchL(p, k: number)
	p.uaL = p.uaL:Lerp(V(1.55, 0, 0.12), k)
	p.laL = p.laL:Lerp(V(0.08, 0, 0), k)
	p.chest += V(0, -0.35 * k, 0)
end

---------------------------------------------------------------------------
-- Effektlər: start(info) -> step(u, solved) -> bool (davam?), cleanup()
---------------------------------------------------------------------------
local FX = {}

FX.KiWave = function(info)
	local col = info.ki
	local s = info.cap.scale
	local ball = fxPart(Enum.PartType.Ball, col, V(0.2, 0.2, 0.2), info.cap.base, 1)
	local light = Instance.new("PointLight")
	light.Color = col
	light.Range = 12
	light.Brightness = 0
	light.Parent = ball
	local beam, core
	local function step(u: number, solved)
		local mid = (handWorld(info, solved, "R") + handWorld(info, solved, "L")) / 2
		if u < 1.3 then
			local k = math.clamp((u - 0.3) / 1.0, 0, 1)
			local d = (0.25 + 1.1 * k) * s
			ball.Size = V(d, d, d)
			ball.CFrame = CFrame.new(mid)
			ball.Transparency = 1 - k * 0.9
			light.Brightness = 3 * k
		elseif u < 2.45 then
			local fwd = info.cap.base.LookVector
			if not beam then
				beam = fxPart(Enum.PartType.Cylinder, col, V(1, 1, 1), CFrame.new(mid), 0.15)
				core = fxPart(Enum.PartType.Cylinder, Color3.new(1, 1, 1), V(1, 1, 1), CFrame.new(mid), 0.1)
			end
			local k = ease((u - 1.3) / 0.25)
			local fade = math.clamp((u - 2.0) / 0.45, 0, 1)
			local len = 10 * k * s + 0.1
			local dia = 1.3 * s * (1 - fade * 0.7)
			local cf = CFrame.lookAt(mid, mid + fwd) * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0, math.pi / 2, 0)
			beam.Size = V(len, dia, dia)
			beam.CFrame = cf
			beam.Transparency = 0.15 + fade * 0.85
			core.Size = V(len, dia * 0.45, dia * 0.45)
			core.CFrame = cf
			core.Transparency = 0.1 + fade * 0.9
			local bd = 1.6 * s
			ball.Size = V(bd, bd, bd)
			ball.CFrame = CFrame.new(mid)
			ball.Transparency = 0.1 + fade * 0.9
			light.Brightness = 4 * (1 - fade)
		else
			return false
		end
		return true
	end
	local function cleanup()
		ball:Destroy()
		if beam then beam:Destroy() end
		if core then core:Destroy() end
	end
	return step, cleanup
end

FX.Shock = function(info)
	local col = info.ki
	local s = info.cap.scale
	local root = info.cap.base
	local ring, light
	local function step(u: number)
		if u >= 0.3 and not ring then
			ring = fxPart(Enum.PartType.Cylinder, col, V(0.15, 1, 1), root * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2), 0.2)
			light = Instance.new("PointLight")
			light.Color = col
			light.Range = 16
			light.Brightness = 4
			light.Parent = ring
		end
		if ring then
			local k = math.clamp((u - 0.3) / 0.7, 0, 1)
			local r = (1 + 9 * k) * s
			ring.Size = V(0.15, r, r)
			ring.Transparency = 0.2 + 0.8 * k
			light.Brightness = 4 * (1 - math.clamp((u - 0.3) / 1.6, 0, 1))
		end
		return u < 2.3
	end
	local function cleanup()
		if ring then ring:Destroy() end
	end
	return step, cleanup
end

-- Meditate: soft ki glow under the floating fighter
FX.Calm = function(info)
	local col = info.ki
	local s = info.cap.scale
	local glow = fxPart(Enum.PartType.Cylinder, col, V(0.08, 0.1, 0.1), info.cap.base * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.pi / 2), 1)
	local light = Instance.new("PointLight")
	light.Color = col
	light.Range = 9
	light.Brightness = 0
	light.Parent = glow
	local function step(u: number)
		local k = math.clamp(u / 0.8, 0, 1) * (1 - math.clamp((u - 3.9) / 0.7, 0, 1))
		local d = (3 + math.sin(u * 2.2) * 0.3) * s * k + 0.1
		glow.Size = V(0.08, d, d)
		glow.Transparency = 1 - k * 0.55
		light.Brightness = 1.5 * k
		return u < 4.6
	end
	local function cleanup() glow:Destroy() end
	return step, cleanup
end

---------------------------------------------------------------------------
-- Hərəkətlər (u = hərəkətin başlanğıcından keçən saniyə)
---------------------------------------------------------------------------
local ACTIONS = {
	{ name = "Combo", weight = 30, dur = 1.3, speed = 30, hits = { { 0.2, "L" }, { 0.53, "R" }, { 0.87, "L" } }, pose = function(p, u)
		punchL(p, jab(u, 0.04, 0.36))
		punchR(p, jab(u, 0.34, 0.72))
		punchL(p, jab(u, 0.7, 1.04))
	end },
	{ name = "Kick", weight = 20, dur = 1.1, speed = 22, hits = { { 0.51, "F" } }, pose = function(p, u)
		local chamber = ease(u / 0.25) * (1 - ease((u - 0.75) / 0.3))
		local ext = pulse(u, 0.22, 0.8)
		p.fR = p.fR:Lerp(V(0.6, 2.0, -0.7), chamber):Lerp(V(0.45, 2.6, -1.95), ext)
		p.frR = p.frR:Lerp(V(0.9, 0, 0), math.max(chamber, ext))
		p.chest += V(0.28 * math.max(chamber, ext), -0.1 * ext, 0)
		p.pelR += V(0, 0.35 * ext, 0)
		p.pel += V(0, -0.08 * chamber, 0.1 * ext)
	end },
	{ name = "KiWave", weight = 15, dur = 2.7, speed = 14, fx = "KiWave", pose = function(p, u)
		local c = ease(u / 0.35) * (1 - ease((u - 1.3) / 0.15))
		local f = ease((u - 1.3) / 0.12) * (1 - ease((u - 2.3) / 0.35))
		p.pel += V(0, -0.25 * c - 0.12 * f, 0)
		p.pelR += V(0, 0.25 * c, 0)
		p.chest += V(0.05 * c, -0.55 * c, 0)
		p.head += V(0, 0.45 * c, 0)
		p.uaR = p.uaR:Lerp(V(-0.35, 0, 0.15), c):Lerp(V(1.5, 0, -0.3), f)
		p.laR = p.laR:Lerp(V(1.45, 0, -0.35), c):Lerp(V(0.12, 0, 0), f)
		p.uaL = p.uaL:Lerp(V(0.35, 0, 0.8), c):Lerp(V(1.5, 0, 0.3), f)
		p.laL = p.laL:Lerp(V(1.5, 0, 0.35), c):Lerp(V(0.12, 0, 0), f)
		p.fL = p.fL:Lerp(V(-0.85, 0.65, -0.6), f)
	end },
	{ name = "PowerUp", weight = 15, dur = 2.3, speed = 16, fx = "Shock", pose = function(p, u)
		local k = ease(u / 0.3) * (1 - ease((u - 1.9) / 0.4))
		local sh = k * 0.035
		p.pel = p.pel:Lerp(V(0, -0.5, 0), k) + V(rng:NextNumber(-sh, sh), rng:NextNumber(-sh, sh), 0)
		p.pelR = p.pelR:Lerp(Vector3.zero, k)
		p.chest = p.chest:Lerp(V(0.2, 0, 0), k)
		p.head = p.head:Lerp(V(0.35, 0, 0), k)
		p.uaR = p.uaR:Lerp(V(0.25, 0, 0.55), k)
		p.laR = p.laR:Lerp(V(0.7, 0, 0.1), k)
		p.uaL = p.uaL:Lerp(V(0.25, 0, -0.55), k)
		p.laL = p.laL:Lerp(V(0.7, 0, -0.1), k)
		p.fR = p.fR:Lerp(V(0.95, 0.65, 0.1), k)
		p.fL = p.fL:Lerp(V(-0.95, 0.65, -0.1), k)
		p.frR = p.frR:Lerp(V(0, -0.3, 0), k)
		p.frL = p.frL:Lerp(V(0, 0.3, 0), k)
	end },
	{ name = "Flex", weight = 10, dur = 1.8, speed = 12, pose = function(p, u)
		local k = ease(u / 0.35) * (1 - ease((u - 1.4) / 0.4))
		p.pel = p.pel:Lerp(V(0, -0.15, 0), k)
		p.pelR = p.pelR:Lerp(Vector3.zero, k)
		p.chest = p.chest:Lerp(V(0.06, 0, 0), k)
		p.head = p.head:Lerp(V(0.12, 0, 0), k)
		p.uaR = p.uaR:Lerp(V(0.15, 0, 1.45), k)
		p.laR = p.laR:Lerp(V(0.35, 0, 1.5), k)
		p.uaL = p.uaL:Lerp(V(0.15, 0, -1.45), k)
		p.laL = p.laL:Lerp(V(0.35, 0, -1.5), k)
		p.fR = p.fR:Lerp(V(0.7, 0.65, 0.05), k)
		p.fL = p.fL:Lerp(V(-0.7, 0.65, -0.05), k)
	end },
	{ name = "Look", weight = 10, dur = 2.4, speed = 8, pose = function(p, u)
		local w = math.sin(u / 2.4 * math.pi * 2)
		p.head += V(-0.05, w * 0.65, 0)
		p.chest += V(0, w * 0.15, 0)
	end },
	-- floats up cross-legged, hands on knees, slow bob
	{ name = "Meditate", weight = 12, dur = 4.6, speed = 6, fx = "Calm", pose = function(p, u)
		local k = ease(u / 0.6) * (1 - ease((u - 3.9) / 0.7))
		local lift = 1.1 + math.sin(u * 2.2) * 0.12
		p.pel = p.pel:Lerp(V(0, lift, 0), k)
		p.pelR = p.pelR:Lerp(Vector3.zero, k)
		p.chest = p.chest:Lerp(V(0.04, 0, 0), k)
		p.head = p.head:Lerp(V(0.18, 0, 0), k)
		p.uaR = p.uaR:Lerp(V(0.55, 0, 0.42), k)
		p.laR = p.laR:Lerp(V(0.55, 0, -0.1), k)
		p.uaL = p.uaL:Lerp(V(0.55, 0, -0.42), k)
		p.laL = p.laL:Lerp(V(0.55, 0, 0.1), k)
		p.fR = p.fR:Lerp(V(-0.32, lift + 2.05, -0.55), k)
		p.fL = p.fL:Lerp(V(0.32, lift + 1.95, -0.5), k)
		p.frR = p.frR:Lerp(V(0, 0, 0.6), k)
		p.frL = p.frL:Lerp(V(0, 0, -0.6), k)
	end },
	-- both arms overhead, lean back, side bend
	{ name = "Stretch", weight = 8, dur = 2.4, speed = 10, pose = function(p, u)
		local k = ease(u / 0.45) * (1 - ease((u - 1.9) / 0.5))
		local bend = math.sin(u * 2.6) * 0.22
		p.pel = p.pel:Lerp(V(0, 0.05, 0), k)
		p.pelR = p.pelR:Lerp(Vector3.zero, k)
		p.chest = p.chest:Lerp(V(-0.22, 0, bend), k)
		p.head = p.head:Lerp(V(-0.25, 0, bend * 0.5), k)
		p.uaR = p.uaR:Lerp(V(2.85, 0, 0.22), k)
		p.laR = p.laR:Lerp(V(0.15, 0, 0), k)
		p.uaL = p.uaL:Lerp(V(2.85, 0, -0.22), k)
		p.laL = p.laL:Lerp(V(0.15, 0, 0), k)
		p.fR = p.fR:Lerp(V(0.55, 0.65, 0), k)
		p.fL = p.fL:Lerp(V(-0.55, 0.65, 0), k)
	end },
	-- jab, jab, cross, uppercut with a bounce
	{ name = "Shadowbox", weight = 14, dur = 1.75, speed = 32, hits = { { 0.13, "L" }, { 0.37, "L" }, { 0.65, "R" }, { 1.12, "R" } }, pose = function(p, u)
		p.pel += V(0, math.abs(math.sin(u * 9)) * 0.1, 0)
		punchL(p, jab(u, 0.02, 0.24))
		punchL(p, jab(u, 0.26, 0.48))
		punchR(p, jab(u, 0.48, 0.82))
		local up = pulse(u, 0.85, 1.4)
		p.uaR = p.uaR:Lerp(V(2.3, 0, -0.15), up)
		p.laR = p.laR:Lerp(V(1.1, 0, 0), up)
		p.pel += V(0, 0.18 * up, 0)
		p.chest += V(-0.18 * up, 0.35 * up, 0)
	end },
	-- palm out, fingers "come here"
	{ name = "Taunt", weight = 6, dur = 2.0, speed = 12, pose = function(p, u)
		local k = ease(u / 0.3) * (1 - ease((u - 1.6) / 0.4))
		p.uaR = p.uaR:Lerp(V(1.25, 0, -0.15), k)
		p.laR = p.laR:Lerp(V(0.45 + math.max(0, math.sin(u * 11)) * 0.9, 0, 0), k)
		p.uaL = p.uaL:Lerp(V(0.2, 0, -0.25), k)
		p.laL = p.laL:Lerp(V(0.4, 0, 0), k)
		p.head = p.head:Lerp(V(-0.08, 0, 0.18), k)
		p.chest += V(-0.06 * k, -0.15 * k, 0)
	end },
}
local TOTAL_WEIGHT = 0
for _, a in ipairs(ACTIONS) do
	TOTAL_WEIGHT += a.weight
end

local ACTION_BY_NAME = {}
for _, a in ipairs(ACTIONS) do
	ACTION_BY_NAME[a.name] = a
end

-- only = "Combo,Kick,KiWave" (model attr TrainAct, Training Yard): yalnız bu hərəkətlər seçilir
local function pickAction(only: string?)
	if only and only ~= "" then
		local list = string.split(only, ",")
		local a = ACTION_BY_NAME[list[rng:NextInteger(1, #list)]]
		if a then return a end
	end
	local r = rng:NextNumber() * TOTAL_WEIGHT
	for _, a in ipairs(ACTIONS) do
		r -= a.weight
		if r <= 0 then
			return a
		end
	end
	return ACTIONS[1]
end

---------------------------------------------------------------------------
-- İzləmə
---------------------------------------------------------------------------
local function stopFx(info)
	if info.fxEnd then
		pcall(info.fxEnd)
	end
	info.fxStep, info.fxEnd = nil, nil
end

local function remove(m)
	local info = tracked[m]
	if not info then return end
	tracked[m] = nil
	stopFx(info)
	for _, c in ipairs(info.conns or {}) do
		c:Disconnect()
	end
end

local function add(m: Instance)
	if not m:IsA("Model") then return end
	task.defer(function()
		if not m.Parent or tracked[m] then return end
		if not m.PrimaryPart then
			m:WaitForChild("HumanoidRootPart", 10)
			if not m.PrimaryPart or not m.Parent then return end
		end
		local now = os.clock()
		local info = { m = m, base = m:GetPivot(), ph = rng:NextNumber(0, math.pi * 2), last = now }
		local cap = Rig.Capture(m)
		if cap then
			info.cap = cap
			info.cur = Rig.GuardPose()
			info.vel = {}
			for _, f in ipairs(FIELDS) do info.vel[f] = Vector3.zero end
			info.solved = {}
			info.cfs = {}
			info.bounce = rng:NextNumber() < 0.5
			info.nextAt = now + rng:NextNumber(1, 7)
			info.ki = m:GetAttribute("KiColor") or Color3.fromRGB(120, 200, 255)
			info.conns = {
				m.DescendantAdded:Connect(function(d)
					if d:IsA("BasePart") then info.addPending = true end
				end),
				m.DescendantRemoving:Connect(function(d)
					if cap.known[d] then info.dirty = true end
				end),
			}
		end
		tracked[m] = info
	end)
end

for _, m in ipairs(CollectionService:GetTagged("KFF_Fighter")) do
	add(m)
end
CollectionService:GetInstanceAddedSignal("KFF_Fighter"):Connect(add)
CollectionService:GetInstanceRemovedSignal("KFF_Fighter"):Connect(remove)

-- zərbə anı: kiçik işıq halqası əl / ayaq ucunda
local function impactFlash(info, side: string)
	if not VisualSettings.FxAllowed(info.m) then return end
	local pos
	if side == "F" then
		pos = info.cap.base * (V(0.45, 2.6, -1.95) * info.cap.scale)
	else
		pos = handWorld(info, info.solved, side)
	end
	local s = info.cap.scale
	local p = fxPart(Enum.PartType.Ball, Color3.new(1, 1, 1), V(0.3, 0.3, 0.3) * s, CFrame.new(pos), 0.1)
	local ring = fxPart(Enum.PartType.Cylinder, info.ki, V(0.05, 0.4, 0.4) * s, CFrame.lookAt(pos, pos + info.cap.base.LookVector) * CFrame.Angles(0, math.pi / 2, 0), 0.2)
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local k = (os.clock() - t0) / 0.18
		if k >= 1 then
			conn:Disconnect()
			p:Destroy()
			ring:Destroy()
			return
		end
		p.Size = V(0.3, 0.3, 0.3) * s * (1 + k * 1.6)
		p.Transparency = 0.1 + 0.9 * k
		ring.Size = V(0.05, 0.4 + 2.2 * k, 0.4 + 2.2 * k) * s
		ring.Transparency = 0.2 + 0.8 * k
	end)
end

local function stepRig(info, t: number, dt: number)
	local cap = info.cap
	if info.dirty then
		info.dirty = false
		Rig.Prune(cap)
	end
	if info.addPending then
		info.addPending = false
		Rig.AddParts(cap, info.m)
	end

	-- hit-stop: zərbə anında poza bir anlıq donur (hərəkətin vaxtı da dayanır)
	if info.freezeUntil and t < info.freezeUntil then return end
	local target = idlePose(info, t)
	local speed = 8
	local act = info.action
	if act then
		local u = t - info.actStart
		if act.hits then
			local prevU = info.prevU or 0
			for _, h in act.hits do
				if prevU < h[1] and u >= h[1] then
					info.freezeUntil = t + HITSTOP
					info.actStart += HITSTOP
					impactFlash(info, h[2])
				end
			end
			info.prevU = u
		end
		if u >= act.dur then
			info.action = nil
			stopFx(info)
			info.nextAt = t + rng:NextNumber(2.5, 6)
		else
			act.pose(target, u)
			speed = act.speed
		end
	elseif t >= info.nextAt then
		act = pickAction(info.m:GetAttribute("TrainAct"))
		info.action = act
		info.actStart = t
		info.prevU = 0
			if info.m:GetAttribute("TrainAct") then info.m:SetAttribute("TrainHit", t) end -- Training Yard: dummy-yə zərbə siqnalı
		if act.fx and FX[act.fx] and VisualSettings.FxAllowed(info.m) then -- Settings: hücum effektləri
			info.fxStep, info.fxEnd = FX[act.fx](info)
		end
	end

	-- yaxındakı oyunçuya başla bax (hərəkət yoxdursa tam, varsa yarım)
	if playerPos then
		local lp = cap.base:PointToObjectSpace(playerPos)
		local d = lp.Magnitude / math.max(cap.scale, 0.1)
		if d < LOOK_RANGE then
			local wt = (1 - math.clamp((d - LOOK_RANGE * 0.6) / (LOOK_RANGE * 0.4), 0, 1)) * (info.action and 0.4 or 1)
			local yaw = math.clamp(math.atan2(-lp.X, -lp.Z), -0.85, 0.85)
			local pitch = math.clamp(math.atan2(lp.Y - 5.4 * cap.scale, math.sqrt(lp.X * lp.X + lp.Z * lp.Z)), -0.4, 0.4)
			target.head += V(pitch * 0.7 * wt, yaw * 0.75 * wt, 0)
			target.chest += V(0, yaw * 0.22 * wt, 0)
		end
	end

	-- yay (spring): sürətli hərəkətlərdə hədəfi bir az keçib oturur, sakit duruşda yumşaq
	local cur, vel = info.cur, info.vel
	local w = speed
	local z = act and 0.62 or 0.9
	local h = math.min(dt, 0.2)
	local n = math.max(1, math.ceil(h / (1 / 90)))
	local sdt = h / n
	for _ = 1, n do
		for _, k in ipairs(FIELDS) do
			local v = vel[k] + ((target[k] - cur[k]) * (w * w) - vel[k] * (2 * z * w)) * sdt
			vel[k] = v
			cur[k] += v * sdt
		end
	end
	local solved = Rig.Solve(cur, info.solved)
	Rig.Frames(cap, solved, info.cfs)
	-- ikinci dərəcəli hərəkət: plaş / bant / şərf ətalətlə yellənir
	if info.swayN ~= #cap.parts then
		info.swayN = #cap.parts
		info.sway = {}
		for i, part in ipairs(cap.parts) do
			local nm = part.Name:gsub("^Acc_", "") -- FighterAccessories adları "Acc_" ilə başlayır
			if nm == "Cape" or nm == "CapeHem" or nm == "HeadbandTail" or nm == "ScarfTail" then
				table.insert(info.sway, { i = i, h = part.Size.Y / 2, amp = nm == "CapeHem" and 1.5 or (nm == "Cape" and 1 or 1.8) })
			end
		end
	end
	if #info.sway > 0 then
		local energy = math.clamp((speed - 8) / 24, 0, 1)
		for _, sw in info.sway do
			local cf = info.cfs[sw.i]
			if cf then
				local a = sw.amp * ((0.05 + 0.13 * energy) * math.sin(t * (1.8 + 5 * energy) + info.ph + sw.i * 0.35) + 0.07 * energy)
				info.cfs[sw.i] = cf * CFrame.new(0, sw.h, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, -sw.h, 0)
			end
		end
	end
	if #cap.parts > 0 then
		local ok = pcall(workspace.BulkMoveTo, workspace, cap.parts, info.cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if not ok then info.dirty = true end
	end
	if info.fxStep then
		local ok, keep = pcall(info.fxStep, t - info.actStart, solved)
		if not ok or not keep then stopFx(info) end
	end
end

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local t = os.clock()
	local ch = game:GetService("Players").LocalPlayer.Character
	local hd = ch and ch:FindFirstChild("Head")
	playerPos = hd and hd.Position or nil
	for m, info in pairs(tracked) do
		if not m.Parent then
			remove(m)
		else
			local dist = (info.base.Position - camPos).Magnitude
			local interval = dist < NEAR and 1 / 30 or 1 / 15
			-- Settings: gizlədilmiş (başqa oyunçunun) fighterləri animasiya etmə
			if dist < RANGE and t - info.last >= interval and VisualSettings.FighterVisible(m) then
				local dt = t - info.last
				info.last = t
				if info.cap then
					stepRig(info, t, dt)
				else
					-- köhnə model: yüngül yellənmə
					local k = math.sin(t * 2.2 + info.ph)
					m:PivotTo(info.base * CFrame.new(0, 0.12 + k * 0.12, 0) * CFrame.Angles(0, math.sin(t * 0.8 + info.ph) * 0.05, 0))
				end
			elseif dist >= RANGE then
				info.last = t
				if info.fxStep then stopFx(info) end
			end
		end
	end
end)
