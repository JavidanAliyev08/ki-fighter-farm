-- ModuleScript: ReplicatedStorage/Shared/AirCombat
-- Boss skill-lərinin şaquli (hündürlük) məntiqi. LegendaryFight / BlackGokuFight istifadə edir.
--   Hər shape-in "ys" siyahısı var: zərbə müstəviləri (yer + havadakı hədəflərin hündürlükləri).
--   Oyunçu ayağı müstəvidən ± band (reach / radius × radiusFactor) içindədirsə vurulur → havada yuxarı / aşağı qaçmaq olar.
--   sk.air = true olan skill-lər (ultilər, nəhəng partlayışlar) bütün hündürlüklərə dəyir (shape.air).
local F = require(script.Parent:WaitForChild("FlightConfig"))
local A = F.Air

local AirCombat = {}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function extent(shape): number
	local r = shape.r or shape.r1 or (shape.w and shape.w / 2) or 0
	return math.max(A.reach, r * A.radiusFactor)
end

-- shape-in üfüqi sahəsi (pad = əlavə məsafə)
local function overlaps(shape, pos: Vector3, pad: number): boolean
	if shape.kind == "circle" then
		return (flat(pos) - flat(shape.c)).Magnitude <= shape.r + pad
	elseif shape.kind == "ring" then
		local d = (flat(pos) - flat(shape.c)).Magnitude
		return d >= shape.r0 - pad and d <= shape.r1 + pad
	elseif shape.kind == "line" then
		local rel = flat(pos) - flat(shape.o)
		local along = rel:Dot(shape.d)
		if along < -pad or along > shape.len + pad then return false end
		return (rel - shape.d * along).Magnitude <= shape.w / 2 + pad
	elseif shape.kind == "half" then
		local rel = flat(pos) - flat(shape.c)
		return rel.Magnitude <= shape.r + pad and rel:Dot(shape.d) >= -pad
	end
	return false
end
AirCombat.Overlaps = overlaps

-- ayaq hündürlüyü (HumanoidRootPart-dan 3 stud aşağı)
function AirCombat.Feet(rootPos: Vector3): number
	return rootPos.Y - 3
end

-- havadadırmı (yerdən threshold-dan yuxarı)
function AirCombat.Airborne(rootPos: Vector3, groundY: number): boolean
	return rootPos.Y - 3 - groundY >= A.threshold
end

-- Skill shape-lərinə müstəvilər əlavə edir. rootPositions = döyüşçülərin HumanoidRootPart mövqeləri.
-- Havadakı döyüşçü shape-in üfüqi sahəsindədirsə onun hündürlüyü də müstəvi olur və shape (client çəkir) oraya qalxır.
function AirCombat.Lift(shapes, sk, rootPositions: { Vector3 }, groundY: number)
	for _, shape in ipairs(shapes) do
		if sk.air then
			shape.air = true
			if shape.c then shape.c = Vector3.new(shape.c.X, groundY, shape.c.Z) end -- zona yerdə çəkilir
		else
			local ys = { groundY }
			local lift, liftD = nil, math.huge
			for _, rp in ipairs(rootPositions) do
				local feet = rp.Y - 3
				if feet - groundY >= A.threshold and overlaps(shape, rp, 6) then
					table.insert(ys, feet)
					local base = shape.c or shape.o
					local d = base and (flat(rp) - flat(base)).Magnitude or 0
					if d < liftD then lift, liftD = feet, d end
				end
			end
			shape.ys = ys
			-- görüntü: ən yaxın havadakı hədəfin hündürlüyündə (dairə / xətt) — partlayış onun ətrafında olur
			if lift and (shape.kind == "circle" or shape.kind == "line") then
				if shape.c then shape.c = Vector3.new(shape.c.X, lift, shape.c.Z) end
				if shape.o then shape.o = Vector3.new(shape.o.X, lift, shape.o.Z) end
			elseif shape.kind == "circle" or shape.kind == "ring" or shape.kind == "half" then
				-- yer AoE-ləri (boss-un mərkəzindən) həmişə YERDƏ çəkilir və vurur; boss havada olsa da telegraph göydə qalmasın
				if shape.c then shape.c = Vector3.new(shape.c.X, groundY, shape.c.Z) end
			elseif shape.kind == "line" and shape.o then
				-- xətlər də: havadakı boss atsa belə zərər yerdədir, zona da yerdə çəkilir
				shape.o = Vector3.new(shape.o.X, groundY, shape.o.Z)
			end
		end
	end
	return shapes
end

-- Şaquli yoxlama: oyunçu bu shape-in hər hansı müstəvisinə yaxındırmı
function AirCombat.InBand(shape, rootPos: Vector3): boolean
	if shape.air or not shape.ys then return true end
	local feet = rootPos.Y - 3
	local e = extent(shape)
	for _, y in ipairs(shape.ys) do
		if feet >= y - e and feet <= y + e then return true end
	end
	return false
end

-- Bossun blink hündürlüyü: pos.Y = istənilən ayaq hündürlüyü. Yerə yaxındırsa yer (və ya hover), sonra hədd.
function AirCombat.BossY(posY: number, groundY: number, hover: number?): number
	local y = posY
	if y - groundY < A.threshold then y = groundY + (hover or 0) end
	return math.clamp(y, groundY, groundY + A.bossMaxAlt)
end

return AirCombat
