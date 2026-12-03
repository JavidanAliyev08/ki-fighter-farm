-- ModuleScript: ReplicatedStorage/Shared/PlotTraining
-- Hər plotdakı Training Yard-ı tapır ("TRAINING" yazılı lövhə + Mat / Dummy adlı hissələr).
-- Find(plot) -> { spots = {CFrame x Slots} (fighterin ayaq nöqtəsi, dummy-yə baxır), center = Vector3, sign = BasePart? } | nil
local TrainingConfig = require(script.Parent:WaitForChild("TrainingConfig"))

local PlotTraining = {}

local SLOTS = TrainingConfig.Slots
local RANGE = 45 -- lövhədən bu məsafədəki hissələr yard-a aiddir
local CLUSTER = 5 -- eyni dummy/mat sayılan XZ məsafəsi
local FRONT = 4.5 -- fighter dummy-dən bu qədər qabaqda durur

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- hissə və ya plot-a qədər əcdadlarından birinin adı pattern-ə uyğundur?
local function nameHas(inst: Instance, plot: Instance, pat: string): boolean
	local cur = inst
	while cur and cur ~= plot do
		if cur.Name:lower():find(pat) then return true end
		cur = cur.Parent
	end
	return false
end

local function findSign(plot: Instance): BasePart?
	for _, d in ipairs(plot:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text:upper():find("TRAINING") then
			local gui = d:FindFirstAncestorWhichIsA("LayerCollector")
			local part = gui and (gui:IsA("SurfaceGui") or gui:IsA("BillboardGui")) and (gui.Adornee or gui.Parent)
			if part and part:IsA("BasePart") then return part end
			local p = d:FindFirstAncestorWhichIsA("BasePart")
			if p then return p end
		end
	end
	return nil
end

-- hissələri XZ üzrə qruplaşdırır -> { pos (mərkəz), bottom, top }
local function cluster(parts: { BasePart }): { any }
	local out = {}
	for _, p in ipairs(parts) do
		local pos = p.Position
		local hit
		for _, c in ipairs(out) do
			if (flat(c.pos) - flat(pos)).Magnitude < CLUSTER then hit = c break end
		end
		local half = p.Size.Y / 2
		if hit then
			hit.n += 1
			hit.sum += pos
			hit.pos = hit.sum / hit.n
			hit.bottom = math.min(hit.bottom, pos.Y - half)
			hit.top = math.max(hit.top, pos.Y + half)
		else
			table.insert(out, { n = 1, sum = pos, pos = pos, bottom = pos.Y - half, top = pos.Y + half })
		end
	end
	return out
end

function PlotTraining.Find(plot: Instance)
	if not plot then return nil end
	local sign = findSign(plot)
	local signPos = sign and sign.Position
	local mats, dummies = {}, {}
	for _, d in ipairs(plot:GetDescendants()) do
		if d:IsA("BasePart") and d ~= sign and d.Name ~= "_TrainingAnchor" then
			local big = d.Size.X > 16 or d.Size.Z > 16
			local near = not signPos or (flat(d.Position) - flat(signPos)).Magnitude < RANGE
			if near and not big then
				if nameHas(d, plot, "dummy") or nameHas(d, plot, "target") then
					table.insert(dummies, d)
				elseif nameHas(d, plot, "mat") and not d.Name:lower():find("material") then
					table.insert(mats, d)
				end
			end
		end
	end
	local dc, mc = cluster(dummies), cluster(mats)
	local points = {} -- { pos (dummy mərkəzi), ground }
	local src = #dc >= 1 and dc or mc
	for _, c in ipairs(src) do
		local ground = c.bottom
		if src == mc then ground = c.top end
		for _, m in ipairs(mc) do
			if (flat(m.pos) - flat(c.pos)).Magnitude < 7 then ground = m.top break end
		end
		table.insert(points, { pos = c.pos, ground = ground })
	end
	if #points == 0 and not sign then return nil end

	local base = plot:FindFirstChild("Base")
	if #points == 0 then
		-- heç nə tapılmadı: lövhənin qabağında bir sıra
		local toward = base and flat(base.Position - signPos) or flat(-sign.CFrame.LookVector)
		toward = toward.Magnitude > 0.1 and toward.Unit or Vector3.new(0, 0, 1)
		local right = Vector3.new(-toward.Z, 0, toward.X)
		for i = 1, SLOTS do
			local p = signPos + toward * 10 + right * ((i - (SLOTS + 1) / 2) * 13)
			table.insert(points, { pos = p, ground = (base and base.Position.Y + base.Size.Y / 2) or (signPos.Y - sign.Size.Y / 2) })
		end
	end

	local center = Vector3.zero
	for _, p in ipairs(points) do center += p.pos end
	center /= #points

	-- "ön" = lövhədən uzaq tərəf; lövhə yoxdursa plot mərkəzinə doğru
	local front
	if signPos then
		front = flat(center - signPos)
	elseif base then
		front = flat(base.Position - center)
	end
	if not front or front.Magnitude < 0.1 then front = Vector3.new(0, 0, 1) end
	front = front.Unit
	local right = Vector3.new(-front.Z, 0, front.X)
	table.sort(points, function(a, b) return a.pos:Dot(right) < b.pos:Dot(right) end)

	local spots = {}
	for i = 1, math.min(SLOTS, #points) do
		local p = points[i]
		local dummy = Vector3.new(p.pos.X, p.ground, p.pos.Z)
		spots[i] = CFrame.lookAt(dummy + front * FRONT, dummy)
	end
	return { spots = spots, center = Vector3.new(center.X, points[1].ground, center.Z), sign = sign }
end

return PlotTraining
