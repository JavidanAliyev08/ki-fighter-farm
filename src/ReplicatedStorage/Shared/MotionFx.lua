-- ModuleScript: ReplicatedStorage/Shared/MotionFx (yalnız client)
-- Oyunçu hərəkətlərinin effektləri: dash izi + kölgələr, havada tullanma, yerə düşmə, addım tozu, əyləc.
-- Öz personajımızda Dash / DoubleJump birbaşa çağırır. Başqa oyunçularda CharacterAnimFX onları sürətdən tanıyır
-- (MotionFx.detect): RemoteEvent yoxdur, personajın sürəti onsuz da replikasiya olunur.
--   MotionFx.dash(char, root, dir) -> stop()
--   MotionFx.airJump(pos) / land(pos, k, floorColor) / step(pos, floorColor, k) / skid(pos, dir, floorColor)
--   MotionFx.detect(d, hspd, vy, airborne, ws, t) -> dashBaşladı, dashBitdi, havadaTullandı   (d = boş cədvəl, vəziyyət)
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local GameAudio = require(script.Parent:WaitForChild("GameAudio"))

local MotionFx = {}

local DASH_COLOR = Color3.fromRGB(120, 230, 255)
local JUMP_COLOR = Color3.fromRGB(120, 230, 255)
local WHITE = Color3.new(1, 1, 1)
local GHOSTS = { 0, 0.07, 0.14 } -- kölgə nüsxələrinin vaxtı (dash-ın başından)
local GHOST_LIFE = 0.35
local V = Vector3.new
local BODY = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

-- personajın həmin andakı pozasında solan kölgə nüsxəsi
local function ghost(char: Model)
	local folder = Instance.new("Folder")
	folder.Name = "KFF_DashGhost"
	for _, name in BODY do
		local src = char:FindFirstChild(name)
		if src and src:IsA("BasePart") and src.Transparency < 1 then
			local p = src:Clone()
			for _, d in p:GetChildren() do
				if not d:IsA("DataModelMesh") then d:Destroy() end
			end
			if p:IsA("MeshPart") then p.TextureID = "" end
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.Neon
			p.Color = DASH_COLOR
			p.Transparency = 0.55
			p.Parent = folder
			TweenService:Create(p, TweenInfo.new(GHOST_LIFE), { Transparency = 1 }):Play()
		end
	end
	folder.Parent = workspace
	Debris:AddItem(folder, GHOST_LIFE + 0.05)
end

-- dash boyu arxada qalan zolaq
local function makeTrail(root: BasePart): () -> ()
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "DashTrail0", "DashTrail1"
	a0.Position, a1.Position = V(0, 1.4, 0), V(0, -1.8, 0)
	local tr = Instance.new("Trail")
	tr.Name = "DashTrail"
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.Color = ColorSequence.new(WHITE, DASH_COLOR)
	tr.Transparency = NumberSequence.new(0.35, 1)
	tr.WidthScale = NumberSequence.new(1, 0.2)
	tr.Lifetime = 0.3
	tr.LightEmission = 1
	tr.FaceCamera = true
	a0.Parent, a1.Parent, tr.Parent = root, root, root
	return function()
		tr.Enabled = false
		for _, o in { a0, a1, tr } do Debris:AddItem(o, 0.35) end
	end
end

function MotionFx.dash(char: Model, root: BasePart, dir: Vector3): () -> ()
	local alive = true
	local endTrail = makeTrail(root)
	GameAudio.sfx("dash", { pos = root.Position, world = true })
	for i, at in GHOSTS do
		if i == 1 or not Vfx.low() then
			task.delay(at, function()
				if alive and char.Parent then ghost(char) end
			end)
		end
	end
	-- çıxış anı: dash istiqamətinə baxan halqa + geriyə zolaqlar
	local pos = root.Position
	if dir.Magnitude > 0.1 then
		Vfx.ring(CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.pi / 2, 0, 0), DASH_COLOR, 4.5, 0.28, 0.45)
		Vfx.burst("streak", pos - dir.Unit, DASH_COLOR, 8)
	end
	return function()
		if not alive then return end
		alive = false
		endTrail()
	end
end

function MotionFx.airJump(pos: Vector3)
	GameAudio.sfx("whoosh", { pos = pos, vol = 0.6, pitch = 1.2, world = true })
	Vfx.groundRing(pos, JUMP_COLOR, 5.5, 0.4, 0.6)
	Vfx.groundRing(pos, WHITE, 3.2, 0.28, 0.3)
	Vfx.burst("spark", pos, JUMP_COLOR, 16, 0.7)
end

-- floorColor = yerin rəngi (toz ona uyğunlaşır)
local DUST = Color3.fromRGB(205, 190, 170)
local function dustColor(c: Color3?): Color3
	return c and DUST:Lerp(c, 0.45) or DUST
end

function MotionFx.land(pos: Vector3, k: number, floorColor: Color3?)
	if k > 0.25 then GameAudio.sfx("land", { pos = pos, vol = 0.5 + k, world = true }) end
	if Vfx.low() and k < 0.4 then return end
	Vfx.burst("dust", pos, dustColor(floorColor), math.floor(6 + 14 * k), 0.8 + 0.5 * k)
	if k > 0.5 then Vfx.groundRing(pos, WHITE, 3 + 7 * k, 0.35, 0.35 * k) end
end

function MotionFx.step(pos: Vector3, floorColor: Color3?, k: number)
	if Vfx.low() then return end
	Vfx.burst("dust", pos, dustColor(floorColor), 2, 0.35 + 0.25 * k)
end

function MotionFx.skid(pos: Vector3, floorColor: Color3?)
	if Vfx.low() then return end
	Vfx.burst("dust", pos, dustColor(floorColor), 7, 0.6)
end

---------------------------------------------------------------- başqa oyunçuların hərəkətini sürətdən tanıma
function MotionFx.detect(d, hspd: number, vy: number, airborne: boolean, ws: number, t: number): (boolean, boolean, boolean)
	local started, ended, jumped = false, false, false
	local th = math.max(75, ws * 1.7) -- adi qaçış heç vaxt bura çatmır
	if d.dashAt then
		if hspd < th * 0.8 or t - d.dashAt > 0.35 then
			d.dashAt = nil
			d.restAt = t
			ended = true
		end
	elseif hspd > th and t - (d.restAt or -1) > 0.2 and hspd - (d.hspd or 0) > 20 then
		d.dashAt = t
		started = true
	end
	if airborne then
		d.airAt = d.airAt or t
		if t - d.airAt > 0.1 and vy > 60 and vy - (d.vy or 0) > 35 then jumped = true end
	else
		d.airAt = nil
	end
	d.vy, d.hspd = vy, hspd
	return started, ended, jumped
end

return MotionFx
