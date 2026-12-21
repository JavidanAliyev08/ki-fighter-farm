-- ModuleScript: ReplicatedStorage/Shared/KiOrbs (client only)
-- Small Ki orbs that fly from a point in the world to the Ki counter. Picture only: the counter already has the Ki.
--   KiOrbs.Fly(worldPosition, count, color?)      at most MAX on screen, all reused
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIFx = require(script.Parent:WaitForChild("UIFx")) :: any

local KiOrbs = {}
local MAX = 24
local GOLD = Color3.fromRGB(255, 205, 80)

local gui: ScreenGui? = nil
local free, live = {}, {}
local made = 0
local target: GuiObject? = nil
local lastPunch = 0
local rng = Random.new()

local function screen(): ScreenGui
	if gui and gui.Parent then return gui end
	local g = Instance.new("ScreenGui")
	g.Name = "KiOrbs"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 4
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	free, live, made = {}, {}, 0
	return g
end

local function counter(): GuiObject?
	if target and target.Parent then return target end
	local hud = Players.LocalPlayer.PlayerGui:FindFirstChild("KiFighterFarmUI")
	target = hud and hud:FindFirstChild("KiCounter", true) :: GuiObject?
	return target
end

local function make(): Frame?
	local f = table.remove(free)
	if f then return f end
	if made >= MAX then return nil end
	made += 1
	f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.Transparency = 0.35
	s.Parent = f
	f.Parent = screen()
	return f
end

local conn
local function step()
	local now = os.clock()
	local t = counter()
	-- MobileUIScale puts a UIScale on every ScreenGui: undo it, orbs work in real pixels
	local us = (gui :: ScreenGui):FindFirstChildOfClass("UIScale")
	local inv = us and us.Scale > 0 and 1 / us.Scale or 1
	for i = #live, 1, -1 do
		local o = live[i]
		local k = (now - o.t0) / o.dur
		if k >= 1 or not t then
			o.f.Visible = false
			table.insert(free, o.f)
			table.remove(live, i)
			if t and now - lastPunch > 0.12 then
				lastPunch = now
				UIFx.punch(t, 0.06)
			end
		elseif k >= 0 then
			-- pops out sideways first, then is pulled into the counter
			local to = t.AbsolutePosition + t.AbsoluteSize / 2 + (gui :: ScreenGui).AbsolutePosition * -1
			local e = k * k * (3 - 2 * k)
			local p = o.from:Lerp(o.mid, e):Lerp(o.mid:Lerp(to, e), e)
			local s = 13 - 5 * k
			o.f.Position = UDim2.fromOffset(p.X * inv, p.Y * inv)
			o.f.Size = UDim2.fromOffset(s, s)
			o.f.Visible = true
		end
	end
	if #live == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

function KiOrbs.Fly(pos: Vector3, count: number, color: Color3?)
	local cam = workspace.CurrentCamera
	if not cam or not counter() then return end
	local g = screen()
	if not g.Enabled then return end
	local v, seen = cam:WorldToViewportPoint(pos)
	if not seen then return end
	local from = Vector2.new(v.X, v.Y) -- viewport point and a full-screen gui share the same origin
	for i = 1, count do
		local f = make()
		if not f then return end
		f.Visible = false
		local s = f:FindFirstChildOfClass("UIStroke")
		if s then s.Color = color or GOLD end
		local a = rng:NextNumber(0, math.pi * 2)
		table.insert(live, { f = f, t0 = os.clock() + (i - 1) * 0.05, dur = rng:NextNumber(0.6, 0.85), from = from,
			mid = from + Vector2.new(math.cos(a), math.sin(a)) * rng:NextNumber(50, 120) })
	end
	if not conn then conn = RunService.RenderStepped:Connect(step) end
end

function KiOrbs.Count(): (number, number)
	return #live, made
end

return KiOrbs
