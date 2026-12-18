-- ModuleScript: ReplicatedStorage/Shared/Combat/FoeBuilder (client only)
-- Small training foes for the farm battles, built on the fighter skeleton so Actor can move them.
--   FoeBuilder.Build(family, colorIndex, cframe, big) -> Model   family: "Sprout" "Trooper" "Automaton" "Fiend"
-- 15 to 18 parts each, no lights, no particles. They carry no reward: the server pays Ki by its own clock.
local V = Vector3.new
local A = CFrame.Angles
local RGB = Color3.fromRGB
local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder
local METAL, NEON = Enum.Material.Metal, Enum.Material.Neon

local FoeBuilder = {}

-- body, limbs, accent (eyes), style, size; three colour sets each
FoeBuilder.Families = {
	Sprout = { style = "Beast", scale = 0.74, colors = {
		{ RGB(110, 170, 70), RGB(80, 130, 55), RGB(255, 60, 60) }, { RGB(150, 110, 190), RGB(110, 75, 150), RGB(255, 220, 80) }, { RGB(220, 150, 70), RGB(170, 100, 45), RGB(90, 255, 190) } } },
	Trooper = { style = "Brawler", scale = 0.9, colors = {
		{ RGB(235, 235, 245), RGB(60, 55, 95), RGB(90, 230, 255) }, { RGB(95, 80, 60), RGB(40, 40, 50), RGB(255, 170, 60) }, { RGB(150, 60, 80), RGB(45, 35, 50), RGB(160, 255, 120) } } },
	Automaton = { style = "Powerhouse", scale = 0.98, colors = {
		{ RGB(130, 140, 155), RGB(80, 88, 102), RGB(255, 70, 60) }, { RGB(190, 160, 90), RGB(105, 90, 60), RGB(80, 220, 255) }, { RGB(70, 90, 110), RGB(40, 50, 66), RGB(255, 220, 70) } } },
	Fiend = { style = "Beast", scale = 1.06, colors = {
		{ RGB(120, 35, 55), RGB(60, 20, 35), RGB(255, 210, 70) }, { RGB(60, 50, 110), RGB(32, 26, 62), RGB(255, 90, 220) }, { RGB(40, 85, 85), RGB(22, 46, 50), RGB(255, 120, 60) } } },
}

local function body(m: Model, base: CFrame, c, boxy: boolean)
	local col, dark = c[1], c[2]
	local function p(name: string, bone: string, size: Vector3, cf: CFrame, color: Color3, o: any?): BasePart
		o = o or {}
		local q = Instance.new(o.Class or "Part") :: BasePart
		q.Name = name
		q.Size = size
		q.CFrame = base * cf
		q.Color = color
		q.Material = o.Material or (boxy and METAL or Enum.Material.SmoothPlastic)
		if o.Shape then (q :: Part).Shape = o.Shape end
		q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = true, false, false, false, false
		q.TopSurface, q.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		q:SetAttribute("Bone", bone)
		q.Parent = m
		return q
	end
	for _, s in ipairs({ "R", "L" }) do
		local x = s == "R" and 1 or -1
		p("UArm", "UArm" .. s, V(0.62, 1.25, 0.62), CFrame.new(1.27 * x, 4.15, 0), col)
		p("Hand", "LArm" .. s, V(0.72, 1.7, 0.72), CFrame.new(1.33 * x, 2.75, 0), dark)
		p("ULeg", "ULeg" .. s, V(0.82, 1.15, 0.85), CFrame.new(0.53 * x, 2.3, 0), dark)
		p("LLeg", "LLeg" .. s, V(0.72, 1.2, 0.76), CFrame.new(0.53 * x, 1.2, 0), dark)
		p("Boot", "Foot" .. s, V(0.8, 0.6, 1.25), CFrame.new(0.53 * x, 0.3, -0.12), col)
	end
	return p
end

function FoeBuilder.Build(family: string, colorIndex: number, cf: CFrame, big: boolean?): Model
	local def = FoeBuilder.Families[family] or FoeBuilder.Families.Sprout
	local c = def.colors[(colorIndex - 1) % #def.colors + 1]
	local col, dark, glow = c[1], c[2], c[3]
	local m = Instance.new("Model")
	m.Name = "Foe"
	m.WorldPivot = CFrame.identity
	local p = body(m, CFrame.identity, c, family == "Automaton")
	if family == "Sprout" then
		p("Torso", "Chest", V(1.9, 2.0, 1.6), CFrame.new(0, 4.0, 0), col, { Shape = BALL })
		p("Head", "Head", V(2.1, 2.1, 2.1), CFrame.new(0, 5.95, -0.1), col, { Shape = BALL })
		p("Eye", "Head", V(0.5, 0.26, 0.2), CFrame.new(0.42, 6.05, -1.02) * A(0, 0, 0.5), glow, { Material = NEON })
		p("Eye", "Head", V(0.5, 0.26, 0.2), CFrame.new(-0.42, 6.05, -1.02) * A(0, 0, -0.5), glow, { Material = NEON })
		p("Mouth", "Head", V(0.8, 0.12, 0.15), CFrame.new(0, 5.5, -1.0), dark)
		p("Leaf", "Head", V(0.3, 1.1, 0.5), CFrame.new(0.25, 7.2, 0.1) * A(0, 0, -0.5), dark)
		p("Leaf", "Head", V(0.3, 0.9, 0.5), CFrame.new(-0.3, 7.1, 0.1) * A(0, 0, 0.6), dark)
	elseif family == "Trooper" then
		p("Torso", "Chest", V(2.1, 2.0, 1.2), CFrame.new(0, 4.05, 0), col)
		p("Plate", "Chest", V(1.5, 0.9, 1.35), CFrame.new(0, 4.45, 0), dark)
		p("Pad", "Chest", V(1.1, 0.3, 1.3), CFrame.new(1.35, 5.1, 0) * A(0, 0, -0.3), col)
		p("Pad", "Chest", V(1.1, 0.3, 1.3), CFrame.new(-1.35, 5.1, 0) * A(0, 0, 0.3), col)
		p("Head", "Head", V(1.35, 1.35, 1.35), CFrame.new(0, 5.95, 0), dark, { Shape = BALL })
		p("Helmet", "Head", V(1.5, 1.0, 1.5), CFrame.new(0, 6.4, 0.05), col, { Shape = BALL })
		p("Visor", "Head", V(1.05, 0.3, 0.3), CFrame.new(0, 6.0, -0.62), glow, { Material = NEON })
	elseif family == "Automaton" then
		p("Torso", "Chest", V(2.5, 1.9, 1.6), CFrame.new(0, 4.2, 0), col)
		p("Waist", "Pelvis", V(1.4, 0.7, 1.1), CFrame.new(0, 3.0, 0), dark)
		p("Core", "Chest", V(0.3, 0.9, 0.9), CFrame.new(0, 4.35, -0.75) * A(0, math.pi / 2, 0), glow, { Shape = CYL, Material = NEON })
		p("Shoulder", "Chest", V(1.0, 1.0, 1.0), CFrame.new(1.55, 4.95, 0), dark, { Shape = BALL })
		p("Shoulder", "Chest", V(1.0, 1.0, 1.0), CFrame.new(-1.55, 4.95, 0), dark, { Shape = BALL })
		p("Head", "Head", V(1.2, 1.0, 1.2), CFrame.new(0, 5.75, 0), dark)
		p("Eye", "Head", V(0.2, 0.42, 0.42), CFrame.new(0, 5.8, -0.6) * A(0, math.pi / 2, 0), glow, { Shape = CYL, Material = NEON })
		p("Antenna", "Head", V(0.1, 0.8, 0.1), CFrame.new(0.4, 6.6, 0), col)
	else
		p("Torso", "Chest", V(2.4, 2.0, 1.4), CFrame.new(0, 4.15, 0), col)
		p("Waist", "Pelvis", V(1.5, 0.8, 1.1), CFrame.new(0, 2.95, 0), dark)
		p("Head", "Head", V(1.4, 1.35, 1.4), CFrame.new(0, 5.9, 0), col, { Shape = BALL })
		p("Eye", "Head", V(0.36, 0.14, 0.15), CFrame.new(0.28, 6.0, -0.66) * A(0, 0, 0.35), glow, { Material = NEON })
		p("Eye", "Head", V(0.36, 0.14, 0.15), CFrame.new(-0.28, 6.0, -0.66) * A(0, 0, -0.35), glow, { Material = NEON })
		p("Horn", "Head", V(0.3, 1.3, 0.35), CFrame.new(0.62, 6.75, 0) * A(0, 0, -0.45), dark, { Class = "WedgePart" })
		p("Horn", "Head", V(0.3, 1.3, 0.35), CFrame.new(-0.62, 6.75, 0) * A(0, 0, 0.45), dark, { Class = "WedgePart" })
		p("Tail", "Pelvis", V(0.35, 0.35, 2.2), CFrame.new(0, 2.7, 1.4) * A(0.4, 0, 0), dark)
	end
	m:SetAttribute("Rig", 2)
	m:SetAttribute("KiColor", glow)
	local s = def.scale * (big and 1.4 or 1)
	if s ~= 1 then m:ScaleTo(s) end
	m:PivotTo(cf)
	return m
end

return FoeBuilder
