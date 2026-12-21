-- ModuleScript: ReplicatedStorage/Shared/Combat/Styles
-- 8 fight styles and which fighter uses which. One table per style; edit numbers here, no code change needed.
--   stance    pose fields that differ from the guard pose
--   sway / breath / bounce   how much the body moves while idle (1 = normal), chance to hop in place
--   idle      weights of FighterIdle actions
--   approach  "step" | "dash" | "blink" | "stay" (ranged)
--   light, hits   quick moves before the main hit and how many of them
--   main      moves for the main hit; shot = what a ranged main hit fires ("ball" "beam" "volley" "disc")
--   rate      move speed (1 = as written), trail = trail width
local Rig = require(script.Parent.Parent:WaitForChild("FighterRig"))
local V = Vector3.new

local Styles = {}

Styles.List = {
	Brawler = {
		stance = {}, sway = 1, breath = 1, bounce = 0.6,
		idle = { Combo = 30, Kick = 20, Shadowbox = 20, Taunt = 10, Stretch = 8, Flex = 6, PowerUp = 8, Look = 8 },
		approach = "step", light = { "Jab", "Cross", "FrontKick" }, hits = 2, main = { "Hook", "Uppercut", "RoundKick" }, rate = 1, trail = 0.5,
	},
	Speedster = {
		stance = { pel = V(0, -0.22, 0), pelR = V(0, -0.45, 0), chest = V(-0.22, 0.25, 0), head = V(0.16, 0.2, 0),
			uaR = V(0.2, 0, 0.3), laR = V(1.7, 0, -0.1), uaL = V(0.75, 0, -0.15), laL = V(1.2, 0, 0.1),
			fR = V(0.6, 0.85, 0.75), fL = V(-0.6, 0.65, -0.6) },
		sway = 0.8, breath = 1.5, bounce = 1,
		idle = { Hop = 26, Shadowbox = 22, Combo = 12, Look = 14, Kick = 14, Stretch = 8 },
		approach = "blink", light = { "Jab", "Cross", "FrontKick", "Jab" }, hits = 3, main = { "SpinKick", "RoundKick", "Cross" }, rate = 1.35, trail = 0.3,
	},
	Powerhouse = {
		stance = { pel = V(0, -0.35, 0), pelR = V(0, 0, 0), chest = V(0.04, 0, 0), head = V(-0.04, 0, 0),
			uaR = V(0.15, 0, 0.55), laR = V(0.8, 0, -0.1), uaL = V(0.15, 0, -0.55), laL = V(0.8, 0, 0.1),
			fR = V(1.0, 0.65, 0.1), fL = V(-1.0, 0.65, -0.1), frR = V(0, -0.35, 0), frL = V(0, 0.35, 0) },
		sway = 0.55, breath = 0.65, bounce = 0,
		idle = { CrossArms = 34, Knuckles = 20, Flex = 16, PowerUp = 14, Look = 10, Roar = 6 },
		approach = "step", light = {}, hits = 0, main = { "Haymaker", "Hammer", "Stomp", "Tackle" }, rate = 0.95, trail = 0.9,
	},
	KiMaster = {
		stance = { pel = V(0, -0.2, 0), pelR = V(0, -0.35, 0), chest = V(0, 0.2, 0), head = V(0.02, 0.15, 0),
			uaR = V(-0.2, 0, 0.3), laR = V(1.6, 0, -0.3), uaL = V(1.35, 0, 0.05), laL = V(0.35, 0, 0.1) },
		sway = 0.8, breath = 0.9, bounce = 0,
		idle = { KiWave = 18, Meditate = 18, Juggle = 26, PowerUp = 10, Look = 12, CrossArms = 10, Taunt = 6 },
		approach = "stay", light = { "KiShot" }, hits = 1, main = { "KiBeam", "KiVolley", "KiShot" }, shots = { KiBeam = "beam", KiVolley = "volley", KiShot = "ball" }, rate = 1.1, trail = 0.4,
	},
	Swordsman = {
		stance = { pel = V(0, -0.4, 0), pelR = V(0, -0.4, 0), chest = V(-0.08, -0.1, 0), head = V(0.06, 0.45, 0),
			uaR = V(0.45, 0, 0.35), laR = V(1.0, 0, 0), uaL = V(0.5, 0, 0.25), laL = V(1.5, 0, 0.5),
			fR = V(0.8, 0.65, 0.7), fL = V(-0.6, 0.65, -0.55) },
		sway = 0.7, breath = 0.8, bounce = 0,
		idle = { BladeCheck = 34, SwordForm = 26, Look = 16, Stretch = 8, CrossArms = 8, Meditate = 8 },
		approach = "dash", light = { "SlashUp" }, hits = 1, main = { "SlashDown", "Thrust", "SlashUp" }, rate = 1.1, trail = 1.6, blade = true,
	},
	Trickster = {
		stance = { pel = V(0.1, -0.12, 0), pelR = V(0, 0.15, 0.05), chest = V(0.05, -0.1, -0.1), head = V(0.05, 0.1, 0.18),
			uaR = V(0.3, 0, 0.5), laR = V(1.9, 0, 0.2), uaL = V(0.1, 0, -0.45), laL = V(1.1, 0, 0.6),
			fR = V(0.6, 0.65, 0.1), fL = V(-0.6, 0.65, -0.2) },
		sway = 1.5, breath = 1.2, bounce = 0.4,
		idle = { Juggle = 24, Laugh = 26, Look = 18, Taunt = 14, Hop = 10, Stretch = 8 },
		approach = "blink", light = { "FrontKick", "KiShot" }, hits = 1, main = { "DoublePalm", "KiVolley", "Uppercut" }, shots = { KiVolley = "volley", KiShot = "ball" }, rate = 1.15, trail = 0.4,
	},
	Beast = {
		stance = { pel = V(0, -0.95, 0), pelR = V(-0.15, 0, 0), chest = V(-0.45, 0, 0), head = V(0.5, 0, 0),
			uaR = V(0.7, 0, 0.55), laR = V(0.9, 0, 0.1), uaL = V(0.7, 0, -0.55), laL = V(0.9, 0, -0.1),
			fR = V(0.95, 0.65, 0.35), fL = V(-0.95, 0.65, -0.35) },
		sway = 1.4, breath = 1.4, bounce = 0,
		idle = { Prowl = 34, Roar = 24, Look = 16, Claws = 18, PowerUp = 8 },
		approach = "dash", light = { "ClawR", "ClawL" }, hits = 2, main = { "ClawR", "Hammer", "Tackle" }, rate = 1.15, trail = 0.7,
	},
	Divine = {
		stance = { pel = V(0, 0.45, 0), pelR = V(0, 0, 0), chest = V(0.03, 0, 0), head = V(-0.1, 0, 0),
			uaR = V(0.05, 0, 0.32), laR = V(0.3, 0, 0), uaL = V(0.05, 0, -0.32), laL = V(0.3, 0, 0),
			fR = V(0.4, 0.95, 0.25), fL = V(-0.4, 1.15, -0.05), frR = V(-0.5, 0, 0), frL = V(-0.6, 0, 0) },
		sway = 0.4, breath = 0.6, bounce = 0, hover = 0.16,
		idle = { CrossArms = 22, HandsBack = 30, Meditate = 24, Look = 12, Juggle = 12 },
		approach = "stay", light = {}, hits = 0, main = { "Point", "KiShot", "DoublePalm" }, shots = { Point = "pulse", KiShot = "ball", DoublePalm = "pulse" }, rate = 1, trail = 0.4,
	},
}
for id, s in pairs(Styles.List) do (s :: any).id = id end

local BY_STYLE = {
	Brawler = { "MonkRin", "TenraThreeEye", "LittleChao", "RukkoHeavy", "UnitTwenty", "AscendedVexar", "RivenBlade", "UnitSeventeen", "UnleashedKael", "SuperVexkai", "Kairex", "FlameDivineKairo", "Gokule" },
	Speedster = { "ZorrikVain", "CrimsonKairo", "MoonbeastVexar", "AscendedIIVexar", "AscendedIIKael", "WhelAttendant", "JornTitan", "OzarPrime", "SuperGogeta" },
	Powerhouse = { "GlimFreezer", "UnitNineteen", "ShellSageMax", "SuperVexar", "CorruptVexar", "FlameDivineVexar", "AzureKairex", "SilverInstinctKairo" },
	KiMaster = { "SproutGrunt", "DodrakBrute", "CaptainGirr", "ZarkonFirst", "UnitEighteen", "ZarkonFinal", "AscendedIIIKairo", "PerfectHexis", "SuperBubbo", "Vexkai", "LordBast", "Tiencha", "PiccoloNail" },
	Swordsman = { "RakkusRaider", "HiddenKid", "ToppGuard", "SilverSignKairo", "SuperVegito" },
	Trickster = { "KidKairo", "DesertYaro", "ShellSage", "ScoutTrooper", "CloudKairo", "PrinceVexar", "AscendedKairo", "AscendedIIKairo", "KidBubbo" },
	Beast = { "BrutusBrute", "GoldenZarkon", "VossAssassin", "SSJ4Vegeta", "JanembaDivine", "AzureVexkai" },
	Divine = { "DyzSwift", "AzureVexar", "AzureCrimsonKairo", "BeastKael", "BrakkBerserker", "EgoVexar", "VoidZarkon" },
}
Styles.ByFighter = {} :: { [string]: string }
for style, ids in pairs(BY_STYLE) do
	for _, id in ipairs(ids) do Styles.ByFighter[id] = style end
end

function Styles.Of(fighterId: string?)
	return Styles.List[Styles.ByFighter[fighterId or ""] or "Brawler"]
end

-- living stance: breathing, weight shift, shoulder roll on top of the style's stance. ph = per-fighter phase
function Styles.Pose(style, t: number, ph: number, hop: boolean?)
	local p = Rig.GuardPose()
	for k, v in pairs(style.stance) do p[k] = v end
	local s = style.sway
	local tb = t * style.breath
	local br = math.sin(tb * 2.1 + ph) -- breath
	local sway = math.sin(t * 1.15 + ph) * s -- weight from foot to foot
	local sway2 = math.sin(t * 2.3 + ph * 1.7) * s
	local roll = math.sin(t * 1.6 + ph * 0.6) * s
	local lift = hop and math.abs(math.sin(t * 4.2 + ph)) * 0.16 or math.abs(sway) * 0.05
	if style.hover then
		lift = math.sin(t * 1.3 + ph) * style.hover
		p.fR += V(0, lift, 0)
		p.fL += V(0, lift, 0)
	end
	p.pel += V(sway * 0.16, br * 0.04 + lift - math.abs(sway) * 0.06, sway2 * 0.04)
	p.pelR += V(0, sway * 0.12, -sway * 0.06)
	p.chest += V(br * 0.04 + sway2 * 0.03, -sway * 0.1 + roll * 0.08, sway * 0.09)
	p.head += V(-br * 0.02 + math.sin(t * 0.9 + ph) * 0.05, math.sin(t * 0.45 + ph) * 0.18 + sway * 0.08, -sway * 0.06)
	p.uaR += V(br * 0.05 + roll * 0.08, 0, math.sin(t * 1.4 + ph) * 0.06)
	p.uaL += V(br * 0.05 - roll * 0.08, 0, -math.sin(t * 1.25 + ph) * 0.06)
	p.laR += V(math.sin(t * 1.9 + ph) * 0.12 * s, 0, 0)
	p.laL += V(math.sin(t * 1.7 + ph + 1) * 0.12 * s, 0, 0)
	if not style.hover then
		local step = math.sin(t * 0.55 + ph) * s
		p.fL += V(0, math.max(0, math.sin(t * 2.3 + ph)) * 0.08 * math.max(0, step), step * 0.08)
		p.fR += V(0, math.max(0, -math.sin(t * 2.3 + ph)) * 0.08 * math.max(0, -step), -step * 0.06)
	end
	return p
end

return Styles
