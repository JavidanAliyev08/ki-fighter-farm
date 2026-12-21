-- ModuleScript: ReplicatedStorage/Shared/MentorConfig
-- Mentor ipuçları (MentorTips.client.lua): girişdən bir az sonra salam, sonra hər Every saniyədən bir ipucu.
-- Hər ipucu = { by = mentor açarı, line = xarakterə uyğun qısa söz, tip = oyun məsləhəti, need = şərt (istəyə görə) }.
-- Mətnlər orijinaldır (serialdan sitat deyil). Settings: VisualSettings "MentorTips".
local M = {}

M.FirstDelay = 25   -- girişdən sonra ilk salam (saniyə)
M.Every = 420       -- sonrakı ipuçları arası (7 dəqiqə)
M.ShowTime = 14     -- kart ekranda qalma müddəti

M.Mentors = {
	Roshi = { name = "Master Roshi", icon = "🐢", color = Color3.fromRGB(255, 170, 60) },
	Goku = { name = "Goku", icon = "🥋", color = Color3.fromRGB(255, 140, 40) },
	Vegeta = { name = "Vegeta", icon = "👑", color = Color3.fromRGB(80, 130, 255) },
	Piccolo = { name = "Piccolo", icon = "🟢", color = Color3.fromRGB(90, 220, 110) },
	Orun = { name = "Master Orun", icon = "🐏", color = Color3.fromRGB(255, 196, 92) },
	KingKai = { name = "King Kai", icon = "🪐", color = Color3.fromRGB(120, 200, 255) },
	Bulma = { name = "Bulma", icon = "🔧", color = Color3.fromRGB(80, 220, 230) },
	Whis = { name = "Whis", icon = "🔱", color = Color3.fromRGB(170, 140, 255) },
	Krillin = { name = "Krillin", icon = "🌀", color = Color3.fromRGB(255, 210, 120) },
}

-- giriş salamı (gündə birinci giriş fərqi yoxdur, hər girişdə bir dəfə)
M.Greetings = {
	{ by = "Roshi", line = "Ho ho! Back for more training, young one?", tip = "Open capsules, place fighters on your pads and collect Ki every second." },
	{ by = "Goku", line = "Hey! I was hoping someone strong would show up!", tip = "Climb the Tenkaichi Budokai - every win pays Ki, even on floors you already cleared." },
	{ by = "Krillin", line = "Oh good, you're here! Things have been quiet...", tip = "Check the Events panel on the right - bosses and raids give the best rewards." },
}

-- need: "lowPower" (PowerLevel < 20K), "midPower" (20K..50M), "highPower" (> 50M)
M.Tips = {
	{ by = "Roshi", line = "Work hard, study well, eat and sleep plenty!", tip = "Level up your strongest fighters first - Power grows 25% per level.", need = "lowPower" },
	{ by = "Roshi", line = "A true martial artist never stops learning.", tip = "Every 10 different fighters you discover gives +10% Ki for good. Check the Index!" },
	{ by = "Goku", line = "Training's more fun when the enemy is tough!", tip = "In the Budokai, pick a floor your strongest fighter can win alone - no knockouts, fast Ki." },
	{ by = "Goku", line = "You can fly too, you know!", tip = "Press F to fly (Space up, Ctrl down, R boost, Q dash). Great for dodging boss attacks." },
	{ by = "Vegeta", line = "Hmph. Your power level is pathetic... for now.", tip = "Press T to read anyone's power level with your Scouter.", need = "lowPower" },
	{ by = "Vegeta", line = "A Saiyan's pride is earned in battle.", tip = "Rankings rerolls (Rankings shop) multiply both Ki and Power - aim for S and above." },
	{ by = "Vegeta", line = "Don't you dare lose to that brute Broly.", tip = "Broly awakens every 40 minutes. Join from the Events panel and dodge his attacks.", need = "midPower" },
	{ by = "Piccolo", line = "Focus. Your fighters need discipline.", tip = "The Training Yard gives Zenkai XP even while you do other things. Fill all 3 mats." },
	{ by = "Orun", line = "Come to the Lookout. I'll teach you something useful.", tip = "Kami's Lookout floats above the Celestial Isle - step on the golden pad. Master Orun teaches the Fusion Dance there." },
	{ by = "Piccolo", line = "Weighted clothing builds strength.", tip = "Gravity Dome boosts your Ki for a while - upgrade it in Bulma's Gravity Room." },
	{ by = "KingKai", line = "Heh heh... want to learn a real technique?", tip = "Visit King Kai's planet to learn Kaioken - a short burst of huge Power." },
	{ by = "KingKai", line = "Fighters can grow into their true forms!", tip = "King Kai Evolution turns a fighter into its next form. Collect items from Budokai bosses." },
	{ by = "Bulma", line = "Need a gadget? I've got one for everything!", tip = "The Dragon Radar points to the nearest Dragon Ball. Gather 7 and summon Shenron!" },
	{ by = "Bulma", line = "Capsule Corp tech is the best in the world!", tip = "Five of the same fighter and variant fuse into a better variant (Shiny, Golden, Cosmic...)." },
	{ by = "Whis", line = "Oh my, you're rather slow, aren't you?", tip = "Inside the Time Chamber one year passes in minutes - perfect for Zenkai and evolutions.", need = "midPower" },
	{ by = "Whis", line = "Even gods respect proper preparation.", tip = "Weapons from the stall boost Power and Ki. Rare ones restock every 15 minutes." },
	{ by = "Whis", line = "Goku Black is no ordinary opponent.", tip = "Goku Black needs 7 Dragon Balls at the altar. Bring friends - he grows stronger with every kill.", need = "highPower" },
	{ by = "Krillin", line = "Running away is a valid strategy too!", tip = "Out of fighters in the Budokai? A Senzu Bean heals every knocked-out fighter at once." },
	{ by = "Krillin", line = "I took a nap and came back rich!", tip = "You earn a part of your Ki while offline - collect it when you return." },
	{ by = "Roshi", line = "Traits make even a humble fighter special.", tip = "Trait Shards from Budokai wins reroll a fighter's trait at the Trait shop." },
}

function M.Allowed(need: string?, power: number): boolean
	if need == "lowPower" then return power < 20_000 end
	if need == "midPower" then return power >= 20_000 and power <= 50_000_000 end
	if need == "highPower" then return power > 50_000_000 end
	return true
end

return M
