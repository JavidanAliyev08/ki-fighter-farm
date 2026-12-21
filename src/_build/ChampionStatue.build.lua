-- Build script: _build/ChampionStatue.build.lua
-- Builds workspace.ChampionStatue (idempotent): Xəritənin Capsule Market-ə əks tərəfində (-Z, (112, y, -135))
-- nəhəng çempion abidəsi (podium + 4 sütun + ön məlumat lövhəsi). Mərkəzə (0, y, 0) baxır.
-- Server (ChampionStatue.server.lua) bütün bazalardakı ən güclü fighter-i tapıb atributları + ön lövhəni yeniləyir,
-- Client (ChampionStatue.client.lua) isə həmin fighter-i nəhəng ölçüdə (5.5x) FighterBuilder + Combat/Styles animasiyası ilə çəkir.
return function()
	local old = workspace:FindFirstChild("ChampionStatue")
	if old then old:Destroy() end

	local RGB = Color3.fromRGB
	local V = Vector3.new

	-- Capsule Market (0, 30, +169)-un əks tərəfində, geniş açıq yaşıl sahə (hub halqa yolunun yanı)
	local STATUE_XZ = V(112, 0, -135)
	local HUB_CENTER = V(0, 0, 0)

	local DARK_STONE = RGB(26, 28, 40)
	local SLATE = RGB(44, 48, 66)
	local GOLD = RGB(255, 204, 64)
	local GOLD_DIM = RGB(196, 148, 42)
	local NEON_GOLD = RGB(255, 224, 110)

	local root = Instance.new("Model")
	root.Name = "ChampionStatue"

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local function ground(x: number, z: number): number
		local exclude: { Instance } = { root }
		for _ = 1, 16 do
			params.FilterDescendantsInstances = exclude
			local hit = workspace:Raycast(V(x, 120, z), V(0, -240, 0), params)
			if not hit then return 3.9 end
			local inst = hit.Instance
			if inst:IsA("Terrain") or (inst.CanCollide and inst.Transparency < 0.9) then
				return hit.Position.Y
			end
			table.insert(exclude, inst)
		end
		return 3.9
	end

	local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, props: { [string]: any }?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in pairs(props or {}) do (p :: any)[k] = v end
		p.Parent = parent
		return p
	end

	local gy = ground(STATUE_XZ.X, STATUE_XZ.Z) + 0.02
	local origin = V(STATUE_XZ.X, gy, STATUE_XZ.Z)
	local lookTarget = V(HUB_CENTER.X, gy, HUB_CENTER.Z)
	-- Local -Z xəritə mərkəzinə (0, gy, 0) baxır
	local F = CFrame.lookAt(origin, lookTarget)
	local function at(x: number, y: number, z: number): CFrame
		return F * CFrame.new(x, y, z)
	end
	local AXIS_Y = CFrame.Angles(0, 0, math.rad(90))

	-- Nəhəng 3 pilləli qızılı-mərmər podium (ümumi hündürlük ~12.4 stud, diametr 46 stud)
	local base = part(root, "BaseStep", V(2.8, 46, 46), at(0, 1.4, 0) * AXIS_Y, DARK_STONE, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
	})
	part(root, "BaseTrim", V(0.6, 47, 47), at(0, 2.75, 0) * AXIS_Y, GOLD_DIM, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})

	part(root, "MidTier", V(4.0, 36.5, 36.5), at(0, 4.8, 0) * AXIS_Y, SLATE, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Marble,
	})
	part(root, "MidTrim", V(0.65, 37.5, 37.5), at(0, 6.75, 0) * AXIS_Y, GOLD, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})

	part(root, "TopPedestal", V(5.4, 27.5, 27.5), at(0, 9.5, 0) * AXIS_Y, DARK_STONE, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Marble,
	})
	-- Üst kənarda parlayan qızılı halqa (TopPedestal-ın üstü tünd mərmər görünür)
	part(root, "TopRim", V(0.75, 28.6, 28.6), at(0, 11.7, 0) * AXIS_Y, NEON_GOLD, {
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})

	-- Ön tərəfdən podiuma çıxan geniş mərmər pillələr
	for i = 0, 2 do
		part(root, "FrontStep" .. (i + 1), V(19 - i * 1.6, 1.1, 3.2), at(0, 0.55 + i * 1.05, -23.2 + i * 2.1), SLATE, {
			Material = Enum.Material.Marble,
		})
	end

	-- 4 hündür künc sütunu + qızılı kürələr
	for i = 0, 3 do
		local ang = math.rad(45 + i * 90)
		local r = 18.8
		local px, pz = math.cos(ang) * r, math.sin(ang) * r
		part(root, "PillarBase" .. (i + 1), V(4.0, 1.8, 4.0), at(px, 3.6, pz) * CFrame.Angles(0, -ang, 0), DARK_STONE, {
			Material = Enum.Material.Slate,
		})
		part(root, "Pillar" .. (i + 1), V(2.9, 12.2, 2.9), at(px, 10.6, pz) * CFrame.Angles(0, -ang, 0), SLATE, {
			Material = Enum.Material.Marble,
		})
		part(root, "PillarCap" .. (i + 1), V(3.8, 1.0, 3.8), at(px, 17.1, pz) * CFrame.Angles(0, -ang, 0), GOLD, {
			Material = Enum.Material.Metal,
		})
		local orb = part(root, "PillarOrb" .. (i + 1), V(2.6, 2.6, 2.6), at(px, 19.0, pz), NEON_GOLD, {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		if i == 0 or i == 2 then
			local pl = Instance.new("PointLight")
			pl.Color = NEON_GOLD
			pl.Range = 55
			pl.Brightness = 2.2
			pl.Parent = orb
		end
	end

	-- Nəhəng fighter-in dayanacağı mərkəz nöqtəsi (Y = 12.25 podiumun üst səthi, -Z mərkəzə baxır)
	local stand = part(root, "StandSpot", V(2, 0.2, 2), at(0, 12.25, 0), GOLD, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local upLight = Instance.new("PointLight")
	upLight.Name = "PedestalLight"
	upLight.Color = NEON_GOLD
	upLight.Range = 60
	upLight.Brightness = 2.8
	upLight.Parent = stand

	-- Ön tərəfdə nəhəng qızılı çərçivəli məlumat lövhəsi (Plaque) — Team Power + Ki/s + Xarakter adı
	-- MidTier radius 18.25, BaseStep radius 23 -> z = -19.2 önə çıxır, +14° yuxarı oyunçuya baxır
	local plaqueCF = at(0, 7.8, -19.2) * CFrame.Angles(math.rad(14), 0, 0)
	part(root, "PlaqueStand", V(4.0, 6.2, 2.2), at(0, 3.8, -18.0), DARK_STONE, {
		Material = Enum.Material.Slate,
	})
	part(root, "PlaqueFrame", V(21.6, 8.2, 0.9), plaqueCF, GOLD, {
		Material = Enum.Material.Metal,
	})
	local plaque = part(root, "Plaque", V(20.4, 7.1, 0.2), plaqueCF * CFrame.new(0, 0, -0.58), RGB(16, 18, 28), {
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})

	local sg = Instance.new("SurfaceGui")
	sg.Name = "PlaqueGui"
	sg.Adornee = plaque
	sg.Face = Enum.NormalId.Front
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.LightInfluence = 0
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(900, 320)
	sg.Parent = plaque

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = RGB(14, 16, 26)
	bg.BackgroundTransparency = 0
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 20)
	pad.PaddingRight = UDim.new(0, 20)
	pad.Parent = bg

	local function makeText(name: string, text: string, color: Color3, pos: UDim2, size: UDim2): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Position = pos
		l.Size = size
		l.ZIndex = 2
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = color
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = RGB(8, 8, 14)
		st.Parent = l
		l.Parent = bg
		return l
	end

	makeText("Header", "👑 #1 STRONGEST FIGHTER IN SERVER", GOLD, UDim2.fromScale(0, 0.0), UDim2.fromScale(1, 0.22))
	makeText("ChampionName", "Waiting for Strongest Fighter...", Color3.new(1, 1, 1), UDim2.fromScale(0, 0.22), UDim2.fromScale(1, 0.28))
	makeText("OwnerName", "", RGB(200, 210, 235), UDim2.fromScale(0, 0.50), UDim2.fromScale(1, 0.14))
	makeText("PowerStat", "⚡ Power: ---", RGB(255, 195, 85), UDim2.fromScale(0, 0.65), UDim2.fromScale(1, 0.17))
	makeText("KiStat", "💰 Ki/s: ---", RGB(120, 235, 255), UDim2.fromScale(0, 0.82), UDim2.fromScale(1, 0.17))

	root.PrimaryPart = base
	root:SetAttribute("FighterId", "")
	root:SetAttribute("FighterName", "")
	root:SetAttribute("FighterLevel", 1)
	root:SetAttribute("FighterVariant", "Normal")
	root:SetAttribute("FighterPower", 0)
	root:SetAttribute("FighterKiPS", 0)
	root:SetAttribute("OwnerUserId", 0)
	root:SetAttribute("OwnerName", "")
	root:SetAttribute("TeamPower", 0)
	root:SetAttribute("TotalKiPS", 0)
	root.Parent = workspace
end
