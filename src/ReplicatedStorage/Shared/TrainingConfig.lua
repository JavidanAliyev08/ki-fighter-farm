-- ModuleScript: ReplicatedStorage/Shared/TrainingConfig
-- Training Yard (workspace...TrainingDojo): oyunçu 3 fighter seçir, onlar dummy-lərin qarşısında məşq edir
-- və oyunçu oyunda olduqca çox az Zenkai XP qazanır (AFK yeri). Tower-dən xeyli zəifdir.
-- Data: data.Training = { ["1"] = uid, ["2"] = uid, ["3"] = uid }
local Training = {}

Training.Slots = 3
Training.Interval = 30 -- saniyə: hər Interval-da bir dəfə XP verilir
Training.XPPerTick = 64 -- baza XP / Interval (köhnə: 16; Tower döyüşü ~10-40 XP / bir neçə saniyə)
Training.MaxZenkai = 20 -- Training fighteri bu Zenkai səviyyəsinə qədər qaldırır (FighterMax ilə eyni)

-- Bir fighterin bir tick-də aldığı XP (tree = data.Zenkai.Tree)
function Training.TickXP(xpMult: number?, variantXP: number?, traitXP: number?): number
	return math.max(1, math.floor(Training.XPPerTick * (xpMult or 1) * (variantXP or 1) * (traitXP or 1)))
end

return Training
