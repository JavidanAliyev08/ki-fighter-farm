local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotService = require(script.Parent.PlotService)
local Notify = require(script.Parent.Notify) -- Remotes qovluğunu yaradır

local Travel = {}

local COOLDOWN = 1
local last = {} -- [Player] = os.clock()

local function pointCFrame(path: { string }): CFrame?
	local cur: Instance? = workspace
	for _, name in ipairs(path) do
		cur = cur and cur:FindFirstChild(name)
	end
	if cur and cur:IsA("BasePart") then
		return cur.CFrame
	end
	return nil
end

-- Teleportda yerə düşməmək üçün: nöqtənin altındakı real döşəməni (toqquşan, görünən part / terrain) tapır və
-- personajı öz boyuna görə (HipHeight + HumanoidRootPart yarısı) onun üstünə qoyur. Hündür avatarlar və sonradan
-- dəyişmiş yer hündürlüyü artıq ayaqları döşəmənin içinə salmır. Yer tapılmasa köhnə qayda (nöqtənin özü).
local function floorBelow(origin: Vector3, depth: number, exclude: { Instance }): (number?, Instance?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local list = table.clone(exclude)
	for _ = 1, 15 do
		params.FilterDescendantsInstances = list
		local hit = workspace:Raycast(origin, Vector3.new(0, -depth, 0), params)
		if not hit then return nil, nil end
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst.CanCollide and inst.Transparency < 0.9) then
			return hit.Position.Y, inst
		end
		table.insert(list, inst)
	end
	return nil, nil
end

local function landOn(char: Model, cf: CFrame): CFrame
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root then return cf end
	local exclude = { char }
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p.Character then table.insert(exclude, p.Character) end
	end
	local pos = cf.Position
	-- 1) nöqtənin yaxınlığından aşağı (binaların içi / damın altı üçün)
	local floorY = floorBelow(pos + Vector3.new(0, 6, 0), 80, exclude)
	-- 2) yuxarıdan: nöqtə terrainin İÇİNDƏ qalıbsa (build zamanı yer tapılmayıb), içəridən atılan ray səthi tapmır.
	--    Yuxarıdan tapılan terrain səthi nöqtədən hündürdürsə, oyunçu ora qoyulur.
	local highY, highInst = floorBelow(pos + Vector3.new(0, 200, 0), 400, exclude)
	if highY and highInst and highInst:IsA("Terrain") and highY > pos.Y - 4 and (not floorY or highY > floorY + 0.5) then
		floorY = highY
	elseif not floorY then
		floorY = highY
	end
	if not floorY then return cf end
	-- R15: ayaq = root - root/2 - HipHeight; R6-da HipHeight 0-dır, ayaqlar 2 stud
	local legs = hum.RigType == Enum.HumanoidRigType.R6 and 2 or hum.HipHeight
	local y = floorY + legs + root.Size.Y / 2 + 0.5
	return cf.Rotation + Vector3.new(pos.X, y, pos.Z)
end

local function moveTo(char: Model, cf: CFrame)
	local target = landOn(char, cf)
	if math.abs(target.Position.Y - cf.Position.Y) > 4 then
		print(("[Travel] teleport hündürlüyü düzəldildi: nöqtə y=%.1f -> %.1f"):format(cf.Position.Y, target.Position.Y))
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
	char:PivotTo(target)
end

local DESTINATIONS = {
	Plaza = { "TeleportPoints", "Plaza" },
	Sell = { "SellShop", "TeleportPoint" },
	Tower = { "InfinityTower", "TeleportPoint" }, -- _build/InfinityTower.build.lua
}

function Travel.Go(player: Player, destination: string)
	local now = os.clock()
	if last[player] and now - last[player] < COOLDOWN then
		return
	end
	last[player] = now

	if destination == "Home" then
		-- bazanı GameServer təyin edir (OwnerUserId), ona görə plotu onun atributundan tapırıq
		local plot
		for _, p in ipairs(workspace.Plots:GetChildren()) do
			if p:GetAttribute("OwnerUserId") == player.UserId then
				plot = p
				break
			end
		end
		local char = player.Character
		local sp = plot and plot:FindFirstChild("SpawnPoint")
		if not plot or not sp or not plot.PrimaryPart then
			Notify.Send(player, "You don't have a base yet!", "error")
			return
		end
		if char then
			moveTo(char, CFrame.lookAt(sp.Position + Vector3.new(0, 3, 0), plot.PrimaryPart.Position + Vector3.new(0, 3, 0)))
		end
		return
	end

	local path = DESTINATIONS[destination]
	if not path then
		return
	end
	local cf = pointCFrame(path)
	local char = player.Character
	if not cf then
		warn("[Travel] missing teleport point for " .. destination)
		return
	end
	if char then
		moveTo(char, cf)
	end
end

function Travel.Init()
	local event = Instance.new("RemoteEvent")
	event.Name = "Teleport"
	event.Parent = ReplicatedStorage:WaitForChild("Remotes")
	event.OnServerEvent:Connect(function(player, destination)
		if type(destination) == "string" then
			Travel.Go(player, destination)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return Travel
