-- src-managed: Fighter skeleti (FighterBuilder Rig v2). Hər hissənin "Bone" atributu var.
-- Oynaqlar model lokal fəzasındadır (ayaqlar Y=0, irəli -Z, ScaleTo-dan əvvəlki ölçü).
-- Solve: qollar/gövdə/baş FK (Euler bucaqları), ayaqlar 2-sümüklü IK (ayaq hədəfi = topuq nöqtəsi).
-- FighterIdle.client.lua hər kadr işlədir; UI / alət modelləri üçün StaticPose (döyüş duruşu).
local Rig = {}
Rig.Version = 2

local V = Vector3.new
local ZERO = Vector3.zero

local J = {
	Pelvis = V(0, 2.85, 0),
	Chest = V(0, 3.2, 0),
	Head = V(0, 5.25, 0),
	UArmR = V(1.2, 4.75, 0), LArmR = V(1.33, 3.6, 0),
	UArmL = V(-1.2, 4.75, 0), LArmL = V(-1.33, 3.6, 0),
	ULegR = V(0.52, 2.8, 0), LLegR = V(0.53, 1.8, 0), FootR = V(0.53, 0.65, 0),
	ULegL = V(-0.52, 2.8, 0), LLegL = V(-0.53, 1.8, 0), FootL = V(-0.53, 0.65, 0),
}
Rig.Joints = J

local L1 = (J.ULegR - J.LLegR).Magnitude
local L2 = (J.LLegR - J.FootR).Magnitude

-- Poza sahələri (hamısı Vector3): pel = çanaq yerdəyişməsi, qalanları Euler bucaqları; fR/fL = topuq hədəfi
Rig.Fields = { "pel", "pelR", "chest", "head", "uaR", "laR", "uaL", "laL", "fR", "fL", "frR", "frL" }

function Rig.RestPose()
	return {
		pel = ZERO, pelR = ZERO, chest = ZERO, head = ZERO,
		uaR = ZERO, laR = ZERO, uaL = ZERO, laL = ZERO,
		fR = J.FootR, fL = J.FootL, frR = ZERO, frL = ZERO,
	}
end

-- Döyüş duruşu: sol ayaq/qol önde, dizlər bükük, yumruqlar üz qarşısında
function Rig.GuardPose()
	return {
		pel = V(0, -0.3, 0), pelR = V(0, -0.2, 0),
		chest = V(-0.1, 0.12, 0), head = V(0.08, 0.06, 0),
		uaR = V(0.5, 0, 0.18), laR = V(2.0, 0, -0.25),
		uaL = V(0.95, 0, -0.1), laL = V(1.35, 0, 0.2),
		fR = V(0.78, 0.65, 0.5), fL = V(-0.72, 0.65, -0.45),
		frR = V(0, -0.5, 0), frL = V(0, 0.1, 0),
	}
end

local function rotBetween(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local m = axis.Magnitude
	if m < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / m, math.atan2(m, a:Dot(b)))
end

local function ang(e: Vector3): CFrame
	return CFrame.Angles(e.X, e.Y, e.Z)
end

local function joint(parent: CFrame, j: Vector3, e: Vector3): CFrame
	return parent * CFrame.new(j) * ang(e) * CFrame.new(-j)
end

local function leg(out, pel: CFrame, side: string, target: Vector3, footRot: Vector3, sx: number)
	local hipR, kneeR, footR = J["ULeg" .. side], J["LLeg" .. side], J["Foot" .. side]
	local hip = pel * hipR
	local d = target - hip
	local mag = d.Magnitude
	local dir = mag > 1e-4 and d / mag or V(0, -1, 0)
	local dist = math.clamp(mag, 0.3, L1 + L2 - 0.01)
	local ankle = hip + dir * dist
	-- diz irəli (və bir az çölə) bükülür; ayaq irəli qalxanda diz yuxarı baxır
	local pole = pel:VectorToWorldSpace(V(0.2 * sx, 0.7, -1).Unit)
	local perp = pole - dir * pole:Dot(dir)
	if perp.Magnitude < 1e-4 then
		perp = pel.LookVector
	end
	perp = perp.Unit
	local a = math.acos(math.clamp((L1 * L1 + dist * dist - L2 * L2) / (2 * L1 * dist), -1, 1))
	local knee = hip + (dir * math.cos(a) + perp * math.sin(a)) * L1
	out["ULeg" .. side] = CFrame.new(hip) * rotBetween(kneeR - hipR, knee - hip) * CFrame.new(-hipR)
	out["LLeg" .. side] = CFrame.new(knee) * rotBetween(footR - kneeR, ankle - knee) * CFrame.new(-kneeR)
	out["Foot" .. side] = CFrame.new(ankle) * ang(footRot) * CFrame.new(-footR)
end

-- pose -> { [bone] = CFrame } (model lokal, ölçüsüz)
function Rig.Solve(p, out)
	out = out or {}
	local pel = CFrame.new(p.pel) * joint(CFrame.identity, J.Pelvis, p.pelR)
	out.Pelvis = pel
	local chest = joint(pel, J.Chest, p.chest)
	out.Chest = chest
	out.Head = joint(chest, J.Head, p.head)
	local uaR = joint(chest, J.UArmR, p.uaR)
	out.UArmR = uaR
	out.LArmR = joint(uaR, J.LArmR, p.laR)
	local uaL = joint(chest, J.UArmL, p.uaL)
	out.UArmL = uaL
	out.LArmL = joint(uaL, J.LArmL, p.laL)
	leg(out, pel, "R", p.fR, p.frR, 1)
	leg(out, pel, "L", p.fL, p.frL, -1)
	return out
end

-- Modelin sümüklü hissələrini və onların sükunət vəziyyətini yadda saxlayır (model sükunətdə olmalıdır)
function Rig.AddParts(cap, m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and not cap.known[d] then
			local b = d:GetAttribute("Bone")
			if not b and d.Name:sub(1, 4) == "Halo" then
				b = "Head"
			end
			if b then
				cap.known[d] = true
				table.insert(cap.parts, d)
				table.insert(cap.rels, cap.base:ToObjectSpace(d.CFrame))
				table.insert(cap.bones, b)
			end
		end
	end
end

function Rig.Capture(m: Model)
	if m:GetAttribute("Rig") ~= Rig.Version then
		return nil
	end
	local cap = { base = m:GetPivot(), scale = m:GetScale(), parts = {}, rels = {}, bones = {}, known = {} }
	Rig.AddParts(cap, m)
	return cap
end

-- Silinmiş hissələri siyahıdan çıxarır
function Rig.Prune(cap)
	local parts, rels, bones, known = {}, {}, {}, {}
	for i, p in ipairs(cap.parts) do
		if p.Parent then
			table.insert(parts, p)
			table.insert(rels, cap.rels[i])
			table.insert(bones, cap.bones[i])
			known[p] = true
		end
	end
	cap.parts, cap.rels, cap.bones, cap.known = parts, rels, bones, known
end

-- Sümük CFrame-i (ölçüsüz lokal) -> dünya
function Rig.BoneWorld(cap, cf: CFrame): CFrame
	return cap.base * (cf.Rotation + cf.Position * cap.scale)
end

function Rig.Frames(cap, solved, out)
	out = out or {}
	local cache = {}
	for name, cf in pairs(solved) do
		cache[name] = Rig.BoneWorld(cap, cf)
	end
	for i, b in ipairs(cap.bones) do
		out[i] = (cache[b] or cap.base) * cap.rels[i]
	end
	for i = #cap.bones + 1, #out do
		out[i] = nil
	end
	return out
end

-- Bir dəfəlik poza (ViewportFrame / alət modelləri). Anchored/unanchored fərq etmir.
function Rig.StaticPose(m: Model, pose)
	local cap = Rig.Capture(m)
	if not cap then
		return
	end
	local cfs = Rig.Frames(cap, Rig.Solve(pose or Rig.GuardPose()))
	for i, p in ipairs(cap.parts) do
		p.CFrame = cfs[i]
	end
end

return Rig
