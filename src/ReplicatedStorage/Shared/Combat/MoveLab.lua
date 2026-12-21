-- ModuleScript: ReplicatedStorage/Shared/Combat/MoveLab (client only, used by the admin panel)
-- Puts a fighter and a training foe in front of you (only you see them) and plays a style combo, a signature or one move.
--   MoveLab.Play(fighterId, "combo" | "signature" | <move name>)   MoveLab.Lineup()   MoveLab.Clear()
local Players = game:GetService("Players")
local Shared = script.Parent.Parent
local Config = require(Shared:WaitForChild("GameConfig"))
local Builder = require(Shared:WaitForChild("FighterBuilder"))
local CombatFx = require(Shared:WaitForChild("CombatFx")) :: any
local Actor = require(script.Parent:WaitForChild("Actor"))
local Abilities = require(script.Parent:WaitForChild("Abilities"))

local V = Vector3.new
local FOE = "BrutusBrute"
local SPACE = 7 -- studs between the two, as on a farm pad

local Lab = {}
Lab.Origin = nil :: CFrame? -- fixed place for automated checks; nil = in front of the player
local folder: Folder? = nil
local live = {}
local token = 0

local function ground(pos: Vector3): number
	local params = RaycastParams.new()
	local skip = { folder }
	for _, p in ipairs(Players:GetPlayers()) do table.insert(skip, p.Character) end
	params.FilterDescendantsInstances = skip
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(pos + V(0, 6, 0), V(0, -40, 0), params)
	return hit and hit.Position.Y or pos.Y - 3
end

local function place(): CFrame?
	if Lab.Origin then return Lab.Origin end
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return nil end
	local look = V(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local pos = root.Position + look * 13
	return CFrame.lookAlong(V(pos.X, ground(pos), pos.Z), look:Cross(Vector3.yAxis))
end

local function spawnFighter(id: string, cf: CFrame)
	local model = Builder.Build(id, 1, cf, "Normal", "E")
	if not model then return nil end
	game:GetService("CollectionService"):RemoveTag(model, "KFF_Fighter")
	local info = model:FindFirstChild("Info")
	if info then info:Destroy() end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false end
	end
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "KFF_MoveLab"
		folder.Parent = workspace
	end
	model.Parent = folder
	local a = Actor.new(model, id)
	if a then table.insert(live, a) end
	return a
end

function Lab.Clear()
	token += 1
	for _, a in live do a:destroy() end
	live = {}
	if folder then folder:Destroy() folder = nil end
end

local function chest(a): Vector3
	return a:muzzle("chest")
end

-- returns fighter, foe (for checks)
function Lab.Play(id: string, kind: string)
	Lab.Clear()
	local my = token
	local cf = place()
	if not cf or not Config.FighterById[id] then return nil end
	local a = spawnFighter(id, cf * CFrame.new(0, 0, SPACE / 2))
	local foe = spawnFighter(FOE, cf * CFrame.new(0, 0, -SPACE / 2) * CFrame.Angles(0, math.pi, 0))
	if not a or not foe then return nil end
	a:enter("drop")
	foe:enter("walk")
	task.delay(1, function()
		if token ~= my then return end
		local function onHit(pos: Vector3, k: number)
			foe:hurt(foe.home.Position - a.home.Position, k)
			CombatFx.damageNumber(pos + V(0, 1, 0), tostring(math.floor(100 * k)), a.color, k >= 1)
		end
		if kind == "signature" then
			if not a:ability(chest(foe), onHit) then a:attack(chest(foe), onHit) end
		elseif kind == "combo" then
			a:attack(chest(foe), onHit)
		else
			a:play(kind, { target = chest(foe), approach = "step", onContact = function() onHit(chest(foe), 0.8) end })
			a.queue = {}
		end
		task.delay(3.2, function()
			if token ~= my then return end
			foe:fall(foe.home.Position - a.home.Position)
			task.wait(0.8)
			if token ~= my then return end
			a:leave()
			task.wait(0.6)
			if token == my then Lab.Clear() end
		end)
	end)
	return a, foe
end

-- one fighter of each style side by side, idle and then one combo each
function Lab.Lineup()
	Lab.Clear()
	local my = token
	local cf = place()
	if not cf then return nil end
	local out = {}
	for i, id in ipairs({ "UnitSeventeen", "CrimsonKairo", "GlimFreezer", "UnitEighteen", "RakkusRaider", "AscendedKairo", "SSJ4Vegeta", "VoidZarkon" }) do
		local a = spawnFighter(id, cf * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new((i - 4.5) * 6, 0, -8) * CFrame.Angles(0, math.pi, 0))
		if a then table.insert(out, a) end
	end
	task.delay(6, function()
		if token ~= my then return end
		for _, a in out do a:attack(a.home.Position + a.home.LookVector * 6 + V(0, 4, 0)) end
		task.wait(5)
		if token == my then Lab.Clear() end
	end)
	return out
end

function Lab.HasSignature(id: string): string?
	local d = Abilities.Of(id)
	return d and d.name or nil
end

return Lab
