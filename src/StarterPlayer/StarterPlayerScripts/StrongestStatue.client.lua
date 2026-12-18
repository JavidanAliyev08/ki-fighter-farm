-- LocalScript: StarterPlayerScripts/StrongestStatue
-- Serverin ən güclüsünün heykəli: workspace.StrongestStatue (postament, _build/StrongestStatue.build.lua) üstündə
-- liderin fighterini FighterBuilder ilə (x SCALE) qurur, FighterIdle onu vuruş hərəkətləri ilə oynadır
-- (TrainAct + ActGap). Üstündə lövhə: oyunçu (avatar), fighter adı / rarity, Power, Lv, Rank, Ki/s.
-- Məlumat: model atributları Champ* (StrongestStatue.server.lua).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("GameConfig"))
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local Format = require(Shared:WaitForChild("Format"))

local SCALE = 2.5
local ACTS = "Combo,Kick,KiWave,Shadowbox"
local ACT_GAP = 0.9 -- hərəkətlər arası fasilə (saniyə)
local FONT = Enum.Font.FredokaOne
local GOLD = Color3.fromRGB(255, 205, 70)
local RGB = Color3.fromRGB

local current = { statue = nil, sig = nil, model = nil, board = nil, conns = {} }

local function label(parent: Instance, text: string, y: number, h: number, color: Color3, font: Enum.Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromScale(0, y)
	t.Size = UDim2.fromScale(1, h)
	t.Font = font or FONT
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.35
	t.Parent = parent
	return t
end

local function makeBoard(anchor: BasePart): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "ChampionBoard"
	bb.Adornee = anchor
	bb.Size = UDim2.new(16, 0, 6.2, 0) -- stud ölçüsündə (uzaqdan kiçilir)
	bb.MaxDistance = 220
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = RGB(20, 18, 32)
	frame.BackgroundTransparency = 0.12
	frame.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.03, 0)
	pad.PaddingRight = UDim.new(0.03, 0)
	pad.PaddingTop = UDim.new(0.05, 0)
	pad.PaddingBottom = UDim.new(0.05, 0)
	pad.Parent = frame

	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.BackgroundColor3 = RGB(45, 42, 66)
	avatar.Position = UDim2.fromScale(0, 0.22)
	avatar.Size = UDim2.fromScale(0.2, 0.56)
	avatar.Parent = frame
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = avatar
	local ac = Instance.new("UICorner")
	ac.CornerRadius = UDim.new(1, 0)
	ac.Parent = avatar
	local as = Instance.new("UIStroke")
	as.Color = GOLD
	as.Thickness = 2
	as.Parent = avatar

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromScale(0.24, 0)
	body.Size = UDim2.fromScale(0.76, 1)
	body.Parent = frame
	local title = label(body, "👑 STRONGEST ON THE SERVER", 0, 0.22, GOLD)
	title.Name = "Title"
	local who = label(body, "", 0.24, 0.24, RGB(255, 255, 255))
	who.Name = "Who"
	local fighter = label(body, "", 0.5, 0.2, RGB(200, 225, 255))
	fighter.Name = "Fighter"
	local stats = label(body, "", 0.73, 0.2, RGB(255, 230, 130))
	stats.Name = "Stats"

	bb.Parent = anchor
	return bb
end

local function clearModel()
	if current.model then
		current.model:Destroy()
		current.model = nil
	end
end

local function refresh()
	local s = current.statue
	if not s or not s.Parent then return end
	local anchor = s:FindFirstChild("BoardAnchor")
	local stand = s:FindFirstChild("Stand")
	if not anchor or not stand then return end
	if not current.board or not current.board.Parent then
		current.board = makeBoard(anchor)
	end
	local board = current.board
	local body = board.Panel.Body
	local json = s:GetAttribute("ChampFighter")
	local look = nil
	if type(json) == "string" and json ~= "" then
		local ok, res = pcall(HttpService.JSONDecode, HttpService, json)
		if ok and type(res) == "table" then look = res end
	end
	local f = look and Config.FighterById[look.id]
	if not look or not f then
		clearModel()
		current.sig = nil
		body.Who.Text = "Waiting for a champion..."
		body.Fighter.Text = "Get the strongest fighter to stand here!"
		body.Stats.Text = ""
		board.Panel.Avatar.Image = ""
		board.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
		return
	end

	-- model yalnız görünüş dəyişəndə yenidən qurulur (Power / Ki/s dəyişməsi lövhəni yeniləyir)
	local sig = tostring(s:GetAttribute("ChampUserId")) .. "|" .. json
	if sig ~= current.sig then
		current.sig = sig
		clearModel()
		local evo = { kiId = look.kiId, kiMult = look.kiMult, evoP = look.evoP }
		local ok, m = pcall(Builder.Build, look.id, look.level, stand.CFrame, look.variant, look.rank, look.zk, look.weapon, nil, look.trait, evo)
		if ok and m then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BillboardGui") and d.Name == "Info" then d:Destroy() end
			end
			-- ScaleTo pivot ətrafında böyüdür: ayaqlar postamentdə qalsın deyə pivot-un ayaqdan hündürlüyü qədər qaldır
			local d = m:GetPivot().Position.Y - stand.Position.Y
			local scaled = pcall(function() m:ScaleTo(m:GetScale() * SCALE) end)
			if scaled then m:PivotTo(m:GetPivot() + Vector3.new(0, d * (SCALE - 1), 0)) end
			m.Name = "Champion"
			m:SetAttribute("TrainAct", ACTS) -- FighterIdle: yalnız vuruş hərəkətləri
			m:SetAttribute("ActGap", ACT_GAP)
			m.Parent = s
			current.model = m
		elseif not ok then
			warn("[StrongestStatue] model qurulmadı:", m)
		end
	end

	local height = 12
	if current.model then
		height = current.model:GetExtentsSize().Y
	end
	board.StudsOffsetWorldSpace = Vector3.new(0, height + 4.2, 0)

	local userId = tonumber(s:GetAttribute("ChampUserId")) or 0
	local display = s:GetAttribute("ChampDisplay") or ""
	local name = s:GetAttribute("ChampName") or ""
	board.Panel.Avatar.Image = userId > 0 and ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(userId) or ""
	body.Who.Text = (display ~= "" and display or name) .. ((name ~= "" and name ~= display) and ("  @" .. name) or "")
	local r = Config.RarityById[f.rarity]
	local variant = (look.variant and look.variant ~= "Normal") and (look.variant .. " ") or ""
	body.Fighter.Text = variant .. f.name .. "  •  " .. f.rarity
	body.Fighter.TextColor3 = r and r.color or RGB(200, 225, 255)
	body.Stats.Text = ("⚔ Power %s   Lv %d   [%s]   +%s Ki/s"):format(
		Format.Number(tonumber(s:GetAttribute("ChampPower")) or 0), tonumber(look.level) or 1,
		tostring(look.rank or "E"), Format.Number(tonumber(s:GetAttribute("ChampKi")) or 0))
end

local function bind(s: Instance)
	for _, c in ipairs(current.conns) do c:Disconnect() end
	current.conns = {}
	clearModel()
	if current.board then current.board:Destroy() end
	current.board = nil
	current.sig = nil
	current.statue = s
	for _, attr in ipairs({ "ChampUserId", "ChampFighter", "ChampPower", "ChampKi", "ChampDisplay" }) do
		table.insert(current.conns, s:GetAttributeChangedSignal(attr):Connect(function()
			task.defer(function()
				local ok, err = pcall(refresh)
				if not ok then warn("[StrongestStatue]", err) end
			end)
		end))
	end
	s:WaitForChild("Stand", 10)
	s:WaitForChild("BoardAnchor", 10)
	local ok, err = pcall(refresh)
	if not ok then warn("[StrongestStatue]", err) end
end

-- postament build ilə yenidən qurula bilər: həmişə ən sonuncuya bağlan
workspace.ChildAdded:Connect(function(c)
	if c.Name == "StrongestStatue" and c:IsA("Model") then
		task.defer(bind, c)
	end
end)
local existing = workspace:WaitForChild("StrongestStatue", 30)
if existing and current.statue ~= existing then
	bind(existing)
end
