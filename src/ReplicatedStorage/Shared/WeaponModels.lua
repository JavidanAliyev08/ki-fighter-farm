-- ModuleScript: ReplicatedStorage/Shared/WeaponModels
-- Hər silahın 3D modeli (WeaponConfig.List id-ləri). WeaponModels.Build(id) -> Model
--   * Lokal oxlar: tutacaq (grip) mərkəzdə (0,0,0), tiyə / çubuq +Y istiqamətində.
--   * "Handle" = görünməz grip hissəsi (PrimaryPart). Tool-da birbaşa Handle olur (Grip = identity -> silah irəli baxır).
--   * Bütün hissələr anchored, CanCollide/CanTouch/CanQuery = false (Tool-da GameServer weldAll unanchor edir).
local WeaponConfig = require(script.Parent:WaitForChild("WeaponConfig"))

local WeaponModels = {}

local V = Vector3.new
local A = CFrame.Angles
local RGB = Color3.fromRGB
local GOLD = RGB(255, 200, 60)
local DARK = RGB(35, 32, 40)
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon
local WOOD = Enum.Material.Wood
local AXIS_Y = A(0, 0, math.pi / 2) -- Cylinder oxu X -> Y
local AXIS_Z = A(0, math.pi / 2, 0) -- Cylinder oxu X -> Z

local function newModel(id: string)
	local m = Instance.new("Model")
	m.Name = id
	m:SetAttribute("WeaponId", id)
	local h = Instance.new("Part")
	h.Name = "Handle"
	h.Size = V(0.3, 0.3, 0.3)
	h.Transparency = 1
	h.Anchored = true
	h.CanCollide = false
	h.CanTouch = false
	h.CanQuery = false
	h.Massless = true
	h.CFrame = CFrame.new()
	h.Parent = m
	m.PrimaryPart = h

	local function add(name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?)
		local p = Instance.new(class or "Part") :: BasePart
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if props then
			for k, v in pairs(props) do
				(p :: any)[k] = v
			end
		end
		p.Parent = m
		return p
	end
	return m, add
end

-- Y oxu boyunca silindr: y0..y1, diametr d
local function rod(add, name, y0: number, y1: number, d: number, color: Color3, props)
	local p = props or {}
	p.Shape = Enum.PartType.Cylinder
	return add(name, V(y1 - y0, d, d), CFrame.new(0, (y0 + y1) / 2, 0) * AXIS_Y, color, p)
end

-- Y oxunu kəsən halqa / disk (Y-yə perpendikulyar)
local function ring(add, name, y: number, d: number, thick: number, color: Color3, props)
	local p = props or {}
	p.Shape = Enum.PartType.Cylinder
	return add(name, V(thick, d, d), CFrame.new(0, y, 0) * AXIS_Y, color, p)
end

-- +Y istiqamətində iti uc (iki paz = simmetrik üçbucaq). y0 = əsas, t = qalınlıq (X), w = en (Z)
local function tip(add, name, y0: number, t: number, h: number, w: number, color: Color3, props)
	local c = CFrame.new(0, y0 + h / 2, 0)
	add(name .. "A", V(t, h, w / 2), c * CFrame.new(0, 0, -w / 4), color, props, "WedgePart")
	add(name .. "B", V(t, h, w / 2), c * CFrame.new(0, 0, w / 4) * A(0, math.pi, 0), color, props, "WedgePart")
end

local function light(part: BasePart, color: Color3, range: number?, brightness: number?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 8
	l.Brightness = brightness or 1.5
	l.Shadows = false
	l.Parent = part
end

local function particles(part: BasePart, color: Color3, rate: number?, size: number?)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 0.25), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new(0.2, 1)
	pe.Lifetime = NumberRange.new(0.4, 0.8)
	pe.Rate = rate or 10
	pe.Speed = NumberRange.new(0.5, 1.5)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Parent = part
end

local function sparkles(part: BasePart, color: Color3)
	local s = Instance.new("Sparkles")
	s.SparkleColor = color
	s.Parent = part
end

---------------------------------------------------------------- dizaynlar
local Designs = {}

-- Nyoibo: qırmızı uzun çubuq, qızılı uclar
Designs.PowerPole = function(add, w)
	rod(add, "Pole", -2.0, 4.4, 0.3, w.color)
	ring(add, "CapBottom", -1.95, 0.38, 0.45, w.color2, { Material = METAL })
	ring(add, "CapTop", 4.35, 0.38, 0.45, w.color2, { Material = METAL })
end

-- Katana: sarğılı tutacaq, qızılı tsuba, nazik gümüşü tiyə
Designs.YajirobeKatana = function(add, w)
	add("Grip", V(0.26, 1.3, 0.24), CFrame.new(0, 0, 0), w.color2, { Material = Enum.Material.Fabric })
	for i = -2, 2 do
		add("Wrap", V(0.28, 0.08, 0.26), CFrame.new(0, i * 0.24, 0) * A(0, 0, 0.5), RGB(230, 225, 210))
	end
	add("Pommel", V(0.3, 0.16, 0.28), CFrame.new(0, -0.72, 0), GOLD, { Material = METAL })
	ring(add, "Tsuba", 0.72, 0.85, 0.1, GOLD, { Material = METAL })
	add("Habaki", V(0.16, 0.18, 0.34), CFrame.new(0, 0.86, 0), GOLD, { Material = METAL })
	add("Blade", V(0.08, 3.4, 0.3), CFrame.new(0, 2.65, 0), w.color, { Material = METAL, Reflectance = 0.25 })
	add("Edge", V(0.09, 3.4, 0.06), CFrame.new(0, 2.65, -0.16), RGB(245, 248, 255), { Material = METAL, Reflectance = 0.4 })
	tip(add, "Tip", 4.35, 0.08, 0.5, 0.36, w.color, { Material = METAL, Reflectance = 0.25 })
end

-- Gunbai: taxta tutacaq + böyük dəyirmi yelpik, qırmızı emblem
Designs.Gunbai = function(add, w)
	rod(add, "Stick", -0.8, 1.3, 0.22, RGB(120, 80, 45), { Material = WOOD })
	ring(add, "Knob", -0.8, 0.32, 0.18, w.color2)
	local fan = CFrame.new(0, 2.5, 0) * AXIS_Z
	add("FanRim", V(0.14, 3.0, 3.0), fan, DARK, { Shape = Enum.PartType.Cylinder })
	add("Fan", V(0.18, 2.75, 2.75), fan, w.color, { Shape = Enum.PartType.Cylinder })
	add("Emblem", V(0.22, 1.7, 1.7), fan, w.color2, { Shape = Enum.PartType.Cylinder })
	add("EmblemCore", V(0.26, 0.9, 0.9), fan, w.color, { Shape = Enum.PartType.Cylinder })
	add("Neck", V(0.24, 0.5, 0.16), CFrame.new(0, 1.15, 0), DARK)
end

-- Trunks' Sword: bənövşəyi tutacaq, xaç gard, enli düz tiyə
Designs.TrunksSword = function(add, w)
	add("Grip", V(0.3, 1.25, 0.3), CFrame.new(0, 0, 0), w.color2, { Material = Enum.Material.Fabric })
	add("Pommel", V(0.42, 0.42, 0.42), CFrame.new(0, -0.78, 0), RGB(140, 110, 60), { Shape = Enum.PartType.Ball, Material = METAL })
	add("Guard", V(0.4, 0.24, 1.4), CFrame.new(0, 0.74, 0), RGB(140, 110, 60), { Material = METAL })
	add("Blade", V(0.12, 4.0, 0.55), CFrame.new(0, 2.86, 0), w.color, { Material = METAL, Reflectance = 0.3 })
	add("Fuller", V(0.14, 3.1, 0.12), CFrame.new(0, 2.6, 0), w.color:Lerp(DARK, 0.35), { Material = METAL })
	tip(add, "Tip", 4.86, 0.12, 0.7, 0.55, w.color, { Material = METAL, Reflectance = 0.3 })
end

-- Ki Nyoibo: neon mavi enerji çubuğu, qızılı halqalar
Designs.KiNyoibo = function(add, w)
	local pole = rod(add, "Pole", -2.0, 4.5, 0.3, w.color, { Material = NEON })
	for _, y in ipairs({ -1.95, -0.7, 0.7, 2.6, 4.45 }) do
		ring(add, "Ring", y, 0.42, 0.18, w.color2, { Material = METAL })
	end
	light(pole, w.color, 10, 2)
	particles(pole, w.color, 12)
end

-- Dragon Staff: yaşıl çubuq, başında əjdaha başı və narıncı kürə
Designs.DragonStaff = function(add, w)
	rod(add, "Pole", -1.8, 3.7, 0.3, w.color, { Material = WOOD })
	ring(add, "Band", 3.6, 0.42, 0.2, GOLD, { Material = METAL })
	local head = add("Head", V(0.9, 0.9, 0.9), CFrame.new(0, 4.15, 0.05), w.color, { Shape = Enum.PartType.Ball })
	add("Snout", V(0.55, 0.42, 0.75), CFrame.new(0, 4.05, -0.5), w.color)
	add("Jaw", V(0.5, 0.16, 0.6), CFrame.new(0, 3.8, -0.42), w.color:Lerp(DARK, 0.3))
	for _, sx in ipairs({ -1, 1 }) do
		add("Eye", V(0.16, 0.16, 0.16), CFrame.new(0.26 * sx, 4.3, -0.32), RGB(255, 60, 40), { Shape = Enum.PartType.Ball, Material = NEON })
		add("Horn", V(0.14, 0.7, 0.14), CFrame.new(0.28 * sx, 4.65, 0.3) * A(0.6, 0, -0.35 * sx), GOLD, { Material = METAL })
	end
	local orb = add("Orb", V(0.6, 0.6, 0.6), CFrame.new(0, 4.25, -0.98), w.color2, { Shape = Enum.PartType.Ball, Material = NEON })
	light(orb, w.color2, 10, 2)
	light(head, w.color, 6, 1)
end

-- Saiyan Armor Blade: ağ-mavi enli tiyə, Saiyan zireh çiyinlikli gard
Designs.SaiyanArmorBlade = function(add, w)
	add("Grip", V(0.32, 1.2, 0.32), CFrame.new(0, 0, 0), w.color2, { Material = Enum.Material.Fabric })
	add("Pommel", V(0.5, 0.3, 0.5), CFrame.new(0, -0.74, 0), RGB(255, 220, 90), { Material = METAL })
	add("Guard", V(0.5, 0.42, 1.5), CFrame.new(0, 0.8, 0), w.color, { Material = METAL })
	for _, sz in ipairs({ -1, 1 }) do
		add("GuardWing", V(0.46, 0.7, 0.5), CFrame.new(0, 0.95, 0.92 * sz) * A(0.5 * sz, 0, 0), RGB(255, 220, 90), { Material = METAL })
	end
	local blade = add("Blade", V(0.16, 4.3, 0.8), CFrame.new(0, 3.15, 0), w.color, { Material = METAL, Reflectance = 0.3 })
	for _, sz in ipairs({ -1, 1 }) do
		add("EdgeStripe", V(0.18, 4.3, 0.1), CFrame.new(0, 3.15, 0.36 * sz), w.color2, { Material = NEON })
	end
	tip(add, "Tip", 5.3, 0.16, 0.9, 0.8, w.color, { Material = METAL, Reflectance = 0.3 })
	light(blade, w.color2, 10, 1.6)
	particles(blade, w.color2, 8)
end

-- Namek Dragon Staff: açıq yaşıl çubuq, pəncədə bənövşəyi neon kürə
Designs.NamekDragonStaff = function(add, w)
	rod(add, "Pole", -1.9, 3.9, 0.32, w.color)
	for _, y in ipairs({ -1.85, 0.8, 3.6 }) do
		ring(add, "Ring", y, 0.44, 0.2, w.color2, { Material = NEON })
	end
	local orb = add("Orb", V(0.85, 0.85, 0.85), CFrame.new(0, 4.55, 0), w.color2, { Shape = Enum.PartType.Ball, Material = NEON })
	for i = 0, 2 do
		local yaw = i * (2 * math.pi / 3)
		add("Claw", V(0.14, 1.0, 0.14), CFrame.new(0, 3.9, 0) * A(0, yaw, 0) * CFrame.new(0, 0.45, 0.34) * A(0.3, 0, 0), w.color:Lerp(DARK, 0.25))
	end
	light(orb, w.color2, 12, 2.2)
	particles(orb, w.color2, 14, 0.3)
	sparkles(orb, w.color2)
end

-- Super Saiyan Nyoibo: qızılı neon çubuq, alov parıltısı
Designs.SuperSaiyanNyoibo = function(add, w)
	local pole = rod(add, "Pole", -2.2, 4.8, 0.36, w.color, { Material = NEON })
	ring(add, "CapBottom", -2.15, 0.46, 0.5, w.color2, { Material = NEON })
	ring(add, "CapTop", 4.75, 0.46, 0.5, w.color2, { Material = NEON })
	for _, y in ipairs({ -0.75, 0.75 }) do
		ring(add, "Ring", y, 0.46, 0.16, RGB(255, 150, 30), { Material = NEON })
	end
	light(pole, w.color, 14, 2.5)
	particles(pole, w.color, 30, 0.35)
	sparkles(pole, w.color)
end

-- Kaioshin's Sword (Z Sword): nəhəng ağ tiyə, bənövşəyi orta xətt, qızılı gard
Designs.KaioshinSword = function(add, w)
	add("Grip", V(0.34, 1.45, 0.34), CFrame.new(0, 0, 0), w.color2, { Material = Enum.Material.Fabric })
	add("Pommel", V(0.5, 0.5, 0.5), CFrame.new(0, -0.9, 0), GOLD, { Shape = Enum.PartType.Ball, Material = METAL })
	add("Guard", V(0.5, 0.4, 1.9), CFrame.new(0, 0.88, 0), GOLD, { Material = METAL })
	add("GuardGem", V(0.56, 0.3, 0.3), CFrame.new(0, 0.88, 0), w.color2, { Material = NEON })
	local blade = add("Blade", V(0.18, 5.3, 1.05), CFrame.new(0, 3.73, 0), w.color, { Material = METAL, Reflectance = 0.35 })
	add("CenterLine", V(0.2, 4.6, 0.16), CFrame.new(0, 3.5, 0), w.color2, { Material = NEON })
	tip(add, "Tip", 6.38, 0.18, 1.1, 1.05, w.color, { Material = METAL, Reflectance = 0.35 })
	light(blade, w.color2, 14, 2.2)
	particles(blade, w.color2, 18, 0.3)
	sparkles(blade, w.color2)
end

-- Naməlum id üçün sadə qılınc
local function fallback(add, w)
	add("Grip", V(0.3, 1.2, 0.3), CFrame.new(0, 0, 0), DARK)
	add("Guard", V(0.36, 0.22, 1.2), CFrame.new(0, 0.7, 0), GOLD, { Material = METAL })
	add("Blade", V(0.12, 3.6, 0.5), CFrame.new(0, 2.6, 0), w.color or RGB(200, 200, 210), { Material = METAL })
	tip(add, "Tip", 4.4, 0.12, 0.6, 0.5, w.color or RGB(200, 200, 210), { Material = METAL })
end

function WeaponModels.Build(id: string): Model?
	local w = WeaponConfig.Get(id)
	if not w then return nil end
	local m, add = newModel(id)
	local design = Designs[id] or fallback
	local ok, err = pcall(design, add, w)
	if not ok then
		warn("[WeaponModels] " .. tostring(id) .. ": " .. tostring(err))
	end
	return m
end

return WeaponModels
