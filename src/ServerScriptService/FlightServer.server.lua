-- Script: ServerScriptService/FlightServer
-- Uçuşun server tərəfi: Remotes.Flight (client -> server: "Start" / "Stop"; server -> client: "Deny", səbəb).
-- Player atributu "Flying" = true (bütün client-lər görür: aura / poza). Hərəkəti client edir (öz personajı),
-- server isə sərhədi yoxlayır: zonadan (arena silindri / xəritə qutusu / tavan) çıxanı geri qaytarır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local F = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FlightConfig"))

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end
local remote = remotes:FindFirstChild("Flight") :: RemoteEvent?
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "Flight"
	remote.Parent = remotes
end
local flightRemote = remote :: RemoteEvent

local function rootOf(p: Player): (BasePart?, Humanoid?)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not root then return nil, nil end
	return root, hum
end

-- uçmaq olmayan vəziyyətlər (cutscene, intro, boğma)
local function blocked(p: Player, root: BasePart): string?
	if p:GetAttribute("CutsceneWalk") == 0 then return "Not now" end
	if p:GetAttribute("LegendaryState") == "Intro" then return "Not now" end
	if root.Anchored then return "Not now" end
	if not F.ZoneAt(root.Position) then return "You can't fly here" end
	return nil
end

local function stop(p: Player, reason: string?)
	if p:GetAttribute("Flying") then
		p:SetAttribute("Flying", nil)
		if reason then flightRemote:FireClient(p, "Deny", reason) end
	end
end

flightRemote.OnServerEvent:Connect(function(p: Player, kind)
	if kind == "Start" then
		local root = rootOf(p)
		local why = if root then blocked(p, root) else "No character"
		if why then
			flightRemote:FireClient(p, "Deny", why)
			return
		end
		p:SetAttribute("Flying", true)
	elseif kind == "Stop" then
		p:SetAttribute("Flying", nil)
	end
end)

Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function()
		p:SetAttribute("Flying", nil)
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do
	p.CharacterAdded:Connect(function()
		p:SetAttribute("Flying", nil)
	end)
end

-- Sərhəd nəzarəti (client yumşaq saxlayır; bu yalnız aşanı / hiylə edəni qaytarır)
task.spawn(function()
	while true do
		task.wait(0.25)
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("Flying") then
				local root = rootOf(p)
				if not root then
					p:SetAttribute("Flying", nil)
				elseif root.Anchored then
					-- boğma / cutscene: uçuş dayanır
				else
					local why = blocked(p, root)
					if why then
						stop(p, why)
					else
						local pos = root.Position
						local zone = F.ZoneAt(pos)
						local ground = zone.kind == "map" and F.GroundY(pos, { p.Character }) or nil
						local inside, top = F.Clamp(pos, zone, ground)
						local fixY = math.min(pos.Y, top + 4)
						local off = Vector3.new(pos.X - inside.X, 0, pos.Z - inside.Z).Magnitude
						if off > F.ServerSlack or pos.Y > top + F.ServerSlack then
							local cf = root.CFrame - pos + Vector3.new(inside.X, fixY, inside.Z)
							p.Character:PivotTo(cf)
							root.AssemblyLinearVelocity = Vector3.zero
						end
					end
				end
			end
		end
	end
end)
