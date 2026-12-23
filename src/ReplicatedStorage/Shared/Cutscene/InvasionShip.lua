-- ModuleScript: ReplicatedStorage/Shared/Cutscene/InvasionShip (client only, local cutscene model)
--   InvasionShip.new(cf) -> ship { model, Update(t, pivot?), SetHatch(0..1), SetBeam(alpha, toY) }  round invasion saucer:
--   grey hull, metal rim with blinking lights, dome + antenna, three landing legs, sliding hatch with a light beam.
-- Everything is anchored, non-collidable and casts no queries.

local M = {}
local V = Vector3.new
local A = CFrame.Angles
local RGB = Color3.fromRGB
local PI = math.pi


local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?): BasePart
	local p = Instance.new(class or "Part") :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function with2(a, b)
	local t = {}
	for k, v in pairs(a or {}) do t[k] = v end
	for k, v in pairs(b or {}) do t[k] = v end
	return t
end

-- cylinder CFrame between two points (cylinder axis = X)
local function rodCF(a: Vector3, b: Vector3): CFrame
	return CFrame.lookAt((a + b) / 2, b) * A(0, PI / 2, 0)
end

---------------------------------------------------------------- spaceship
function M.new(cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "InvasionShip"
	local HULL = RGB(222, 222, 230)
	local BAND = RGB(150, 152, 168)
	local DARK = RGB(70, 72, 86)
	local CYL = { Shape = Enum.PartType.Cylinder }
	local BALL = { Shape = Enum.PartType.Ball }
	local base = CFrame.new()
	local up = A(0, 0, PI / 2) -- cylinder axis -> vertical

	local core = newPart(m, "Hull", V(64, 22, 64), base, HULL, BALL)
	m.PrimaryPart = core
	newPart(m, "Rim", V(5, 67, 67), base * up, BAND, { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Metal })
	newPart(m, "RimTrim", V(1, 68, 68), base * CFrame.new(0, 2.4, 0) * up, RGB(245, 245, 250), CYL)
	newPart(m, "Belly", V(42, 9, 42), base * CFrame.new(0, -7.5, 0), BAND:Lerp(DARK, 0.4), BALL)
	newPart(m, "Dome", V(24, 13, 24), base * CFrame.new(0, 8.5, 0), RGB(206, 206, 220), BALL)
	newPart(m, "DomeRing", V(1.2, 24.5, 24.5), base * CFrame.new(0, 9, 0) * up, BAND, CYL)
	newPart(m, "Antenna", V(6, 0.7, 0.7), base * CFrame.new(0, 17.5, 0) * up, DARK, CYL)
	newPart(m, "AntennaTip", V(1.4, 1.4, 1.4), base * CFrame.new(0, 20.6, 0), RGB(255, 70, 70), { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	-- round purple windows on the upper hull
	for i = 0, 11 do
		local a = i / 12 * PI * 2
		local p = V(math.cos(a) * 27.5, 5.2, math.sin(a) * 27.5)
		newPart(m, "Window", V(3.2, 3.2, 1.4), CFrame.lookAt(p, p * 2), RGB(90, 200, 230), with2(BALL, { Material = Enum.Material.Glass, Reflectance = 0.3 }))
	end
	-- rim lights (blink in Update)
	local lights = {}
	for i = 0, 15 do
		local a = i / 16 * PI * 2
		local p = V(math.cos(a) * 33.4, 0, math.sin(a) * 33.4)
		local l = newPart(m, "RimLight", V(1.6, 1.6, 1.6), CFrame.new(p), i % 2 == 0 and RGB(255, 70, 60) or RGB(255, 220, 90),
			with2(BALL, { Material = Enum.Material.Neon, CastShadow = false }))
		table.insert(lights, l)
	end
	-- landing legs
	for i = 0, 2 do
		local a = i / 3 * PI * 2 + PI / 6
		local dir = V(math.cos(a), 0, math.sin(a))
		local top = dir * 17 + V(0, -6, 0)
		local foot = dir * 25 + V(0, -19, 0)
		newPart(m, "Leg", V((foot - top).Magnitude, 1.6, 1.6), rodCF(top, foot), DARK, with2(CYL, { Material = Enum.Material.Metal }))
		newPart(m, "LegFoot", V(1, 5, 5), CFrame.new(foot) * up, BAND, CYL)
	end
	-- hatch underneath + glow + light beam
	local hatchY = -11.6
	local hatch = newPart(m, "Hatch", V(1, 13, 13), base * CFrame.new(0, hatchY, 0) * up, RGB(46, 46, 58), with2(CYL, { Material = Enum.Material.Metal }))
	local glow = newPart(m, "HatchGlow", V(0.6, 12.4, 12.4), base * CFrame.new(0, hatchY + 0.4, 0) * up, RGB(255, 225, 160),
		with2(CYL, { Material = Enum.Material.Neon, Transparency = 1, CastShadow = false }))
	local beam = newPart(m, "Beam", V(10, 11, 11), base * CFrame.new(0, hatchY - 5, 0) * up, RGB(255, 236, 190),
		with2(CYL, { Material = Enum.Material.Neon, Transparency = 1, CastShadow = false }))
	local hatchLight = Instance.new("SpotLight")
	hatchLight.Face = Enum.NormalId.Left -- cylinder X axis points down after `up`? (-X = down)
	hatchLight.Angle = 70
	hatchLight.Range = 60
	hatchLight.Brightness = 0
	hatchLight.Color = RGB(255, 225, 170)
	hatchLight.Parent = glow
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		end
	end

	-- everything relative to the pivot so Update can move/spin the whole ship
	local rel = {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then rel[p] = p.CFrame end
	end
	local self = { model = m, pivot = cf, hatch = 0, beamA = 0, beamY = nil, spin = 0 }
	local parts, cfs = {}, {}
	local function place()
		table.clear(parts)
		table.clear(cfs)
		local pv = self.pivot * A(0, self.spin, 0)
		for p, r in pairs(rel) do
			if p == hatch then
				-- hatch slides sideways inside the belly as it opens
				r = CFrame.new(self.hatch * 11, 0.2 * self.hatch, 0) * r
			elseif p == beam then
				local len = 10
				if self.beamY then len = math.max(2, (pv * CFrame.new(0, hatchY, 0)).Y - self.beamY) end
				r = CFrame.new(0, hatchY - len / 2, 0) * up
				p.Size = V(len, 11, 11)
			end
			table.insert(parts, p)
			table.insert(cfs, pv * r)
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	function self.SetHatch(a: number)
		self.hatch = a
		glow.Transparency = 1 - a * 0.9
		hatchLight.Brightness = a * 4
	end
	function self.SetBeam(a: number, toY: number?)
		self.beamA = a
		self.beamY = toY
		beam.Transparency = 1 - a * 0.3
	end
	function self.Update(t: number, pivot: CFrame?)
		if pivot then self.pivot = pivot end
		self.spin = t * 0.25
		for i, l in ipairs(lights) do
			l.Transparency = ((math.floor(t * 3) + i) % 3 == 0) and 0.7 or 0
		end
		place()
	end
	m:PivotTo(cf)
	self.Update(0, cf)
	return self
end

return M
