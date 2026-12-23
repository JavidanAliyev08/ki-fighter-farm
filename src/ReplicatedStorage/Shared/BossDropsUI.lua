-- ModuleScript: ReplicatedStorage/Shared/BossDropsUI (yalnız client)
-- Boss bar-ın altındakı drop plitələri: ikon (silah = 3D model, evolution item = emoji), ad, faiz. "8%+ DMG" = zərər payı çatmır.
-- local strip = UI.new(parent, small); small = yalnız ikon + faiz (LegendaryHUD), 🔒 = pay çatmır; strip.set(BossDrops.Event(...)) — hər çağırışda yalnız dəyişən mətn yenilənir.
local Shared = script.Parent
local BossDrops = require(Shared:WaitForChild("BossDrops"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))

local UI = {}
local RGB = Color3.fromRGB
local GAP = 5

local function text(parent, size, pos, color, font)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size, l.Position = size, pos
	l.Font = font
	l.TextColor3 = color
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = ""
	local s = Instance.new("UIStroke"); s.Thickness = 1.2; s.Color = RGB(12, 12, 24); s.Parent = l
	l.Parent = parent
	return l
end

local function weaponIcon(parent, id: string, size: UDim2?, pos: UDim2?): boolean
	local m = WeaponModels.Build(id)
	if not m then return false end
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = size or UDim2.new(1, -4, 0.4, 0)
	vp.Position = pos or UDim2.new(0, 2, 0.02, 0)
	vp.Ambient = size and RGB(255, 255, 255) or RGB(190, 190, 205) -- kiçik ikon tünd fonda itməsin
	vp.LightColor = RGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	m.Parent = vp
	local cf, box = m:GetBoundingBox()
	local long = math.max(box.X, box.Y, box.Z)
	local wide = box.X + box.Y + box.Z - long - math.min(box.X, box.Y, box.Z) > long * 0.25 -- yelpik kimi enli silah bütöv görünsün
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	-- uzun silah plitənin eni boyu diaqonal yatır
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, long * (size and (wide and 1.9 or 1.1) or 1.35) + box.Z), cf.Position) * CFrame.Angles(0, 0, math.rad(62))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return true
end

-- kiçik plitə: ikon solda, faiz sağda, altda nadirlik xətti
local function smallTile(f: Frame, r)
	f.BackgroundColor3 = RGB(16, 17, 32)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 5); c.Parent = f
	local iconSize = UDim2.new(0.42, 0, 1, -4)
	if not (r.weapon and weaponIcon(f, r.weapon, iconSize, UDim2.fromOffset(2, 1))) then
		text(f, UDim2.new(0.42, 0, 0.7, 0), UDim2.new(0, 2, 0.12, 0), Color3.new(1, 1, 1), Enum.Font.GothamBold).Text = r.icon
	end
	local line = Instance.new("Frame")
	line.BackgroundColor3, line.BorderSizePixel = r.color, 0
	line.Size, line.Position = UDim2.new(1, -8, 0, 3), UDim2.new(0, 4, 1, -3)
	line.Parent = f
	local pct = text(f, UDim2.new(0.56, -2, 0.62, 0), UDim2.new(0.44, 0, 0.16, 0), Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	local cap = Instance.new("UITextSizeConstraint"); cap.MaxTextSize = 17; cap.Parent = pct
	return { card = f, line = line, pct = pct }
end

function UI.new(parent: GuiObject, small: boolean?)
	local tiles, order = {}, ""
	local strip = {}

	local function build(rows)
		for _, t in pairs(tiles) do t.frame:Destroy() end
		tiles = {}
		local n = #rows
		for i, r in ipairs(rows) do
			-- slot boşdur, görünən hər şey Card-dadır: FarmArcade strip-in birbaşa uşaqlarının fonunu silir
			local slot = Instance.new("Frame")
			slot.Name = r.id
			slot.BackgroundTransparency = 1
			slot.Size = UDim2.new(1 / n, -GAP, 1, 0)
			slot.Position = UDim2.new((i - 1) / n, GAP / 2, 0, 0)
			local f = Instance.new("Frame")
			f.Name = "Card"
			f.BackgroundColor3 = Color3.new(1, 1, 1)
			f.BorderSizePixel = 0
			f.Size = UDim2.fromScale(1, 1)
			f.Parent = slot
			if small then
				slot.Parent = parent
				local t = smallTile(f, r)
				t.frame = slot
				tiles[r.id] = t
				continue
			end
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = f
			local g = Instance.new("UIGradient"); g.Rotation = 90
			g.Color = ColorSequence.new(RGB(24, 25, 44):Lerp(r.color, 0.3), RGB(20, 21, 38)); g.Parent = f
			local st = Instance.new("UIStroke"); st.Color = r.color; st.Thickness = 1.2; st.Parent = f
			if not (r.weapon and weaponIcon(f, r.weapon)) then
				local ic = text(f, UDim2.new(1, 0, 0.32, 0), UDim2.new(0, 0, 0.06, 0), Color3.new(1, 1, 1), Enum.Font.GothamBold)
				ic.Text = r.icon
			end
			local name = text(f, UDim2.new(1, -6, 0.32, 0), UDim2.new(0, 3, 0.41, 0), r.color:Lerp(Color3.new(1, 1, 1), 0.45), Enum.Font.GothamBold)
			name.Text = r.name
			local cap = Instance.new("UITextSizeConstraint"); cap.MaxTextSize = 12; cap.Parent = name -- bütün adlar eyni ölçüdə
			local pct = text(f, UDim2.new(1, -4, 0.21, 0), UDim2.new(0, 2, 0.75, 0), Color3.new(1, 1, 1), Enum.Font.FredokaOne)
			local cnt = text(f, UDim2.new(0.36, 0, 0.19, 0), UDim2.new(0.62, 0, 0.04, 0), RGB(255, 222, 110), Enum.Font.FredokaOne)
			slot.Parent = parent
			tiles[r.id] = { frame = slot, card = f, stroke = st, pct = pct, cnt = cnt }
		end
	end

	function strip.set(rows)
		local key = ""
		for _, r in ipairs(rows) do key ..= r.id .. "|" end
		if key ~= order then
			order = key
			build(rows)
		end
		for _, r in ipairs(rows) do
			local t = tiles[r.id]
			local locked = r.chance <= 0
			if small then
				t.pct.Text = locked and "🔒" or BossDrops.Percent(r.chance)
				t.card.BackgroundTransparency = locked and 0.5 or 0.2
				t.line.BackgroundTransparency = locked and 0.7 or 0
				continue
			end
			t.pct.Text = locked and ("%d%%+ DMG"):format(math.floor((r.needShare or 0) * 100 + 0.5)) or BossDrops.Percent(r.chance)
			t.pct.TextColor3 = locked and RGB(170, 170, 185) or Color3.new(1, 1, 1)
			t.cnt.Text = r.count > 1 and ("x" .. r.count) or ""
			t.card.BackgroundTransparency = locked and 0.6 or 0.1
			t.stroke.Transparency = locked and 0.8 or 0.35
		end
	end

	return strip
end

return UI
