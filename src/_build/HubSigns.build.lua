-- Hub signposts + glowing direction paths + floating location signs.
-- Builds workspace.HubSigns (idempotent). Destinations are looked up by path; missing ones are skipped.
-- Signpost stands at the Plaza (TeleportPoints.Plaza or PLAZA_FALLBACK); each board points at its destination.
return function()
	local old = workspace:FindFirstChild("HubSigns")
	if old then old:Destroy() end

	local RGB = Color3.fromRGB
	local V = Vector3.new
	local PLAZA_FALLBACK = V(0, 0, 116)

	local root = Instance.new("Model")
	root.Name = "HubSigns"

	local function find(path: { string }): Instance?
		local cur: Instance? = workspace
		for _, n in ipairs(path) do cur = cur and cur:FindFirstChild(n) end
		return cur
	end
	local function posOf(inst: Instance?): Vector3?
		if not inst then return nil end
		if inst:IsA("BasePart") then return inst.Position end
		if inst:IsA("Model") then return inst:GetPivot().Position end
		if inst:IsA("Folder") then
			local m = inst:FindFirstChildWhichIsA("BasePart", true)
			return m and m.Position or nil
		end
		return nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local function ground(x: number, z: number, fromY: number): number?
		local exclude: { Instance } = { root }
		for _ = 1, 20 do
			params.FilterDescendantsInstances = exclude
			local hit = workspace:Raycast(V(x, fromY + 60, z), V(0, -160, 0), params)
			if not hit then return nil end
			local inst = hit.Instance
			if inst:IsA("Terrain") or (inst.CanCollide and inst.Transparency < 0.9) then
				return hit.Position.Y
			end
			table.insert(exclude, inst)
		end
		return nil
	end

	local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?, class: string?)
		local p = Instance.new(class or "Part") :: BasePart
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in pairs(props or {}) do (p :: any)[k] = v end
		p.Parent = parent
		return p
	end

	-- name, icon, path, colour, floating sign height (0 = none: those places already have a Title billboard)
	local DEST = {
		{ "Infinity Tower", "🥋", { "InfinityTower", "TeleportPoint" }, RGB(255, 90, 90), 0 },
		{ "Weapon Shop", "⚔️", { "WeaponShop" }, RGB(255, 140, 70), 0 },
		{ "Trait Shop", "🔮", { "TraitShop" }, RGB(190, 110, 255), 0 },
		{ "King Kai", "⚡", { "KingKai" }, RGB(120, 200, 255), 0 },
		{ "Training Yard", "💪", { "Expansion", "TrainingDojo" }, RGB(110, 220, 120), 18 },
		{ "Sell Shrine", "💰", { "SellShop" }, RGB(90, 230, 110), 0 },
		{ "Broly Arena", "💚", { "LegendaryArena" }, RGB(80, 255, 120), 40 },
		{ "Black Goku Altar", "🌹", { "BlackGokuArena" }, RGB(255, 100, 190), 40 },
		{ "Aura Shop", "🌀", { "AuraShop" }, RGB(120, 240, 255), 0 },
		{ "Rankings", "🏆", { "RankingsShop" }, RGB(255, 215, 90), 0 },
	}

	local plazaInst = find({ "TeleportPoints", "Plaza" })
	local plaza = posOf(plazaInst) or PLAZA_FALLBACK
	local SIDE = V(-16, 0, -6) -- open grass left of the market gate
	local gy = ground(plaza.X + SIDE.X, plaza.Z + SIDE.Z, plaza.Y) or plaza.Y
	-- signpost sits a little to the side of the plaza teleport point
	local base = V(plaza.X + SIDE.X, gy, plaza.Z + SIDE.Z)

	local WOOD = RGB(110, 72, 46)
	local DARKWOOD = RGB(70, 44, 30)
	local post = Instance.new("Model")
	post.Name = "Signpost"
	post.Parent = root
	part(post, "Base", V(4.2, 0.8, 4.2), CFrame.new(base + V(0, 0.4, 0)), RGB(120, 120, 130), { Material = Enum.Material.Slate })
	part(post, "Pole", V(1.2, 19.2, 1.2), CFrame.new(base + V(0, 10.4, 0)), WOOD, { Material = Enum.Material.Wood })
	local orb = part(post, "TopOrb", V(2.6, 2.6, 2.6), CFrame.new(base + V(0, 21, 0)), RGB(255, 150, 40), { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	local l = Instance.new("PointLight"); l.Color = orb.Color; l.Range = 18; l.Brightness = 1.4; l.Parent = orb
	-- 4 star dots on the orb like a dragon ball
	for i = 1, 4 do
		part(post, "Star", V(0.25, 0.25, 0.25), CFrame.new(base + V(math.cos(i * 1.57) * 0.5, 21.1 + math.sin(i * 1.57) * 0.45, -1.28)), RGB(200, 30, 30), { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
	end

	local boardY = 18.6
	local boards = 0
	for _, d in ipairs(DEST) do
		local name, icon, path, col, h = d[1], d[2], d[3], d[4], d[5]
		local inst = find(path)
		local p = posOf(inst)
		if p and (p - base).Magnitude > 20 then
			local flat = V(p.X - base.X, 0, p.Z - base.Z)
			local dir = flat.Unit
			local dist = flat.Magnitude
			-- board on the pole, pointing at the destination (arrow tip on the far end)
			local look = CFrame.lookAt(base, base + dir) -- -Z points to destination
			local yaw = look - look.Position
			local bcf = CFrame.new(base + V(0, boardY - boards * 1.75, 0)) * yaw * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(4.1, 0, 0)
			local board = part(post, "Board_" .. name, V(7, 1.5, 0.3), bcf, WOOD, { Material = Enum.Material.Wood })
			part(post, "Tip", V(0.9, 0.9, 0.3), bcf * CFrame.new(3.5, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), WOOD, { Material = Enum.Material.Wood })
			part(post, "Stripe", V(7.14, 0.18, 0.36), bcf * CFrame.new(0, -0.62, 0), col, { Material = Enum.Material.Neon })
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local sg = Instance.new("SurfaceGui")
				sg.Face = face
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 40
				sg.LightInfluence = 0.4
				sg.Parent = board
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Size = UDim2.fromScale(1, 1)
				t.Font = Enum.Font.FredokaOne
				t.TextScaled = true
				t.TextColor3 = Color3.new(1, 1, 1)
				t.Text = string.format("%s %s  %dm", icon, name, math.floor(dist / 3.57))
				t.Parent = sg
				local s = Instance.new("UIStroke"); s.Thickness = 2; s.Color = DARKWOOD; s.Parent = t
				local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0.04, 0); pad.PaddingRight = UDim.new(0.12, 0); pad.Parent = t
			end
			boards += 1

			-- glowing dashed path from the plaza toward the destination (only over flat ground near plaza level)
			if not d.skipPath then
				local trail = Instance.new("Folder")
				trail.Name = "Path_" .. name
				trail.Parent = root
				local maxLen = math.min(dist - 10, 140)
				local step = 7
				local s = 12
				while s < maxLen do
					local q = base + dir * s
					local y0 = ground(q.X, q.Z, base.Y)
					local qA = q - dir * 1.5
					local qB = q + dir * 1.5
					local yA = ground(qA.X, qA.Z, base.Y) or y0
					local yB = ground(qB.X, qB.Z, base.Y) or y0
					local y = (y0 and yA and yB) and math.max(y0, yA, yB) or y0
					if y and math.abs(y - base.Y) < 6 then
						if yA and yB and math.abs(yA - yB) > 1.0 and y0 then
							part(trail, "Dash", V(0.9, 0.1, 3.2), CFrame.new(q.X, y0 + 0.16, q.Z) * yaw, col,
								{ Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
						else
							local pA = V(qA.X, (yA or y) + 0.16, qA.Z)
							local pB = V(qB.X, (yB or y) + 0.16, qB.Z)
							local mid = (pA + pB) * 0.5
							local midY = math.max(mid.Y, y + 0.16)
							local cf = CFrame.lookAt(V(mid.X, midY, mid.Z), V(pB.X, midY + (pB.Y - pA.Y) * 0.5, pB.Z))
							part(trail, "Dash", V(0.9, 0.1, 3.2), cf, col,
								{ Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
						end
					end
					s += step
				end
			end

			-- floating location sign above the destination
			if h > 0 then
				local holder = part(root, "Sign_" .. name, V(1, 1, 1), CFrame.new(p + V(0, h, 0)), col,
					{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
				local bb = Instance.new("BillboardGui")
				bb.Size = UDim2.new(18, 0, 4.5, 0) -- studs, scales with distance like a world sign
				bb.LightInfluence = 0
				bb.MaxDistance = 700
				bb.Parent = holder
				local bg = Instance.new("Frame")
				bg.Size = UDim2.fromScale(1, 1)
				bg.BackgroundColor3 = RGB(28, 22, 46)
				bg.BackgroundTransparency = 0.15
				bg.Parent = bb
				Instance.new("UICorner", bg).CornerRadius = UDim.new(0.5, 0)
				local st = Instance.new("UIStroke"); st.Color = col; st.Thickness = 3; st.Parent = bg
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency = 1
				t.Size = UDim2.new(1, -16, 1, -8)
				t.Position = UDim2.fromOffset(8, 4)
				t.Font = Enum.Font.FredokaOne
				t.TextScaled = true
				t.TextColor3 = Color3.new(1, 1, 1)
				t.Text = icon .. "  " .. name
				t.Parent = bg
				local ts = Instance.new("UIStroke"); ts.Thickness = 2; ts.Color = col:Lerp(Color3.new(0, 0, 0), 0.7); ts.Parent = t
			end
		end
	end

	root.Parent = workspace
end
