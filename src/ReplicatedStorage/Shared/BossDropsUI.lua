-- ModuleScript: ReplicatedStorage/Shared/BossDropsUI (yalnız client)
-- Boss bar-ın altındakı drop plitələri: ikon (silah = 3D model, evolution item = emoji), ad, faiz. 🔒 = zərər payı çatmır.
-- local strip = UI.new(parent, maxTiles); strip.set(BossDrops.Event(...)) — hər çağırışda yalnız dəyişən mətn yenilənir.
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
	local s = Instance.new("UIStroke"); s.Thickness = 1.5; s.Color = RGB(5, 5, 10); s.Parent = l
	l.Parent = parent
	return l
end

local function weaponIcon(parent, id: string): boolean
	local m = WeaponModels.Build(id)
	if not m then return false end
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.new(1, -4, 0.4, 0)
	vp.Position = UDim2.new(0, 2, 0.02, 0)
	vp.Ambient = RGB(190, 190, 205)
	vp.LightColor = RGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	-- uzun silah plitənin eni boyu diaqonal yatır
	local long = math.max(size.X, size.Y, size.Z)
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, long * 1.35 + size.Z), cf.Position) * CFrame.Angles(0, 0, math.rad(62))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return true
end

function UI.new(parent: GuiObject)
	local tiles, order = {}, ""
	local strip = {}

	local function build(rows)
		for _, t in pairs(tiles) do t.frame:Destroy() end
		tiles = {}
		local n = #rows
		for i, r in ipairs(rows) do
			local f = Instance.new("Frame")
			f.Name = r.id
			f.BackgroundColor3 = RGB(18, 18, 28)
			f.BackgroundTransparency = 0.2
			f.Size = UDim2.new(1 / n, -GAP, 1, 0)
			f.Position = UDim2.new((i - 1) / n, GAP / 2, 0, 0)
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = f
			local st = Instance.new("UIStroke"); st.Color = r.color; st.Thickness = 2; st.Parent = f
			if not (r.weapon and weaponIcon(f, r.weapon)) then
				local ic = text(f, UDim2.new(1, 0, 0.36, 0), UDim2.new(0, 0, 0.04, 0), Color3.new(1, 1, 1), Enum.Font.GothamBold)
				ic.Text = r.icon
			end
			local name = text(f, UDim2.new(1, -4, 0.34, 0), UDim2.new(0, 2, 0.41, 0), r.color, Enum.Font.GothamBold)
			name.Text = r.name
			local cap = Instance.new("UITextSizeConstraint"); cap.MaxTextSize = 15; cap.Parent = name -- qısa adlar (Gunbai) digərlərindən iri çıxmasın
			local pct = text(f, UDim2.new(1, -4, 0.24, 0), UDim2.new(0, 2, 0.75, 0), Color3.new(1, 1, 1), Enum.Font.GothamBlack)
			local cnt = text(f, UDim2.new(0.36, 0, 0.24, 0), UDim2.new(0.62, 0, 0.02, 0), RGB(255, 225, 90), Enum.Font.GothamBlack)
			f.Parent = parent
			tiles[r.id] = { frame = f, stroke = st, pct = pct, cnt = cnt }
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
			t.pct.Text = locked and ("🔒 %d%%+"):format(math.floor((r.needShare or 0) * 100 + 0.5)) or BossDrops.Percent(r.chance)
			t.pct.TextColor3 = locked and RGB(170, 170, 185) or Color3.new(1, 1, 1)
			t.cnt.Text = r.count > 1 and ("x" .. r.count) or ""
			t.frame.BackgroundTransparency = locked and 0.5 or 0.2
			t.stroke.Transparency = locked and 0.6 or 0
		end
	end

	return strip
end

return UI
