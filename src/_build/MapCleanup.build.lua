-- ModuleScript (src/_build/MapCleanup.build.lua): xəritə təmizliyi + polishing, edit rejimində bir dəfə işləyir. Idempotent.
-- 1) Z-fighting (titrəyən səthlər): eyni müstəvidə üst-üstə düşən, görünüşü fərqli iki Block hissəsinin üzləri
--    (məs. Plot.Base ilə Path kənarı, divar ilə döşəmə) -> kiçik üzlü hissə üz istiqamətində NUDGE qədər çəkilir.
--    Fırlanmış hissələr də (Plot2/4/6/8) yoxlanır. "Base" adlı hissələr və Humanoid modelləri tərpədilmir.
--    Hissəyə "NoNudge" atributu qoyulsa toxunulmur.
-- 2) Köhnə Studs / Inlet / Universal / Weld / Glue səthləri -> Smooth (yalnız anchored hissələr; Hinge/Motor toxunulmur).
-- Nəticə Output-a yazılır ([MapCleanup]).

local NUDGE = 0.02 -- çəkilmə məsafəsi (studs), gözlə görünmür
local EPS = 0.006 -- bu fərqdən az olan üzlər eyni müstəvidə sayılır
local MIN_OVERLAP = 0.05 -- üst-üstə düşmənin minimum eni (studs)

local OLD_SURFACES = {
	[Enum.SurfaceType.Studs] = true,
	[Enum.SurfaceType.Inlet] = true,
	[Enum.SurfaceType.Universal] = true,
	[Enum.SurfaceType.Weld] = true,
	[Enum.SurfaceType.Glue] = true,
}
local SURFACE_PROPS = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }

local function inRig(p: Instance): boolean
	local m = p:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then return true end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

local function isBlock(p: Instance): boolean
	return p:IsA("Part") and p.ClassName == "Part" and (p :: Part).Shape == Enum.PartType.Block
end

local function visible(p: BasePart): boolean
	return p.Transparency < 0.98
end

local function sameLook(a: BasePart, b: BasePart): boolean
	return a.Color == b.Color and a.Material == b.Material and math.abs(a.Transparency - b.Transparency) < 0.01
		and a.MaterialVariant == b.MaterialVariant
end

local function canMove(p: BasePart): boolean
	return p.Anchored and p.Name ~= "Base" and not p:GetAttribute("NoNudge") and not inRig(p)
end

-- R (B-nin A-ya nisbətən fırlanması) yalnız 0 / ±1 elementlərdən ibarətdirsə true; |R| matrisini qaytarır
local function alignedAbs(R: CFrame): { { number } }?
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = R:GetComponents()
	local m = { { r00, r01, r02 }, { r10, r11, r12 }, { r20, r21, r22 } }
	for i = 1, 3 do
		for j = 1, 3 do
			local v = math.abs(m[i][j])
			if v > 1e-3 and math.abs(v - 1) > 1e-3 then return nil end
			m[i][j] = v
		end
	end
	return m
end

local function comp(v: Vector3, i: number): number
	return i == 1 and v.X or (i == 2 and v.Y or v.Z)
end

-- hissənin dünya oxlarında yarım ölçüsü (fırlanma nəzərə alınır)
local function worldHalf(p: BasePart): Vector3
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = p.CFrame:GetComponents()
	local s = p.Size / 2
	return Vector3.new(
		math.abs(r00) * s.X + math.abs(r01) * s.Y + math.abs(r02) * s.Z,
		math.abs(r10) * s.X + math.abs(r11) * s.Y + math.abs(r12) * s.Z,
		math.abs(r20) * s.X + math.abs(r21) * s.Y + math.abs(r22) * s.Z
	)
end

-- a və b eyni müstəvidə titrəyirsə: tərpədiləcək hissə + üz normalı + o biri hissə
local function zFight(a: BasePart, b: BasePart): (BasePart?, Vector3?, BasePart?)
	local acf = a.CFrame
	local absR = alignedAbs(acf.Rotation:ToObjectSpace(b.CFrame.Rotation))
	if not absR then return nil end
	local hA = a.Size / 2
	-- B-nin qutusu A-nın lokal koordinatlarında
	local cB = acf:PointToObjectSpace(b.Position)
	local s = b.Size / 2
	local hB = Vector3.new(
		absR[1][1] * s.X + absR[1][2] * s.Y + absR[1][3] * s.Z,
		absR[2][1] * s.X + absR[2][2] * s.Y + absR[2][3] * s.Z,
		absR[3][1] * s.X + absR[3][2] * s.Y + absR[3][3] * s.Z
	)
	for k = 1, 3 do
		for _, dir in ipairs({ -1, 1 }) do
			local faceA = dir * comp(hA, k)
			local faceB = comp(cB, k) + dir * comp(hB, k)
			if math.abs(faceA - faceB) <= EPS then
				local normal = acf:VectorToWorldSpace(AXES[k] * dir)
				if normal.Y >= -0.9 then -- alt üz görünmür
					local overlaps, areaA, areaB = true, 1, 1
					for j = 1, 3 do
						if j ~= k then
							local w = math.min(comp(hA, j), comp(cB, j) + comp(hB, j)) - math.max(-comp(hA, j), comp(cB, j) - comp(hB, j))
							if w <= MIN_OVERLAP then overlaps = false end
							areaA *= 2 * comp(hA, j)
							areaB *= 2 * comp(hB, j)
						end
					end
					if overlaps then
						-- kiçik üzlü hissə çəkilir (görünən tərəfə), tərpədilə bilmirsə digəri
						local mover, other = b, a
						if areaA < areaB then mover, other = a, b end
						if not canMove(mover) then mover, other = other, mover end
						if canMove(mover) then return mover, normal, other end
					end
				end
			end
		end
	end
	return nil
end

local CELL = 32
local MAX_CELLS = 64 -- bundan çox xanaya düşən böyük hissələr hamı ilə yoxlanır

local function fixZFighting(): (number, { string })
	local parts: { BasePart } = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if isBlock(d) and visible(d :: BasePart) and not d:IsDescendantOf(workspace.CurrentCamera) then
			table.insert(parts, d :: BasePart)
		end
	end

	-- sadə məkan şəbəkəsi (CanQuery=false hissələr də daxil olsun deyə spatial query istifadə olunmur)
	local grid: { [string]: { number } } = {}
	local big: { number } = {}
	for i, p in ipairs(parts) do
		local h = worldHalf(p) + Vector3.new(0.05, 0.05, 0.05)
		local lo, hi = (p.Position - h) / CELL, (p.Position + h) / CELL
		local x0, y0, z0 = math.floor(lo.X), math.floor(lo.Y), math.floor(lo.Z)
		local x1, y1, z1 = math.floor(hi.X), math.floor(hi.Y), math.floor(hi.Z)
		if (x1 - x0 + 1) * (y1 - y0 + 1) * (z1 - z0 + 1) > MAX_CELLS then
			table.insert(big, i)
		else
			for x = x0, x1 do
				for y = y0, y1 do
					for z = z0, z1 do
						local key = x .. "," .. y .. "," .. z
						local cell = grid[key]
						if not cell then
							cell = {}
							grid[key] = cell
						end
						table.insert(cell, i)
					end
				end
			end
		end
	end

	local checked: { [number]: { [number]: boolean } } = {}
	local moved: { [BasePart]: boolean } = {}
	local log = {}
	local count = 0

	local function try(i: number, j: number)
		if i == j then return end
		if i > j then i, j = j, i end
		local row = checked[i]
		if not row then
			row = {}
			checked[i] = row
		end
		if row[j] then return end
		row[j] = true
		local a, b = parts[i], parts[j]
		if moved[a] or moved[b] or sameLook(a, b) then return end
		local mover, normal, other = zFight(a, b)
		if mover and normal and other then
			mover.CFrame = mover.CFrame + normal * NUDGE
			moved[mover] = true
			count += 1
			if #log < 40 then
				table.insert(log, ("%s  (vs %s)"):format(mover:GetFullName(), other:GetFullName()))
			end
		end
	end

	for _, cell in pairs(grid) do
		for x = 1, #cell do
			for y = x + 1, #cell do
				try(cell[x], cell[y])
			end
		end
	end
	for _, i in ipairs(big) do
		for j = 1, #parts do
			try(i, j)
		end
	end
	return count, log
end

local function smoothSurfaces(): number
	local n = 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") and d.Anchored and not d:IsA("Terrain") then
			local changed = false
			for _, prop in ipairs(SURFACE_PROPS) do
				local ok, v = pcall(function() return (d :: any)[prop] end)
				if ok and OLD_SURFACES[v] then
					(d :: any)[prop] = Enum.SurfaceType.Smooth
					changed = true
				end
			end
			if changed then n += 1 end
		end
	end
	return n
end

return function()
	local zCount, zLog = fixZFighting()
	local sCount = smoothSurfaces()
	print(("[MapCleanup] z-fighting düzəldildi: %d hissə, köhnə səthlər -> Smooth: %d hissə"):format(zCount, sCount))
	for _, line in ipairs(zLog) do
		print("[MapCleanup]   " .. line)
	end
end
