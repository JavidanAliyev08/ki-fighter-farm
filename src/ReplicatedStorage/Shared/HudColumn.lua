-- ModuleScript: ReplicatedStorage/Shared/HudColumn
-- Sol HUD sütunu: 1 ☰ Menu (ClientUI), 2 🎒 Inventory (InventoryUI), 3 ✨ Extras (ExtrasUI), 4 🐉 Summon Shenron (ShenronUI).
-- Hamısı eyni hesabla yerləşir və alçaq ekranda (telefon) birlikdə kiçilir: Roblox topbar-ının (GuiService.TopbarInset)
-- altından sol-aşağıdakı Ki yazısının (ClientUI TopBar + Zenkai) üstünə qədər.
-- ScreenGui-nin öz UIScale-i (Studio MobileUIScale "MobileScale") və IgnoreGuiInset nəzərə alınır: dəyərlər o gui-nin offset vahidindədir.
local GuiService = game:GetService("GuiService")

local M = {}
M.X = 10
M.Width = 84
M.Gap = 10
M.Slots = { 84, 84, 64, 44, 64 } -- hündürlüklər (scale 1); 5 = 📜 Quests (FarmLifeUI)
M.KiReserve = 136 -- aşağıda Ki / Zenkai yazısı üçün yer

-- Grid (FarmArcade desktop dock): Cols=2 olanda dock düymələri 2-ci sütuna düşür (slot 1..3 yanında),
-- artıq düymələr slot 3-ün altında ExtraRows sıra (hər biri Width hündürlükdə) tutur, slot 4+ onların altına keçir.
local grid = { cols = 1, rows = 0 }
local listeners = {} -- OnChange run funksiyaları (SetGrid dəyişəndə hamısı yenidən yerləşir)

local function guiScale(gui: ScreenGui?): number
	local us = gui and gui:FindFirstChildOfClass("UIScale")
	return (us and us.Scale > 0) and us.Scale or 1
end

-- scale (sütun düymələrinin UIScale-i), slot y-ləri, üst və alt sərhəd — hamısı gui offset vahidində
function M.Layout(gui: ScreenGui?): (number, { number }, number, number)
	local k = guiScale(gui)
	local H, top
	if gui and gui.AbsoluteSize.Y > 0 then
		H = gui.AbsoluteSize.Y / k
		-- AbsolutePosition fəzası inset-in altından başlayır; topbar-ın alt xətti həmin fəzada TopbarInset.Max.Y - inset
		local tbBottom = GuiService.TopbarInset.Max.Y - GuiService:GetGuiInset().Y
		top = math.max(0, tbBottom - gui.AbsolutePosition.Y) / k + 8
	else
		local cam = workspace.CurrentCamera
		H = (cam and cam.ViewportSize.Y or 720) - GuiService:GetGuiInset().Y
		top = 8
	end
	local bottom = H - M.KiReserve
	local isGrid = grid.cols > 1
	-- sıra hündürlükləri: grid-də slot 1..3 yanında Width-lik dock düyməsi var, sonra ExtraRows, sonra slot 4+
	local heights, kinds = {}, {}
	for i, h in ipairs(M.Slots) do
		if isGrid and i == 4 then
			for _ = 1, grid.rows do table.insert(heights, M.Width); table.insert(kinds, "row") end
		end
		table.insert(heights, (isGrid and i <= 3) and math.max(h, M.Width) or h)
		table.insert(kinds, i)
	end
	local need = 0
	for i, h in ipairs(heights) do need += h + (i > 1 and M.Gap or 0) end
	local band = math.max(bottom - top, 120)
	local scale = math.clamp(band / need, 0.5, 1)
	local y = top + math.max(0, (band - need * scale) / 2)
	local ys = { rows = {} }
	for i, h in ipairs(heights) do
		if kinds[i] == "row" then table.insert(ys.rows, y) else ys[kinds[i]] = y end
		y += (h + M.Gap) * scale
	end
	return scale, ys, top, bottom
end

-- sütunun sağ kənarı (yanında açılan panellər üçün)
function M.Right(scale: number): number
	return M.X + (grid.cols * M.Width + (grid.cols - 1) * M.Gap) * scale + M.Gap
end

-- sütunun sol kənarı (col 1 = əsas sütun, col 2 = grid-in ikinci sütunu)
function M.ColX(col: number, scale: number): number
	return M.X + (col - 1) * (M.Width + M.Gap) * scale
end

-- FarmArcade: desktop-da SetGrid(2, extraRows), telefonda SetGrid(1, 0). Dəyişəndə bütün OnChange-lər yenidən işləyir.
function M.SetGrid(cols: number, rows: number)
	cols, rows = math.max(1, cols or 1), math.max(0, rows or 0)
	if cols <= 1 then rows = 0 end
	if grid.cols == cols and grid.rows == rows then return end
	grid.cols, grid.rows = cols, rows
	for _, run in ipairs(listeners) do task.defer(run) end
end

function M.Grid(): (number, number)
	return grid.cols, grid.rows
end

-- fn(scale, ys, top, bottom) indi və ekran / topbar / gui scale dəyişəndə çağırılır
function M.OnChange(gui: ScreenGui, fn)
	local function run()
		if gui.Parent then fn(M.Layout(gui)) end
	end
	run()
	table.insert(listeners, run)
	gui.Destroying:Once(function()
		local i = table.find(listeners, run)
		if i then table.remove(listeners, i) end
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(run)
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(run)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(run)
	local function hookScale(c)
		if c:IsA("UIScale") then c:GetPropertyChangedSignal("Scale"):Connect(run); run() end
	end
	for _, c in ipairs(gui:GetChildren()) do hookScale(c) end
	gui.ChildAdded:Connect(hookScale)
	return run
end

-- düyməni sütunun slot-una bağla (UIScale "HudScale" ilə kiçilir). obj artıq ScreenGui-yə qoyulmuş olmalıdır.
function M.Bind(obj: GuiObject, slot: number)
	local gui = obj:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui
	local sc = obj:FindFirstChild("HudScale") :: UIScale?
	if not sc then
		sc = Instance.new("UIScale")
		sc.Name = "HudScale"
		sc.Parent = obj
	end
	obj.AnchorPoint = Vector2.zero
	return M.OnChange(gui, function(scale, ys)
		(sc :: UIScale).Scale = scale
		obj.Position = UDim2.fromOffset(M.X, ys[slot])
	end)
end

return M
