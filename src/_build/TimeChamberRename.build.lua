-- "Ki Rift" eventi -> "Time Chamber" (Hyperbolic Time Chamber). Yalnız görünən mətnlər dəyişir:
-- daxili adlar (model KiRift, EventState RiftPhase/RiftAt, quest event "Rift", RiftLuckUntil) eyni qalır.
-- Studio-only skriptlər (EventsServer, EventsUI, QuestConfig) + xəritədəki RiftCore yazısı. İdempotent.
local ScriptEditorService = game:GetService("ScriptEditorService")

local function replaceAll(s: string, a: string, b: string): string
	local out, i = {}, 1
	while true do
		local j, k = string.find(s, a, i, true)
		if not j then break end
		table.insert(out, string.sub(s, i, j - 1))
		table.insert(out, b)
		i = k + 1
	end
	table.insert(out, string.sub(s, i))
	return table.concat(out)
end

local function patch(scr: Instance?, list)
	if not (scr and scr:IsA("LuaSourceContainer")) then return end
	local src = scr.Source
	local new = src
	for _, p in ipairs(list) do new = replaceAll(new, p[1], p[2]) end
	if new == src then return end
	local ok = pcall(function()
		ScriptEditorService:UpdateSourceAsync(scr, function() return new end)
	end)
	if not ok then scr.Source = new end
	print("[TimeChamber] mətnlər yeniləndi: " .. scr:GetFullName())
end

return function()
	local SSS = game:GetService("ServerScriptService")
	local SPS = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	local Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")

	patch(SSS:FindFirstChild("EventsServer"), {
		{ "THE KI RIFT IS OPEN", "THE TIME CHAMBER IS OPEN" },
		{ "Step onto the platform for Rift Luck", "Enter the portal - 1 day outside = 1 year inside" },
		{ "Step onto its platform for ", "Enter its portal! Bonus: " },
		{ "The Ki Rift has closed.", "The Time Chamber door has closed." },
		{ "Ki Rift", "Time Chamber" },
		{ "Rift Luck", "Chamber Luck" },
	})
	patch(SPS and SPS:FindFirstChild("EventsUI"), {
		{ "Ki Rift", "Time Chamber" },
		{ "Rift Luck", "Chamber Luck" },
	})
	patch(Shared and Shared:FindFirstChild("QuestConfig"), {
		{ "Rift Walker", "Chamber Walker" },
		{ "The Ki Rift opens now and then. Step onto it and soak up some Rift Luck.",
		  "The Time Chamber opens now and then. Step through its door - a day outside is a year inside!" },
		{ "Ki Rift", "Time Chamber" },
		{ "Rift Luck", "Chamber Luck" },
	})

	-- xəritədəki başlıq
	local rift = workspace:FindFirstChild("Expansion") and workspace.Expansion:FindFirstChild("EventPlaces")
		and workspace.Expansion.EventPlaces:FindFirstChild("KiRift")
	local core = rift and rift:FindFirstChild("RiftCore")
	local label = core and core:FindFirstChild("Label")
	if label then
		for _, t in ipairs(label:GetDescendants()) do
			if t:IsA("TextLabel") and t.Text == "Ki Rift" then t.Text = "Time Chamber" end
		end
	end
end
