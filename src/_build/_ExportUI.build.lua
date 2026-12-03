-- MÜVƏQQƏTİ export: ClientUI mənbəyini log-a yazır (sonra çıxarılacaq). Heç nə dəyişmir.
return function()
	local tag = "[EXP " .. os.time() .. "]"
	local path = "StarterPlayer.StarterPlayerScripts.ClientUI"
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
	print(tag .. "|DONE")
end
