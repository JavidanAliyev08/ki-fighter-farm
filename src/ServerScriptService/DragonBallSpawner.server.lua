-- src-managed: Dragon Ball-lar xəritənin təsadüfi açıq yerlərinə düşür.
-- Hər INTERVAL saniyədən bir CHANCE ehtimalla MIN..MAX top düşür. Toxunan oyunçu götürür (+1 DragonBalls).
-- Toplar Rankings stendində roll üçün xərclənir (GameServer Actions.RankRoll).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local INTERVAL = 60     -- saniyə
local CHANCE = 0.8      -- hər dalğada düşmə ehtimalı
local MIN_BALLS, MAX_BALLS = 3, 7
local LIFETIME = 240    -- götürülməsə neçə saniyə qalır
local RADIUS = 650      -- xəritə mərkəzindən (0,0) maksimum məsafə
local TRIES = 40        -- hər top üçün uyğun yer axtarma cəhdi

local ORANGE = Color3.fromRGB(255, 150, 30)
local STAR_RED = Color3.fromRGB(220, 30, 30)

local api: BindableFunction = ServerStorage:WaitForChild("KFF_ServerApi")
local NotifyEvent: RemoteEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify")
local rng = Random.new()

local folder = workspace:FindFirstChild("DragonBalls") or Instance.new("Folder")
folder.Name = "DragonBalls"
folder.Parent = workspace

local function call(method: string, player: Player, ...)
	local ok, r = pcall(api.Invoke, api, method, player, ...)
	return ok and r or nil
end

-- Açıq səmanın altında terrain (su yox) tapır: ilk toqquşma terrain olmalıdır (dam/ada altına düşməsin)
local function findSpot(): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(exclude, p.Character) end
	end
	params.FilterDescendantsInstances = exclude
	for _ = 1, TRIES do
		local angle = rng:NextNumber() * math.pi * 2
		local dist = math.sqrt(rng:NextNumber()) * RADIUS
		local x, z = math.cos(angle) * dist, math.sin(angle) * dist
		local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
		if hit and hit.Instance:IsA("Terrain") and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.7 then
			return hit.Position
		end
	end
	return nil
end

local function makeBall(pos: Vector3, stars: number): BasePart
	local ball = Instance.new("Part")
	ball.Name = "DragonBall"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(2.2, 2.2, 2.2)
	ball.CFrame = CFrame.new(pos + Vector3.new(0, 1.6, 0))
	ball.Color = ORANGE
	ball.Material = Enum.Material.Glass
	ball.Transparency = 0.1
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = true

	local light = Instance.new("PointLight")
	light.Color = ORANGE
	light.Range = 14
	light.Brightness = 2
	light.Parent = ball

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(120, 40)
	bb.StudsOffset = Vector3.new(0, 2, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 120
	bb.Parent = ball
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = string.rep("★", stars)
	t.TextColor3 = STAR_RED
	t.TextStrokeTransparency = 0.2
	t.TextStrokeColor3 = Color3.new(1, 1, 1)
	t.Parent = bb

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(ORANGE)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Lifetime = NumberRange.new(0.6, 1.2)
	sparkle.Rate = 10
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = ball
	return ball
end

local function spawnBall(stars: number): boolean
	local pos = findSpot()
	if not pos then return false end
	local ball = makeBall(pos, stars)
	local taken = false
	ball.Touched:Connect(function(hit: BasePart)
		if taken then return end
		local char = hit:FindFirstAncestorOfClass("Model")
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player then return end
		taken = true -- call yield edir: eyni anda iki toxunuş ikiqat verməsin
		local n = call("HasPass", player, "DoubleBalls") and 2 or 1 -- 2x Dragon Balls pass
		local count = call("AddDragonBalls", player, n)
		if not count then taken = false return end -- data hələ yüklənməyib
		ball:Destroy()
		NotifyEvent:FireClient(player, (n > 1 and "2x " or "") .. "Dragon Ball collected! You have " .. count .. ".", "success")
	end)
	ball.Parent = folder
	task.delay(LIFETIME, function()
		if ball.Parent then ball:Destroy() end
	end)
	return true
end

local function wave(force: boolean?)
	if not force and rng:NextNumber() >= CHANCE then return end
	local n = rng:NextInteger(MIN_BALLS, MAX_BALLS)
	local spawned = 0
	for i = 1, n do
		if spawnBall(((i - 1) % 7) + 1) then spawned += 1 end
	end
	if spawned > 0 then
		NotifyEvent:FireAllClients(spawned .. " Dragon Balls fell somewhere on the map! Find them!", "success")
	else
		warn("[DragonBallSpawner] uyğun yer tapılmadı")
	end
end

-- Studio testi üçün: ilk dalğa 10 saniyədən sonra mütləq düşür
if RunService:IsStudio() then
	task.delay(10, wave, true)
end

while true do
	task.wait(INTERVAL)
	wave(false)
end
