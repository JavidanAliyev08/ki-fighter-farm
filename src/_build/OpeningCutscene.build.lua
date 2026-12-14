-- Opening cutscene təmizliyi (edit mode build). Yeni intro səhnəsini, modelləri və işığı client özü qurur
-- (Shared/Cutscene/OpeningCutscene.lua), workspace-də heç nə lazım deyil. Bu build köhnə qalıqları silir:
--   ReplicatedFirst.LoadingCutscene, workspace.OpeningSet / CutsceneShots / KFF_ModelPreview,
--   köhnə modullar Shared.Cutscene.CutsceneCamera / CutsceneActors / CutsceneFx / CutsceneSubtitles.
-- Test: Admin Panel > "Opening cutscene" və ya require(Shared.Cutscene.OpeningCutscene).play({ startAt = 32 })
return function()
	local function kill(parent: Instance?, name: string)
		local o = parent and parent:FindFirstChild(name)
		if o then o:Destroy() end
	end
	kill(game:GetService("ReplicatedFirst"), "LoadingCutscene")
	for _, n in { "OpeningSet", "CutsceneShots", "KFF_ModelPreview" } do
		kill(workspace, n)
	end
	local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	local cs = shared and shared:FindFirstChild("Cutscene")
	for _, n in { "CutsceneCamera", "CutsceneActors", "CutsceneFx", "CutsceneSubtitles" } do
		kill(cs, n)
	end
end
