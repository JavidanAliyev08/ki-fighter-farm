-- Build (edit mode, runs when this file changes): removes flickering (z-fighting) on the map.
-- 1) Expansion roads: the plank PassRoad goes just under the sand RingRoad, so the junctions are clean.
-- 2) Everywhere else: when two visible faces of different look lie in the same plane, the smaller (detail) part grows a
--    hair along that axis. Idempotent: the original size / CFrame is kept in attributes and restored first.
-- Not touched: Plots (rebuilt and moved by scripts), faces that look down, balls, meshes.
local SIZE, CF = "MapFixSize", "MapFixCFrame"
local STEP, PASSES = 0.03, 10
local V = Vector3.new

local function rememberSize(p: BasePart)
	if p:GetAttribute(SIZE) == nil then
		p:SetAttribute(SIZE, p.Size)
	end
end

local function rememberCF(p: BasePart)
	if p:GetAttribute(CF) == nil then
		p:SetAttribute(CF, p.CFrame)
	end
end

local function partsToCheck(): { Part }
	local out = {}
	local plots = workspace:FindFirstChild("Plots")
	for i, p in ipairs(workspace:GetDescendants()) do
		if i % 4000 == 0 then task.wait() end
		if p:IsA("Part") and p.Anchored and p.Transparency < 0.9 and p.Shape ~= Enum.PartType.Ball and not (plots and p:IsDescendantOf(plots)) then
			table.insert(out, p)
		end
	end
	return out
end

local function inside(f, q: Vector3): boolean
	local r = q - f.c
	local x, y = r:Dot(f.u) / f.hu, r:Dot(f.v) / f.hv
	if f.round then return x * x + y * y < 0.98 end
	return math.abs(x) < 0.99 and math.abs(y) < 0.99
end

local function look(p: Part): string
	return p.Color:ToHex() .. p.Material.Name
end

local function pass(list: { Part }): number
	local buckets, all = {}, {}
	local lookCache: { [Part]: string } = {}
	for _, p in ipairs(list) do
		lookCache[p] = look(p)
		local cf, s = p.CFrame, p.Size / 2
		local axes
		if p.Shape == Enum.PartType.Block then
			axes = { { "X", cf.RightVector, cf.UpVector, s.Y, cf.LookVector, s.Z }, { "Y", cf.UpVector, cf.RightVector, s.X, cf.LookVector, s.Z }, { "Z", cf.LookVector, cf.RightVector, s.X, cf.UpVector, s.Y } }
		elseif p.Shape == Enum.PartType.Cylinder then
			axes = { { "X", cf.RightVector, cf.UpVector, s.Y, cf.LookVector, s.Z } }
		end
		for _, a in ipairs(axes or {}) do
			for _, sg in ipairs({ 1, -1 }) do
				local n = a[2] * sg
				if n.Y > -0.9 then
					local c = cf.Position + n * (s :: any)[a[1]]
					local f = { p = p, axis = a[1], n = n, c = c, d = n:Dot(c), u = a[3], hu = a[4], v = a[5], hv = a[6], round = p.Shape == Enum.PartType.Cylinder }
					f.key = string.format("%d,%d,%d", math.round(n.X * 50), math.round(n.Y * 50), math.round(n.Z * 50))
					f.slot = math.floor(f.d / 0.05)
					local k = f.key .. "|" .. f.slot
					buckets[k] = buckets[k] or {}
					table.insert(buckets[k], f)
					table.insert(all, f)
				end
			end
		end
	end
	local grow, tick = {}, 0
	local function test(a, b)
		if a.p == b.p or math.abs(a.d - b.d) > 0.012 or lookCache[a.p] == lookCache[b.p] then return end
		if (a.c - b.c).Magnitude > a.hu + a.hv + b.hu + b.hv then return end
		local ra, rb = a.hu * a.hv, b.hu * b.hv
		local small = a
		if math.abs(ra - rb) < 0.01 * math.max(ra, rb) then
			small = lookCache[a.p] < lookCache[b.p] and a or b -- equal sizes (ring segments): always the same colour wins
		elseif rb < ra then
			small = b
		end
		local big = small == a and b or a
		local hits = 0
		for ix = -3, 3 do
			for iy = -3, 3 do
				local q = small.c + small.u * small.hu * ix / 3.2 + small.v * small.hv * iy / 3.2
				if inside(small, q) and inside(big, q) then hits += 1 end
			end
		end
		if 4 * small.hu * small.hv * hits / 49 > 0.04 then
			grow[small.p] = grow[small.p] or {}
			grow[small.p][small.axis] = true
		end
	end
	for _, a in ipairs(all) do
		-- own slot (later faces only) and the next slot, so a pair on a slot border is not missed
		for step = 0, 1 do
			for _, b in ipairs(buckets[a.key .. "|" .. (a.slot + step)] or {}) do
				if step == 1 or b.d > a.d or (b.d == a.d and b ~= a) then
					tick += 1
					if tick % 100000 == 0 then task.wait() end
					test(a, b)
				end
			end
		end
	end
	local n = 0
	for p, axes in pairs(grow) do
		rememberSize(p)
		p.Size += V(axes.X and STEP or 0, axes.Y and STEP or 0, axes.Z and STEP or 0)
		n += 1
	end
	return n
end

return function()
	for _, p in ipairs(workspace:GetDescendants()) do
		if p:IsA("BasePart") then
			if p:GetAttribute(SIZE) ~= nil then
				p.Size = p:GetAttribute(SIZE)
				p:SetAttribute(SIZE, nil)
			end
			if p:GetAttribute(CF) ~= nil then
				p.CFrame = p:GetAttribute(CF)
				p:SetAttribute(CF, nil)
			end
		end
	end
	local exp = workspace:FindFirstChild("Expansion")
	local roads = exp and exp:FindFirstChild("Roads")
	for _, p in ipairs(roads and roads:GetChildren() or {}) do
		if p:IsA("BasePart") and p.Name == "PassRoad" then
			rememberCF(p)
			p.CFrame -= V(0, 0.06, 0)
		end
	end
	local list = partsToCheck()
	local log = {}
	for _ = 1, PASSES do
		local n = pass(list)
		table.insert(log, n)
		if n == 0 then break end
	end
	print("[MapFixes] parts adjusted per pass: " .. table.concat(log, ", "))
end
