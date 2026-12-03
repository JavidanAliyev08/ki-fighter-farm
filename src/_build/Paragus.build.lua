-- Paragus NPC: workspace.Leaderboard-a ən yaxın YAŞIL ağacın dibində.
-- Model "Paragus" (workspace), Head-də ProximityPrompt "ParagusPrompt".
-- Dialoq: ServerScriptService/ParagusNPC.server.lua.
-- Idempotent: köhnə Paragus silinir.

local TREE_NAME = "Tree"
local OFFSET = Vector3.new(4, 0, 3) -- ağacın kənarında

local SKIN = Color3.fromRGB(240, 200, 160)
local ROBE = Color3.fromRGB(95, 55, 140)
local TRIM = Color3.fromRGB(255, 200, 60)
local DARK = Color3.fromRGB(40, 30, 60)
local HAIR = Color3.fromRGB(30, 30, 35)

local function isGreen(c: Color3): boolean
	return c.G > c.R + 0.1 and c.G > c.B
end

-- ağacın ən böyük hissəsinin rəngi
local function canopyColor(tree: Model): Color3?
	local best, bestVol = nil, -1
	for _, d in ipairs(tree:GetDescendants()) do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestVol then
				bestVol = v
				best = d.Color
			end
		end
	end
	return best
end

local function findTree(target: Vector3): (Model?, boolean)
	local bestGreen, bestGreenD = nil, math.huge
	local bestAny, bestAnyD = nil, math.huge
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name == TREE_NAME then
			local dist = (d:GetPivot().Position - target).Magnitude
			if dist < bestAnyD then
				bestAny, bestAnyD = d, dist
			end
			local c = canopyColor(d)
			if c and isGreen(c) and dist < bestGreenD then
				bestGreen, bestGreenD = d, dist
			end
		end
	end
	if bestGreen then return bestGreen, true end
	return bestAny, false
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

return function()
	local old = workspace:FindFirstChild("Paragus")
	if old then old:Destroy() end

	local board = workspace:FindFirstChild("Leaderboard")
	local boardPos = board and board:GetPivot().Position or Vector3.new(0, 0, 0)
	local tree, isGreenTree = findTree(boardPos)
	if not tree then
		warn("[Paragus] Tree tapılmadı")
		return
	end
	if not isGreenTree then
		warn("[Paragus] Yaşıl ağac tapılmadı, ən yaxın ağac istifadə olunur")
	end

	local treeCF, treeSize = tree:GetBoundingBox()
	local treePos = treeCF.Position
	local probe = Vector3.new(treePos.X, 0, treePos.Z) + OFFSET
	-- gerçək yer səthi: ağacın üstündən aşağı raycast (bbox dibi yerin altında ola bilər)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { tree }
	local startY = treePos.Y + treeSize.Y / 2 + 5
	local hit = workspace:Raycast(Vector3.new(probe.X, startY, probe.Z), Vector3.new(0, -(treeSize.Y + 300), 0), params)
	local groundY = hit and hit.Position.Y or (treePos.Y - treeSize.Y / 2)
	local spot = Vector3.new(probe.X, groundY, probe.Z)
	local facing = CFrame.lookAt(spot, Vector3.new(treePos.X, groundY, treePos.Z))

	local model = Instance.new("Model")
	model.Name = "Paragus"
	local function at(x: number, y: number, z: number): CFrame
		return facing * CFrame.new(x, y, z)
	end

	part(model, "LeftLeg", Vector3.new(1, 2, 1), at(-0.5, 1, 0), DARK)
	part(model, "RightLeg", Vector3.new(1, 2, 1), at(0.5, 1, 0), DARK)
	part(model, "Robe", Vector3.new(2.6, 2.6, 1.4), at(0, 3.3, 0), ROBE)
	part(model, "Sash", Vector3.new(2.7, 0.5, 1.5), at(0, 3.6, 0), TRIM, Enum.Material.Neon)
	part(model, "LeftArm", Vector3.new(0.9, 2.2, 0.9), at(-1.75, 3.3, 0), ROBE)
	part(model, "RightArm", Vector3.new(0.9, 2.2, 0.9), at(1.75, 3.3, 0), ROBE)
	local head = part(model, "Head", Vector3.new(1.2, 1.2, 1.2), at(0, 5.2, 0), SKIN)
	part(model, "Hair", Vector3.new(1.3, 0.4, 1.3), at(0, 5.9, 0), HAIR)
	part(model, "Mustache", Vector3.new(0.6, 0.15, 0.2), at(0, 4.9, -0.65), HAIR)

	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 200, 0, 50)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 80
	bb.Parent = head
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = TRIM
	t.TextStrokeTransparency = 0.2
	t.Text = "Paragus"
	t.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ParagusPrompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = "Paragus"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = head

	model.PrimaryPart = head
	model.Parent = workspace
	return model
end
