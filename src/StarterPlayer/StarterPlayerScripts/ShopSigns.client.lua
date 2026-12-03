-- LocalScript: StarterPlayerScripts/ShopSigns
-- "ShopSign" atributlu BillboardGui-lər (Rankings / Aura Shop / Trait Shop başlıqları) yalnız oyunçu yaxınlaşanda
-- animasiya ilə açılır (böyüyür + yuxarı qalxır), uzaqlaşanda kiçilib gizlənir.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local SHOW_DIST = 40 -- bu məsafədən yaxında açılır
local HIDE_DIST = 48 -- bu məsafədən uzaqda bağlanır (titrəməsin deyə fərqli)
local RISE = 1.5     -- açılanda aşağıdan bu qədər stud qalxır
local POLL = 0.15

local OPEN = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Sign = { bb: BillboardGui, size: UDim2, offset: Vector3, shown: boolean, tween: Tween? }
local signs: { [BillboardGui]: Sign } = {}

local function play(s: Sign, info: TweenInfo, goal)
	if s.tween then s.tween:Cancel() end
	local tw = TweenService:Create(s.bb, info, goal)
	s.tween = tw
	tw:Play()
	return tw
end

local function show(s: Sign)
	s.shown = true
	s.bb.Enabled = true
	play(s, OPEN, { Size = s.size, StudsOffset = s.offset })
end

local function hide(s: Sign)
	s.shown = false
	local tw = play(s, CLOSE, { Size = UDim2.fromOffset(0, 0), StudsOffset = s.offset - Vector3.new(0, RISE, 0) })
	tw.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and not s.shown then
			s.bb.Enabled = false
		end
	end)
end

local function register(inst: Instance)
	if not inst:IsA("BillboardGui") or not inst:GetAttribute("ShopSign") or signs[inst] then return end
	local s: Sign = { bb = inst, size = inst.Size, offset = inst.StudsOffset, shown = false }
	signs[inst] = s
	inst.Size = UDim2.fromOffset(0, 0)
	inst.StudsOffset = s.offset - Vector3.new(0, RISE, 0)
	inst.Enabled = false
end

for _, d in ipairs(workspace:GetDescendants()) do register(d) end
workspace.DescendantAdded:Connect(register)
workspace.DescendantRemoving:Connect(function(d)
	if signs[d] then signs[d] = nil end
end)

while true do
	task.wait(POLL)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = root and root.Position or workspace.CurrentCamera.CFrame.Position
	for bb, s in pairs(signs) do
		local anchor = bb.Adornee or bb.Parent
		if anchor and anchor:IsA("BasePart") then
			local dist = (anchor.Position - from).Magnitude
			if not s.shown and dist <= SHOW_DIST then
				show(s)
			elseif s.shown and dist > HIDE_DIST then
				hide(s)
			end
		end
	end
end
