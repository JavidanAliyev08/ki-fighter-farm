-- MÜVƏQQƏTİ export: Studio skriptlərinin mənbəyini log-a yazır (sonra çıxarılacaq). Heç nə dəyişmir.
return function()
	local tag = "[EXP " .. os.time() .. "]"
	-- adında "Conveyor" olan bütün skriptlər (src-də olmayan ConveyorServer və s.)
	local targets = {}
	for _, svc in ipairs({ game:GetService("ServerScriptService"), game:GetService("ServerStorage"), game:GetService("ReplicatedStorage"), workspace }) do
		for _, d in ipairs(svc:GetDescendants()) do
			if d:IsA("LuaSourceContainer") and string.find(string.lower(d.Name), "conveyor", 1, true) then
				table.insert(targets, d:GetFullName())
			end
		end
	end
	for _, path in ipairs(targets) do
		local inst = game
		for part in path:gmatch("[^%.]+") do
			inst = inst and inst:FindFirstChild(part)
		end
		if inst then
			local n = 0
			for line in (inst.Source .. "\n"):gmatch("(.-)\n") do
				n += 1
				print(tag .. "|" .. path .. "|" .. n .. "|" .. line)
			end
		else
			print(tag .. "|MISSING|" .. path)
		end
	end
	print(tag .. "|DONE")
end
