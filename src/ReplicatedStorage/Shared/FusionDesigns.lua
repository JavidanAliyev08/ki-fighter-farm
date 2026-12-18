-- ModuleScript: ReplicatedStorage/Shared/FusionDesigns
-- Fusion fighterlərinin detallı görünüşü: Studio-dakı mesh kitabxanasından (Shared.FighterBuilder.AsterMeshes) iki valideynin
-- hissələri qarışdırılır. FighterBuilder çağırır (GameConfig Looks: yalnız M.List-dəki id-lər); meshlər yoxdursa bloklu model qalır.
-- Kodlar: F<nn>H/T/N/D/Q/X = baş / gövdə / ənsə / detal / çiyin, K<nn>P/U/S/F/A/L/R = çanaq / bud / baldır / çəkmə / qol / sol-sağ bilək.
-- head/torso = F nömrəsi, arms/legs = K nömrəsi ({ sol, sağ } ola bilər), width = çiyin eni, keep = saxlanan Acc_ hissələri
local V = Vector3.new

local M = {}

M.List = {
	-- Gogeta bədəni + qızılı saç
	SuperGogeta = { head = 57, torso = 12, pads = 12, arms = 3, legs = 3, width = 1.04, height = 1.04, keep = { "VestPad", "VestEdge", "VestCollar" } },
	-- Vegito bədəni + qızılı saç, Potara
	SuperVegito = { head = 49, torso = 47, pads = 47, arms = 3, legs = 3, width = 1.02, height = 1.03, keep = { "Potara" } },
	-- Piccolo başı + Nail gövdəsi, qollar yarı-yarı
	PiccoloNail = { head = 62, torso = 6, pads = { 62, 6 }, arms = { 9, 7 }, legs = { 9, 7 }, width = 1, height = 1.08, keep = { "Cape" } },
	-- Yamcha başı + Tien gövdəsi
	Tiencha = { head = 64, torso = 14, pads = { 64, 14 }, arms = { 8, 7 }, legs = { 8, 7 }, width = 1.04, height = 1.02 },
	-- Goku saçı və gi-si + Mr. Satan bığı, kəməri, qırmızı qolu
	Gokule = { head = 23, torso = 57, pads = { 57, 34 }, arms = { 11, 4 }, legs = { 11, 4 }, width = 1.06, height = 1.04, keep = { "Mustache", "Beard", "Belt", "Cape" } },
}

local function side(v, s: number): number
	if type(v) ~= "table" then return v end
	return s < 0 and v[1] or v[2]
end

-- m = scale 1, pivot (0,0,0)-dakı Rig v2 modeli. Uğurludursa yeni başı qaytarır.
function M.Apply(m: Model, id: string, bank: Instance?, tint: (Color3) -> Color3): BasePart?
	local d = M.List[id]
	if not d or not bank then return nil end
	local made, missing = {}, false
	local function piece(code: string, name: string, bone: string, x: number?, optional: boolean?)
		local src = bank:FindFirstChild(code)
		if not src or not src:IsA("MeshPart") then
			missing = missing or not optional
			return nil
		end
		local p = src:Clone()
		p.Name = name
		p:SetAttribute("Bone", bone)
		p.CFrame += V(x or 0, 0, 0)
		p.Color = tint(p.Color)
		table.insert(made, p)
		return p
	end
	local function F(n: number, c: string): string return ("F%02d%s"):format(n, c) end
	local function K(n: number, c: string): string return ("K%02d%s"):format(n, c) end

	local head = piece(F(d.head, "H"), "Head", "Head")
	piece(F(d.head, "N"), "Nape", "Head", 0, true)
	piece(F(d.torso, "T"), "UpperTorso", "Chest")
	piece(F(d.torso, "D"), "MantleDetail", "Chest", 0, true)
	local hips = piece(K(side(d.legs, 1), "P"), "LowerTorso", "Pelvis")
	if hips then hips.Size *= V(math.clamp(d.width, 0.919, 1.112), 1, 1) end
	local hands = {}
	for _, s in ipairs({ -1, 1 }) do
		local n = s > 0 and "R" or "L"
		local leg, arm = 0.525 * s, (0.96 * d.width + 0.41) * s
		local kl, ka, pad = side(d.legs, s), side(d.arms, s), side(d.pads, s)
		piece(K(kl, "U"), "Thigh", "ULeg" .. n, leg)
		piece(K(kl, "S"), "Shin", "LLeg" .. n, leg)
		piece(K(kl, "F"), "Boot", "Foot" .. n, leg)
		piece(K(ka, "A"), "UpperArm", "UArm" .. n, arm)
		piece(F(pad, (s < 0 and bank:FindFirstChild(F(pad, "X"))) and "X" or "Q"), "Pauldron", "UArm" .. n, arm)
		piece(K(ka, n), "Forearm", "LArm" .. n, arm)
		local h = Instance.new("Part") -- görünməz əl nöqtəsi (Actor / effektlər "Hand" axtarır)
		h.Name = "Hand"
		h.Size = V(0.32, 0.32, 0.32)
		h.CFrame = CFrame.new(arm, 2.31, 0)
		h.Transparency = 1
		h.Anchored, h.CanCollide, h.CanTouch, h.CanQuery = true, false, false, false
		h:SetAttribute("Bone", "LArm" .. n)
		table.insert(hands, h)
	end
	if missing or not head then
		for _, p in ipairs(made) do p:Destroy() end
		for _, p in ipairs(hands) do p:Destroy() end
		return nil
	end

	-- köhnə bloklar silinir (silah ayrıca modeldir, seçilmiş aksesuarlar qalır); başdakı effektlər yeni başa keçir
	local old = m:FindFirstChild("Head")
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") and p:GetAttribute("Bone") then
			local keep = false
			for _, k in ipairs(d.keep or {}) do
				keep = keep or p.Name:sub(1, 4 + #k) == "Acc_" .. k
			end
			if not keep and p ~= old then p:Destroy() end
		end
	end
	for _, p in ipairs(made) do p.Parent = m end
	for _, p in ipairs(hands) do p.Parent = m end
	if old then
		for _, c in ipairs(old:GetChildren()) do c.Parent = head end
		old:Destroy()
	end
	m:SetAttribute("LookV", 1) -- FighterLookPatch bloklu model üçündür
	m:SetAttribute("AppearanceId", "Fusion_" .. id)
	m:SetAttribute("DesignHeight", d.height)
	return head
end

return M
