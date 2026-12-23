-- Hər plotda 2-ci mərtəbə (idempotent: köhnə Floor2 və Pad9..16 silinir).
-- Alt mərtəbənin 1:1 surəti, H stud yuxarıda, damı açıq, simmetrik:
--   Plot.Floor2.Upper  : sol/sağ qanad (yer pad zonalarının üstü) + dojonun üstündən körpü,
--                        məhəccərlər, sütunlar, pad dekorunun surəti (PadDecor), "Lift2" (aşağı enmə)
--   Plot.Floor2.Lift1  : dojonun eyvanında lift (2-ci mərtəbəni açma / yuxarı qalxma), həmişə görünür
--   Plot.Pads.Pad9..16 : Pad1..8-in surəti, düz onların üstündə (GameServer getPad "Pad"..slot ilə tapır)
-- Görünüşü GameServer idarə edir (data.Floor2): FloorT / FloorC / FloorQ atributları = orijinal
-- Transparency / CanCollide / CanQuery; "FloorGui" atributlu GUI-lərin Enabled-i dəyişir.
-- Lokal koordinatlar Plot.Base-ə görə (giriş -Z, dojo +Z: X -20..20, Z 33..45, dam ~Y 17.5).
local H = 28           -- 2-ci mərtəbənin Base üstündən hündürlüyü
local FLOOR_SLOTS = 8
local DECOR_PAD = 5     -- pad kənarından bu qədər məsafədəki dekor (çərçivə, dirəklər) də köçürülür
local DECOR_UP = 9      -- dekorun Base üstündən maksimal hündürlüyü
local MARGIN = 3        -- qanadın pad+dekor zonasından kənara çıxması
local RAIL_H = 3

local FLOOR = Color3.fromRGB(110, 78, 52)
local GLASS = Color3.fromRGB(150, 190, 235)
local BEAM = Color3.fromRGB(35, 28, 28)
local NEON = Color3.fromRGB(255, 170, 40)
local LANTERN = Color3.fromRGB(120, 235, 255)
local LIFT = Color3.fromRGB(80, 230, 255)
local UNDER_LIGHT = Color3.fromRGB(255, 225, 170)
local LAMP_STEP = 24    -- tavan lampaları arası məsafə (optimallaşdırılmış: artıq PointLight yükü olmadan bərabər işıq)

local function mark(p: BasePart)
	p:SetAttribute("FloorT", p.Transparency)
	p:SetAttribute("FloorC", p.CanCollide)
	p:SetAttribute("FloorQ", p.CanQuery)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material, transparency: number?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function liftPart(parent: Instance, name: string, cf: CFrame, action: string)
	local p = part(parent, name, Vector3.new(0.4, 7, 7), cf * CFrame.Angles(0, 0, math.rad(90)), LIFT, Enum.Material.Neon, 0.25)
	p.Shape = Enum.PartType.Cylinder
	p.CanCollide = false
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "LiftPrompt"
	pp.ActionText = action
	pp.ObjectText = "2nd Floor"
	pp.HoldDuration = 0.3
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.Parent = p
	local bb = Instance.new("BillboardGui")
	bb.Name = "LiftSign"
	bb.Size = UDim2.fromOffset(220, 60)
	bb.StudsOffset = Vector3.new(0, 4, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 80
	bb.Parent = p
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Text = action == "Go Down" and "⬇ 1ST FLOOR" or "⬆ 2ND FLOOR"
	t.Parent = bb
	return p
end

-- klonu 2-ci mərtəbəyə hazırla: skriptləri/promptları sil, GUI-ləri işarələ, hissələri mark et
local function prepClone(c: Instance)
	local list = c:GetDescendants()
	table.insert(list, c)
	for _, d in ipairs(list) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
			d:Destroy()
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			d:SetAttribute("FloorGui", true)
		elseif d:IsA("Light") then
			d:SetAttribute("FloorLight", true)
		elseif d:IsA("BasePart") then
			mark(d)
		end
	end
end

local function buildPlot(plot: Model)
	local base = plot:FindFirstChild("Base") :: BasePart?
	local pads = plot:FindFirstChild("Pads")
	if not base or not pads then return end

	local old = plot:FindFirstChild("Floor2")
	if old then old:Destroy() end
	for i = FLOOR_SLOTS + 1, FLOOR_SLOTS * 2 do
		local p = pads:FindFirstChild("Pad" .. i)
		if p then p:Destroy() end
	end
	local lockCovers = {} -- runtime LockCover-lar klonlanmasın

	local bcf = base.CFrame
	local function at(x: number, y: number, z: number): CFrame
		return bcf * CFrame.new(x, y, z)
	end
	local up = bcf.UpVector * H
	local groundY = base.Size.Y / 2 -- Base üstü (lokal Y=2)
	local floorTop = groundY + H

	local model = Instance.new("Model")
	model.Name = "Floor2"
	local upper = Instance.new("Model")
	upper.Name = "Upper"
	upper.Parent = model
	local decor = Instance.new("Folder")
	decor.Name = "PadDecor"
	decor.Parent = upper
	local function mk(name: string, size: Vector3, cf: CFrame, color: Color3, material, transparency: number?, collide: boolean?)
		local p = part(upper, name, size, cf, color, material, transparency)
		if collide == false then p.CanCollide = false end
		mark(p)
		return p
	end

	-- 1) Pad1..8 -> Pad9..16 düz üstündə; zonaları topla
	local zones = {}
	local bounds = { [-1] = nil, [1] = nil } -- qanad sərhədləri (sol/sağ)
	for i = 1, FLOOR_SLOTS do
		local pad = pads:FindFirstChild("Pad" .. i) :: BasePart?
		if pad then
			local lp = bcf:PointToObjectSpace(pad.Position)
			local hx = pad.Size.X / 2 + DECOR_PAD
			local hz = pad.Size.Z / 2 + DECOR_PAD
			table.insert(zones, { x = lp.X, z = lp.Z, hx = hx, hz = hz, pad = pad })
			local s = lp.X < 0 and -1 or 1
			local b = bounds[s] or { minX = math.huge, maxX = -math.huge, minZ = math.huge, maxZ = -math.huge }
			b.minX = math.min(b.minX, lp.X - hx); b.maxX = math.max(b.maxX, lp.X + hx)
			b.minZ = math.min(b.minZ, lp.Z - hz); b.maxZ = math.max(b.maxZ, lp.Z + hz)
			bounds[s] = b

			local n = i + FLOOR_SLOTS
			local c = pad:Clone()
			local lc = c:FindFirstChild("LockCover")
			if lc then lc:Destroy() end
			for _, name in ipairs({ "Fighter", "Egg" }) do
				local f = c:FindFirstChild(name)
				if f then f:Destroy() end
			end
			c.Name = "Pad" .. n
			c:SetAttribute("Slot", n)
			c:PivotTo(pad:GetPivot() + up)
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("TextLabel") and d.Text == tostring(i) then d.Text = tostring(n) end
			end
			prepClone(c)
			c.Parent = pads
			local cover = pad:FindFirstChild("LockCover")
			if cover then lockCovers[cover] = true end
		end
	end
	if not bounds[-1] or not bounds[1] then
		warn("[SecondFloor] " .. plot.Name .. ": Pad1..8 tapılmadı")
		return
	end

	-- 2) pad ətrafındakı dekor (çərçivə, dirəklər, fənərlər) -> yuxarı surət
	local function inZone(p: BasePart): boolean
		local lp = bcf:PointToObjectSpace(p.Position)
		if lp.Y < groundY - 1 or lp.Y > groundY + DECOR_UP then return false end
		if math.max(p.Size.X, p.Size.Z) > 16 then return false end
		for _, zn in ipairs(zones) do
			if math.abs(lp.X - zn.x) <= zn.hx and math.abs(lp.Z - zn.z) <= zn.hz then return true end
		end
		return false
	end
	local SKIP_DECOR = { FighterStand = true, Conveyor = true, Collector = true, Floor2 = true }
	local function inSkipped(inst: Instance): boolean
		local cur = inst
		while cur and cur ~= plot do
			if SKIP_DECOR[cur.Name] then return true end
			cur = cur.Parent
		end
		return false
	end
	local copied = {}
	for _, d in ipairs(plot:GetDescendants()) do
		if d:IsA("BasePart") and d ~= base and not d:IsDescendantOf(pads) and not lockCovers[d] and not inSkipped(d)
			and not (d.Parent and d.Parent:IsA("Model") and d.Parent:FindFirstChildOfClass("Humanoid")) then
			-- bütöv model (məs. fənər dirəyi) varsa onu bir dəfə köçür
			local root: Instance = d
			local m = d.Parent
			if m and m:IsA("Model") and m.Parent ~= plot and m ~= plot then
				local ext = (m :: Model):GetExtentsSize()
				if math.max(ext.X, ext.Z) <= 16 then root = m end
			end
			if not copied[root] and inZone(d) then
				copied[root] = true
				local c = root:Clone()
				if not c then
					-- Archivable = false
				elseif c:IsA("BasePart") then
					c.CFrame = (root :: BasePart).CFrame + up
				elseif c:IsA("Model") then
					c:PivotTo((root :: Model):GetPivot() + up)
				end
				if c then
					prepClone(c)
					c.Parent = decor
				end
			end
		end
	end

	-- 3) qanadlar (yer pad zonalarının üstü) + dojonun üstündən körpü
	local L, R = bounds[-1], bounds[1]
	-- simmetrik: hər iki qanad eyni ölçüdə (ən geniş tərəfə görə)
	local outer = math.max(-L.minX, R.maxX) + MARGIN
	local inner = math.min(-L.maxX, R.minX) - MARGIN
	inner = math.max(inner, 7) -- mərkəz yol (X -6..6) açıq qalsın
	local zMin = math.min(L.minZ, R.minZ) - MARGIN
	local zMax = math.max(L.maxZ, R.maxZ) + MARGIN
	local bridgeZ0 = zMax
	local BRIDGE_Z1 = math.max(base.Size.Z / 2, zMax + 10) -- körpü: pad zonasından plotun arxa kənarına (dojonun üstü)
	local wingD = zMax - zMin
	local wingW = outer - inner
	local wingZ = (zMin + zMax) / 2

	for _, s in ipairs({ -1, 1 }) do
		local tag = s < 0 and "L" or "R"
		local cx = s * (inner + outer) / 2
		mk("Floor" .. tag, Vector3.new(wingW, 1, wingD), at(cx, floorTop - 0.5, wingZ), FLOOR, Enum.Material.WoodPlanks)
		mk("Trim" .. tag, Vector3.new(wingW + 0.6, 0.6, wingD + 0.6), at(cx, floorTop - 1.2, wingZ), BEAM, Enum.Material.Wood)
	end
	-- 1-ci mərtəbə işıqları: döşəmənin altında SurfaceLight + tavan lampaları (yalnız 2-ci mərtəbə açıq olanda)
	local function light(cls: string, parent: Instance, range: number, brightness: number)
		local l = Instance.new(cls) :: any
		l.Color = UNDER_LIGHT
		l.Range = range
		l.Brightness = brightness
		l.Shadows = false
		if cls == "SurfaceLight" then
			l.Face = Enum.NormalId.Bottom
			l.Angle = 150
		end
		l:SetAttribute("FloorLight", true)
		l.Parent = parent
		return l
	end
	local function ceilingLamps(cx: number, cz: number, w: number, d: number)
		local nx = math.max(1, math.floor(w / LAMP_STEP + 0.5))
		local nz = math.max(1, math.floor(d / LAMP_STEP + 0.5))
		for ix = 1, nx do
			for iz = 1, nz do
				local x = cx - w / 2 + w * (ix - 0.5) / nx
				local z = cz - d / 2 + d * (iz - 0.5) / nz
				local lamp = mk("CeilingLamp", Vector3.new(2.4, 0.3, 2.4), at(x, floorTop - 1.65, z), UNDER_LIGHT, Enum.Material.Neon, 0, false)
				lamp.CanQuery = false
				lamp:SetAttribute("FloorQ", false)
				lamp:SetAttribute("NoFlicker", true)
				local pl = light("PointLight", lamp, 22, 1.8)
				if pl then pl:SetAttribute("NoFlicker", true) end
			end
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		local cx = s * (inner + outer) / 2
		local trim = upper:FindFirstChild(s < 0 and "TrimL" or "TrimR")
		if trim then light("SurfaceLight", trim, H + 8, 1.3) end
		ceilingLamps(cx, wingZ, wingW, wingD)
	end

	local bridgeD = BRIDGE_Z1 - bridgeZ0
	mk("FloorBridge", Vector3.new(outer * 2, 1, bridgeD), at(0, floorTop - 0.5, (bridgeZ0 + BRIDGE_Z1) / 2), FLOOR, Enum.Material.WoodPlanks)
	mk("TrimBridge", Vector3.new(outer * 2 + 0.6, 0.6, bridgeD + 0.6), at(0, floorTop - 1.2, (bridgeZ0 + BRIDGE_Z1) / 2), BEAM, Enum.Material.Wood)

	-- 4) məhəccərlər: şüşə panel + neon üst zolaq
	local function rail(name: string, x0: number, z0: number, x1: number, z1: number)
		local len = math.max(math.abs(x1 - x0), math.abs(z1 - z0))
		local alongX = math.abs(x1 - x0) >= math.abs(z1 - z0)
		local size = alongX and Vector3.new(len, RAIL_H, 0.4) or Vector3.new(0.4, RAIL_H, len)
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		mk(name, size, at(cx, floorTop + RAIL_H / 2, cz), GLASS, Enum.Material.Glass, 0.55)
		local capSize = alongX and Vector3.new(len, 0.35, 0.7) or Vector3.new(0.7, 0.35, len)
		mk(name .. "Cap", capSize, at(cx, floorTop + RAIL_H + 0.17, cz), NEON, Enum.Material.Neon, 0, false)
	end
	for _, s in ipairs({ -1, 1 }) do
		local tag = s < 0 and "L" or "R"
		local xo, xi = s * outer, s * inner
		local e = 0.2 * s
		rail("RailOut" .. tag, xo - e, zMin, xo - e, BRIDGE_Z1)      -- dış kənar (körpü daxil)
		rail("RailFront" .. tag, xi, zMin + 0.2, xo, zMin + 0.2)      -- ön (giriş tərəfi)
		rail("RailIn" .. tag, xi + e, zMin, xi + e, bridgeZ0)        -- mərkəz yola baxan iç kənar
	end
	rail("RailBack", -outer, BRIDGE_Z1 - 0.2, outer, BRIDGE_Z1 - 0.2)
	rail("RailBridge", -inner, bridgeZ0 + 0.2, inner, bridgeZ0 + 0.2) -- körpünün mərkəz yola baxan kənarı

	-- 5) sütunlar (yerdən döşəməyə) + üstlərində fənər
	local pillarH = floorTop - 1.5 - groundY
	local posts = {}
	for _, s in ipairs({ -1, 1 }) do
		for _, z in ipairs({ zMin + 1, wingZ, zMax - 1 }) do
			table.insert(posts, { s * (outer - 1), z })
		end
		table.insert(posts, { s * (inner + 1), zMin + 1 })
		table.insert(posts, { s * (inner + 1), zMax - 1 })
		table.insert(posts, { s * (outer - 1), BRIDGE_Z1 - 1 })
	end
	for _, p in ipairs(posts) do
		local x, z = p[1], p[2]
		-- yer pad zonasına düşən sütunları buraxma
		local blocked = false
		for _, zn in ipairs(zones) do
			if math.abs(x - zn.x) <= zn.hx - DECOR_PAD + 1 and math.abs(z - zn.z) <= zn.hz - DECOR_PAD + 1 then blocked = true end
		end
		if not blocked then
			mk("Pillar", Vector3.new(1.6, pillarH, 1.6), at(x, groundY + pillarH / 2, z), BEAM, Enum.Material.Wood)
		end
		local post = mk("RailPost", Vector3.new(0.8, RAIL_H + 1.2, 0.8), at(x, floorTop + (RAIL_H + 1.2) / 2, z), BEAM, Enum.Material.Wood)
		post.CanCollide = false
		post:SetAttribute("FloorC", false)
		local lamp = mk("Lamp", Vector3.new(1, 1, 1), at(x, floorTop + RAIL_H + 1.7, z), LANTERN, Enum.Material.Neon, 0, false)
		lamp.Shape = Enum.PartType.Ball
		local light = Instance.new("PointLight")
		light.Color = LANTERN
		light.Range = 12
		light.Brightness = 1
		light:SetAttribute("FloorLight", true)
		light.Parent = lamp
	end

	-- 6) lift: aşağıda dojonun eyvanında, yuxarıda körpünün ortasında
	-- Lift1: DojoFloor-un ön kənarında (yoxdursa körpünün altında, mərkəz yolda)
	local l1x, l1y, l1z = 0, groundY + 0.25, (bridgeZ0 + BRIDGE_Z1) / 2
	local dojo = plot:FindFirstChild("DojoFloor", true) :: BasePart?
	if dojo and dojo:IsA("BasePart") then
		local lp = bcf:PointToObjectSpace(dojo.Position)
		local dcf = dojo.CFrame
		local function ext(dir: Vector3): number
			return math.abs(dir:Dot(dcf.RightVector)) * dojo.Size.X / 2
				+ math.abs(dir:Dot(dcf.UpVector)) * dojo.Size.Y / 2
				+ math.abs(dir:Dot(dcf.LookVector)) * dojo.Size.Z / 2
		end
		l1x = lp.X
		l1y = lp.Y + ext(bcf.UpVector) + 0.25
		l1z = lp.Z - ext(bcf.LookVector) + 3.5
	end
	local lift1 = liftPart(model, "Lift1", at(l1x, l1y, l1z), "Go Up")
	lift1:SetAttribute("LiftTo", "Up")
	local lift2 = liftPart(upper, "Lift2", at(0, floorTop + 0.25, (bridgeZ0 + BRIDGE_Z1) / 2), "Go Down")
	lift2:SetAttribute("LiftTo", "Down")
	mark(lift2)
	lift2.LiftSign:SetAttribute("FloorGui", true)

	model.Parent = plot
end

return function()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		warn("[SecondFloor] workspace.Plots tapılmadı")
		return
	end
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:IsA("Model") then buildPlot(plot) end
	end
	print("[SecondFloor] 2-ci mərtəbə quruldu (alt mərtəbənin surəti, Pad9..16)")
end
