-- ModuleScript: ReplicatedStorage/Shared/TimeChamberConfig
-- Hyperbolic Time Chamber: "1 day outside = 1 year inside". Oyunçu otaqda olduqca (player attr InTimeChamber)
-- hər YearSeconds real saniyə = 1 il: seçilmiş 2 fighter (lore: eyni vaxtda yalnız 2 nəfər) böyük Zenkai XP alır
-- və item.htcY (Time Chamber ili) yığır. King Kai Evolution bu illəri tələb edir və xərcləyir (EvolutionConfig.Cost years).
-- Data: data.Chamber = { ["1"] = uid, ["2"] = uid }. Server: GameServer chamberTick / Actions.ChamberSet, UI: TimeChamber.client.lua.
local C = {}

C.Slots = 2
C.YearSeconds = 120 -- real saniyə = 1 il (qapı 6 dəq açıqdır -> bir girişdə ~3 il)
C.XPPerYear = 1280 -- baza Zenkai XP / il (Training Yard: 64 / 30 san = 128 / dəq -> ~5x)
C.MaxYears = 999

function C.YearXP(xpMult: number?, variantXP: number?, traitXP: number?): number
	return math.max(1, math.floor(C.XPPerYear * (xpMult or 1) * (variantXP or 1) * (traitXP or 1)))
end

return C
