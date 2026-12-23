-- ModuleScript: ReplicatedStorage/Shared/ClashGrip (yalnız client)
-- Goku Black boğması ("Clash") təbii görünsün: qol oyunçunun boynuna yönəlir, baş barmaq + iki barmaq boğazı dövrəyə alır,
-- oyunçu başını geri atır, əlləri ilə barmaqlardan yapışır, ayaqlarını çırpır. Hər client özü çəkir (server yalnız root-u tutur).
--   ClashGrip.update(bossModel, scale, anchor, dt)  -- hər kadr, Poser.Apply-dan SONRA (BlackGokuBoss.client.lua)
local Players = game:GetService("Players")
local JointPose = require(script.Parent:WaitForChild("JointPose"))

local M = {}
local V = Vector3.new
local A = CFrame.Angles
local LAYER = "clash"
local SKIN = { GokuBlack = Color3.fromRGB(186, 156, 132), GokuBlackRose = Color3.fromRGB(184, 160, 144) }
-- barmaqlar (model ölçüsü 4.2 üçün stud): side = bossun sağı (+1) / solu (-1), y = boyundan hündürlük, r = dövrə radiusu,
-- d = qalınlıq, from / to = dərəcə (0 = boss tərəf, 180 = boynun arxası), rise = ucun qalxması
local FINGERS = {
	{ side = 1, y = 0, r = 1.12, d = 0.64, from = 40, to = 176, rise = 0.12 },
	{ side = 1, y = -0.66, r = 1.72, d = 0.68, from = 40, to = 138, rise = 0.05 },
	{ side = -1, y = -0.12, r = 1.16, d = 0.78, from = 36, to = 144, rise = 0.25 },
}
local SEGMENTS = 4

local st: any = nil

local function build(model: Model)
	local folder = Instance.new("Folder")
	folder.Name = "KFF_ClashGrip"
	local color = SKIN[model.Name] or SKIN.GokuBlack
	local function part(shape: Enum.PartType, size: Vector3): Part
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = folder
		return p
	end
	local fingers = {}
	for i, f in ipairs(FINGERS) do
		local list = { cyl = {}, ball = {} }
		for k = 1, SEGMENTS do
			list.cyl[k] = part(Enum.PartType.Cylinder, V(1, f.d, f.d))
		end
		for k = 1, SEGMENTS + 1 do
			list.ball[k] = part(Enum.PartType.Ball, V(f.d, f.d, f.d))
		end
		fingers[i] = list
	end
	folder.Parent = workspace
	return folder, fingers
end

local function stop()
	if not st then return end
	JointPose.clear(st.char, LAYER)
	st.folder:Destroy()
	st = nil
end

-- oyunçunun pozası: əllər boğazdakı barmaqlarda, baş geridə, ayaqlar çırpınır (sıxıldıqca zəifləyir)
local function victimPose(char: Model, t: number, v: number, w: number)
	local n = math.noise
	local kick = 0.35 + 0.5 * v
	local sp = 5 + 5 * v
	local shake = 0.05 + 0.08 * (1 - v)
	local function set(name: string, cf: CFrame) JointPose.set(char, LAYER, name, cf, true) end
	set("Root", A(0.1 + n(t * 2, 1) * 0.1, n(t * 1.7, 2) * 0.14, n(t * 2.2, 3) * 0.12))
	set("Waist", A(-0.08 + n(t * 3, 4) * 0.12, 0, n(t * 3, 5) * 0.1))
	set("Neck", A((0.42 + n(t * 4, 6) * 0.15) * w, n(t * 3, 7) * 0.25, n(t * 5, 8) * 0.12))
	for _, side in ipairs({ { "Right", 1 }, { "Left", -1 } }) do
		local name, sx = side[1], side[2]
		local ph = sx > 0 and 0 or math.pi
		set(name .. "Shoulder", A(0.78 + n(t * 9, 10 + sx) * shake, 0.15 * sx, -0.28 * sx))
		set(name .. "Elbow", A(1.85 + n(t * 9, 14 + sx) * shake * 2, 0, 0))
		local s = math.sin(t * sp + ph)
		set(name .. "Hip", A(0.15 + s * kick, 0, 0.1 * sx))
		set(name .. "Knee", A(-0.45 - (0.5 + 0.5 * math.sin(t * sp + ph - 0.9)) * kick * 1.2, 0, 0))
	end
end

function M.update(model: Model, scale: number, anchor: BasePart, dt: number)
	local uid = anchor:GetAttribute("ClashTarget")
	local plr = uid and Players:GetPlayerByUserId(uid)
	local char = plr and plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not (root and head) then
		stop()
		return
	end
	if st and (st.char ~= char or st.model ~= model) then stop() end
	if not st then
		local arm, parts = nil, {}
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d:GetAttribute("Bone") == "UArmR" then
				table.insert(parts, d)
				if d:IsA("MeshPart") and (not arm or d.Size.Y > arm.Size.Y) then arm = d end
			end
		end
		if not arm then return end -- klassik (mesh-siz) modeldə köhnə görünüş qalır
		local folder, fingers = build(model)
		-- boyun hündürlüyü poza başlamazdan əvvəl ölçülür: baş geri atılanda əl yerindən oynamasın
		local neckY = root.CFrame:PointToObjectSpace(head.Position).Y - head.Size.Y / 2
		st = { char = char, model = model, arm = arm, parts = parts, folder = folder, fingers = fingers, t0 = os.clock(), neck = math.clamp(neckY, 0.7, 2.6) }
	end

	local t = os.clock()
	local v = math.clamp(anchor:GetAttribute("ClashV") or 0.5, 0, 1) -- 1 = oyunçu qurtulur
	local w = math.clamp((t - st.t0) / 0.22, 0, 1)
	w = w * w * (3 - 2 * w)
	local k = scale / 4.2
	local neck = (root.CFrame * CFrame.new(0, st.neck, 0)).Position
	local f = -root.CFrame.LookVector -- bossdan oyunçuya
	f = V(f.X, 0, f.Z).Unit
	local r = f:Cross(Vector3.yAxis)
	local tremble = V(math.noise(t * 16, 1), math.noise(t * 16, 2), math.noise(t * 16, 3)) * 0.12 * (0.4 + v)

	-- qol: çiyindən boyuna tuşlanır, yumruğun ucu boğazın önünə gəlir
	local arm = st.arm :: BasePart
	local half = arm.Size.Y / 2
	local pivot = (arm.CFrame * CFrame.new(0, half * 0.55, 0)).Position
	local tip = (arm.CFrame * CFrame.new(0, -half, 0)).Position
	local target = neck - f * (0.55 * k) - Vector3.yAxis * (0.85 * k) + tremble
	local from, to = (tip - pivot).Unit, (target - pivot).Unit
	local axis = from:Cross(to)
	local turn = axis.Magnitude > 1e-4 and CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, from:Dot(to)) * w) or CFrame.identity
	local swing = CFrame.new(pivot) * turn * CFrame.new(-pivot)
	local slide = target - swing * tip
	if slide.Magnitude > 2.2 * k then slide = slide.Unit * 2.2 * k end
	local move = CFrame.new(slide * w) * swing
	local cfs = table.create(#st.parts)
	for i, p in ipairs(st.parts) do cfs[i] = move * p.CFrame end

	local all, frames = table.clone(st.parts), cfs
	-- barmaqlar: açıq başlayır, boynun ətrafında bağlanır
	for i, spec in ipairs(FINGERS) do
		local list = st.fingers[i]
		local span = (spec.to - spec.from) * (0.35 + 0.65 * w)
		local rad = (spec.r + 0.5 * (1 - w) - 0.05 * (1 - v)) * k
		local pts = {}
		for j = 0, SEGMENTS do
			local u = j / SEGMENTS
			local a = math.rad(spec.from + span * u)
			pts[j + 1] = neck - f * (math.cos(a) * rad) + r * (spec.side * math.sin(a) * rad)
				+ Vector3.yAxis * ((spec.y + spec.rise * u) * k) + tremble
		end
		for j = 1, SEGMENTS + 1 do
			local d = spec.d * k * (1 - 0.18 * (j - 1) / SEGMENTS)
			local ball = list.ball[j]
			ball.Size = V(d, d, d)
			table.insert(all, ball)
			table.insert(frames, CFrame.new(pts[j]))
			if j <= SEGMENTS then
				local c = list.cyl[j]
				local a0, b0 = pts[j], pts[j + 1]
				c.Size = V((b0 - a0).Magnitude, d * 0.98, d * 0.98)
				table.insert(all, c)
				table.insert(frames, CFrame.lookAt((a0 + b0) / 2, b0) * A(0, math.pi / 2, 0))
			end
		end
	end
	workspace:BulkMoveTo(all, frames, Enum.BulkMoveMode.FireCFrameChanged)
	victimPose(char, t, v, w)
end

M.stop = stop
return M
