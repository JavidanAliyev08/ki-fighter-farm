-- ModuleScript: ReplicatedStorage/Shared/FlightConfig
-- Uçuş (Flight.client.lua + FlightServer.server.lua) və boss-ların hava döyüşü (AirCombat) tənzimləri.
-- Zonalar: Legendary arena / Black Goku qurbangahı / Black Goku krateri = silindr (radius + maks. hündürlük),
-- əsas xəritə = qutu (±Map.half) + yerin üstündən maks. hündürlük. Zonadan kənarda uçmaq olmur (avtomatik enir).
local F = {}

-- İdarəetmə
F.ToggleKey = Enum.KeyCode.F        -- uç / en (prompt göstərilərkən işləmir)
F.UpKey = Enum.KeyCode.Space        -- yuxarı
F.DownKeys = { Enum.KeyCode.LeftControl, Enum.KeyCode.C } -- aşağı
F.BoostKey = Enum.KeyCode.R         -- Ki Boost (sürətli uçuş); Shift deyil — oyunda Shift Lock açıqdır
F.DashKey = Enum.KeyCode.Q          -- havada 3D atılma (Dash.client uçarkən işləmir)

-- Hərəkət
F.Speed = 60            -- baza uçuş sürəti
F.WalkMult = 1.5        -- sürət = max(Speed, WalkSpeed × WalkMult): Speed upgrade-i uçuşa da təsir edir
F.BoostMult = 2.0       -- Ki Boost çarpanı
F.MaxSpeed = 260        -- yuxarı hədd
F.Vertical = 45         -- Space / Ctrl ilə şaquli sürət
F.Accel = 7             -- sürətin hədəfə yaxınlaşma tempi (böyük = kəskin)
F.TakeoffImpulse = 38   -- yerdən qalxanda yuxarı təkan
F.LandDistance = 3.6    -- aşağı enərkən ayaqla yer arası bu qədər olanda avtomatik yerə enir
F.Tilt = 70             -- sürətli uçuşda irəli əyilmə (dərəcə)
F.BoostTilt = 85
F.DashSpeed = 175
F.DashTime = 0.18
F.DashCooldown = 0.45
F.Colors = { Aura = Color3.fromRGB(150, 230, 255), Boost = Color3.fromRGB(255, 240, 150) }

-- Sərhədlər
F.Map = {
	half = 760,          -- əsas xəritə: |X|, |Z| ≤ 760 (plotlar ±712)
	maxAlt = 70,         -- yerin üstündən maks. hündürlük
	ceiling = 150,       -- yer bundan aşağıdırsa mütləq tavan (Sky Islands-a uçub çatmaq olmur)
	outside = 220,       -- qutudan bu qədər kənardadırsa (başqa məkan) uçuş bağlıdır
}
-- arena zonaları: center = model.marker mövqeyi, radius (üfüqi), maxAlt (mərkəzdən yuxarı)
F.Arenas = {
	{ name = "Legendary", model = "LegendaryArena", marker = "Origin", radius = 145, maxAlt = 60 }, -- sərhəd divarı 150
	{ name = "BlackGokuCrater", model = "BlackGokuArena", sub = "FightZone", marker = "FightOrigin", radius = 198, maxAlt = 70 },
	{ name = "BlackGokuAltar", model = "BlackGokuArena", marker = "Origin", radius = 420, maxAlt = 60 },
	{ name = "KamiLookout", model = "KamiLookout", marker = "Deck", radius = 75, maxAlt = 70, minY = 520 }, -- Kami's Lookout (Y≈620); minY: aşağıda əsas xəritənin qaydası
}
F.ArenaReach = 200      -- arena mərkəzindən radius + bu qədər içindəsə həmin arena zonasıdır
F.ServerSlack = 18      -- server sərhədi bu qədər aşanı geri qaytarır (client yumşaq saxlayır)

-- Hava döyüşü (boss-lar)
F.Air = {
	threshold = 7,        -- ayaqları yerdən bu qədər yuxarıdırsa "havada" sayılır
	reach = 12,           -- zərbə müstəvisindən yuxarı / aşağı vuran məsafə (minimum)
	radiusFactor = 0.45,  -- böyük AoE-lər şaquli də böyükdür: ± max(reach, radius × bu)
	bossMaxAlt = 55,      -- boss mərkəzdən ən çox bu qədər qalxır
	hover = { 18, 32 },   -- boss özü havaya qalxanda hündürlük aralığı
	hoverChance = 0.35,   -- hər air-check-də havaya qalxma şansı
	hoverEvery = { 9, 15 }, -- air-check aralığı (saniyə)
	hoverTime = { 6, 11 },  -- havada qalma müddəti
}

local function marker(def): BasePart?
	local m = workspace:FindFirstChild(def.model)
	if def.sub then m = m and m:FindFirstChild(def.sub) end
	if not m then return nil end
	for _, c in ipairs(m:GetChildren()) do
		if c.Name == def.marker and c:IsA("BasePart") then return c end
	end
	return nil
end

-- Mövqeyə görə zona: { kind = "arena", center, radius, top } | { kind = "map" } | nil (uçmaq olmaz)
function F.ZoneAt(pos: Vector3)
	local best, bestD = nil, math.huge
	for _, def in ipairs(F.Arenas) do
		local m = marker(def)
		if m then
			local c = m.Position
			local d = Vector3.new(pos.X - c.X, 0, pos.Z - c.Z).Magnitude
			if d < def.radius + F.ArenaReach and math.abs(pos.Y - c.Y) < 500 and pos.Y >= (def.minY or -math.huge) and d - def.radius < bestD then
				best, bestD = { kind = "arena", name = def.name, center = c, radius = def.radius, top = c.Y + def.maxAlt }, d - def.radius
			end
		end
	end
	if best then return best end
	local h = F.Map.half + F.Map.outside
	if math.abs(pos.X) <= h and math.abs(pos.Z) <= h then
		return { kind = "map" }
	end
	return nil
end

-- Yerin hündürlüyü (aşağıya ray). exclude = personajlar
function F.GroundY(pos: Vector3, exclude: { Instance }?): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude or {}
	params.IgnoreWater = false
	local hit = workspace:Raycast(pos, Vector3.new(0, -500, 0), params)
	return hit and hit.Position.Y or nil
end

-- Zonanın içinə sıxılmış mövqe və tavan. groundY = ayaq altındakı yer (map üçün)
function F.Clamp(pos: Vector3, zone, groundY: number?): (Vector3, number)
	if zone.kind == "arena" then
		local c = zone.center
		local rel = Vector3.new(pos.X - c.X, 0, pos.Z - c.Z)
		if rel.Magnitude > zone.radius then rel = rel.Unit * zone.radius end
		return Vector3.new(c.X + rel.X, pos.Y, c.Z + rel.Z), zone.top
	end
	local h = F.Map.half
	local g = groundY or 0
	local top = g + F.Map.maxAlt
	if g < F.Map.ceiling then top = math.min(top, F.Map.ceiling) end
	return Vector3.new(math.clamp(pos.X, -h, h), pos.Y, math.clamp(pos.Z, -h, h)), top
end

return F
