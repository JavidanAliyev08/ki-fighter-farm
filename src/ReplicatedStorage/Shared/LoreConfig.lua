-- ModuleScript: ReplicatedStorage/Shared/LoreConfig
-- Index lore kartları (IndexUI.client.lua): kəşf edilmiş fighterin kartına klik -> saga + qısa hekayə + fakt.
-- Açar = GameConfig fighter id-si (göstərilən ad Dragon Ball personajıdır). Mətnlər orijinaldır (sitat deyil).
local L = {}

L.ById = {
	-- Common / Uncommon / Rare -------------------------------------------------
	KidKairo = { saga = "Dragon Ball", text = "Launch changes personality with every sneeze: sweet one moment, a trigger-happy outlaw the next.", fact = "Blonde Launch is the one who carries the machine gun." },
	MonkRin = { saga = "Cell Saga", text = "Mr. Satan claims every great victory as his own, and the world believes him.", fact = "He is the official 'savior' after the Cell Games." },
	DesertYaro = { saga = "Dragon Ball", text = "Oolong is a shapeshifting pig who can only hold a new form for five minutes.", fact = "His wish to Shenron was famously... underwear." },
	ShellSage = { saga = "Dragon Ball", text = "Puar is Yamcha's loyal shapeshifting friend and never leaves his side.", fact = "Puar went to the same shapeshifting school as Oolong." },
	ScoutTrooper = { saga = "Dragon Ball", text = "Emperor Pilaf dreams of world domination but his plans always fall apart.", fact = "He was the first villain to chase the Dragon Balls." },
	TenraThreeEye = { saga = "Dragon Ball", text = "Chi-Chi fights as fiercely for her family as any warrior fights in battle.", fact = "She married Goku at the 23rd World Martial Arts Tournament." },
	SproutGrunt = { saga = "Dragon Ball", text = "Master Roshi, the Turtle Hermit, invented the Kamehameha after 50 years of training.", fact = "He has entered the Tournament of Power at over 300 years old." },
	CloudKairo = { saga = "Dragon Ball", text = "Chiaotzu is Tien's tiny best friend with powerful telekinesis.", fact = "He cannot be wished back by Earth's Dragon Balls twice." },
	HiddenKid = { saga = "Frieza Saga (Trunks arc)", text = "Future Trunks traveled back in time to warn the heroes about the Androids.", fact = "He sliced Mecha Frieza apart within seconds of arriving." },
	ShellSageMax = { saga = "Frieza Saga", text = "Recoome of the Ginyu Force loves posing almost as much as fighting.", fact = "His Eraser Gun nearly wiped out Gohan and Krillin." },
	LittleChao = { saga = "Buu Saga", text = "Videl, daughter of Mr. Satan, learned to fly from Gohan.", fact = "She later becomes Gohan's wife and Pan's mother." },
	RakkusRaider = { saga = "Dragon Ball", text = "Yajirobe lives at Korin Tower and is always the one who brings the Senzu Beans.", fact = "He cut off Great Ape Vegeta's tail." },
	BrutusBrute = { saga = "Saiyan Saga", text = "Saibamen sprout from the ground and explode on contact.", fact = "One of them took down Yamcha in a single self-destruct." },
	ZorrikVain = { saga = "Dragon Ball", text = "Yamcha started as a desert bandit and became a Z Fighter.", fact = "His Wolf Fang Fist is his signature technique." },
	DodrakBrute = { saga = "Dragon Ball", text = "Krillin is Goku's best friend and the strongest human on Earth for years.", fact = "He invented the Destructo Disc, which can cut almost anything." },
	CaptainGirr = { saga = "Dragon Ball", text = "Tien Shinhan, the three-eyed warrior, can split into four copies of himself.", fact = "His Neo Tri-Beam held back Semi-Perfect Cell." },
	CrimsonKairo = { saga = "Frieza Saga", text = "Burter boasts he is the fastest in the universe.", fact = "Vegeta disagreed - with a punch." },
	PrinceVexar = { saga = "Frieza Saga", text = "Guldo of the Ginyu Force can freeze time by holding his breath.", fact = "He is the smallest Ginyu Force member." },
	MoonbeastVexar = { saga = "Frieza Saga", text = "Jeice is the Ginyu Force's red-skinned sharpshooter.", fact = "His Crusher Ball is a fiery ki blast." },
	ZarkonFirst = { saga = "Frieza Saga", text = "Cui is one of Frieza's soldiers and an old rival of Vegeta.", fact = "Vegeta finished him with a single blast." },
	-- Epic / Legendary ---------------------------------------------------------
	RukkoHeavy = { saga = "Saiyan Saga", text = "Raditz, Goku's older brother, arrived to reveal that Goku is a Saiyan.", fact = "His defeat cost Goku his first life." },
	GlimFreezer = { saga = "Saiyan Saga", text = "Nappa is Vegeta's massive partner and a Saiyan elite.", fact = "He grows Saibamen and loves to cause destruction." },
	UnitNineteen = { saga = "Frieza Saga", text = "Dodoria is one of Frieza's top henchmen.", fact = "He destroyed Bardock's team in the past." },
	UnitTwenty = { saga = "Frieza Saga", text = "Zarbon is Frieza's elegant henchman who hides a monstrous form.", fact = "He beat Vegeta once on Namek." },
	UnitSeventeen = { saga = "Saiyan Saga", text = "Goku learned the Kaioken from King Kai to multiply his power.", fact = "He used Kaioken x4 against Vegeta's Galick Gun." },
	UnitEighteen = { saga = "Saiyan Saga", text = "Vegeta, Prince of all Saiyans, came to Earth seeking the Dragon Balls.", fact = "His scouter reading of Goku started the 'over 9000' legend." },
	AscendedKairo = { saga = "Frieza Saga", text = "Captain Ginyu can swap bodies with his opponents.", fact = "He ended up trapped in a frog's body." },
	AscendedVexar = { saga = "Frieza Saga", text = "Nail is a Namekian warrior who guarded Guru.", fact = "He fused with Piccolo, making him much stronger." },
	SuperVexar = { saga = "Android Saga", text = "Android 19 absorbs energy through his hands.", fact = "Vegeta's first Super Saiyan debut ended him." },
	ZarkonFinal = { saga = "Dragon Ball", text = "Piccolo began as Goku's enemy and became Gohan's mentor.", fact = "He sacrificed himself to protect Gohan from Nappa." },
	PerfectHexis = { saga = "Frieza Saga", text = "Frieza in his final form is the emperor of the universe.", fact = "He destroyed Planet Vegeta out of fear of a Super Saiyan." },
	-- Mythic --------------------------------------------------------------------
	RivenBlade = { saga = "Bardock Special", text = "Bardock, Goku's father, saw visions of the future before Frieza struck.", fact = "He faced Frieza alone to save his planet." },
	AscendedIIKael = { saga = "Android Saga", text = "Android 18 is a cyborg who later married Krillin.", fact = "She has infinite energy and never tires." },
	UnleashedKael = { saga = "Frieza Saga", text = "Goku awakened Super Saiyan on Namek after Krillin's death.", fact = "This was the legendary transformation Frieza feared." },
	AscendedIIKairo = { saga = "Android Saga", text = "Android 20 is Dr. Gero, who turned himself into an android.", fact = "He created Androids 16, 17, 18, and Cell." },
	AscendedIIIKairo = { saga = "Android Saga", text = "Android 17 later became a park ranger.", fact = "He was the final survivor of the Tournament of Power." },
	CorruptVexar = { saga = "Cell Saga", text = "Android 16 is a gentle giant who loves nature.", fact = "His words gave Gohan the will to go Super Saiyan 2." },
	SuperBubbo = { saga = "Cell Saga", text = "Super Vegeta trained in the Hyperbolic Time Chamber.", fact = "He let Cell become perfect just for a better fight." },
	KidBubbo = { saga = "Buu Saga", text = "Gotenks is the fusion of Goten and Trunks.", fact = "He was the youngest fighter to reach Super Saiyan 3." },
	AscendedIIVexar = { saga = "Buu Saga", text = "Goten and Kid Trunks could turn Super Saiyan while still little kids.", fact = "They learned the Fusion Dance from Goku and Piccolo to fight Buu." },
	Vexkai = { saga = "Cell Saga", text = "Perfect Cell has the genes of the greatest fighters.", fact = "He hosted his own tournament, the Cell Games." },
	Kairex = { saga = "Buu Saga", text = "Majin Vegeta let Babidi control him to fight Goku.", fact = "He sacrificed himself to stop Majin Buu." },
	-- Divine --------------------------------------------------------------------
	FlameDivineKairo = { saga = "Buu Saga", text = "Super Saiyan 3 Goku has long hair and huge power.", fact = "It drains so much energy that Goku cannot hold it long." },
	SuperVexkai = { saga = "Cell Saga", text = "Teen Gohan's Super Saiyan 2 defeated Perfect Cell.", fact = "He was only 11 years old." },
	FlameDivineVexar = { saga = "Buu Saga", text = "Ultimate Gohan had his hidden power unlocked by Old Kai.", fact = "The ritual took many hours of dancing and chanting." },
	GoldenZarkon = { saga = "Buu Saga", text = "Super Buu absorbed Gohan to gain even more power.", fact = "He absorbed Goten, Trunks, and Piccolo too." },
	VossAssassin = { saga = "Buu Saga", text = "Kid Buu is pure chaos and Majin Buu's most dangerous form.", fact = "A Spirit Bomb from everyone on Earth finished him." },
	ToppGuard = { saga = "Buu Saga", text = "Dabura is the King of the Demon Realm.", fact = "His spit turns people into stone." },
	AzureKairex = { saga = "Super Hero", text = "Orange Piccolo appears after Shenron unlocks Piccolo's potential.", fact = "He grew into a giant to fight Cell Max." },
	DyzSwift = { saga = "Battle of Gods", text = "Super Saiyan God Goku was born from a ritual of six Saiyans.", fact = "He fought Beerus to save Earth." },
	LordBast = { saga = "Resurrection 'F'", text = "Golden Frieza trained for only four months to reach this form.", fact = "Before that, he had never trained a day in his life." },
	WhelAttendant = { saga = "Universe 6 Saga", text = "Hit is a legendary assassin who can skip time.", fact = "He fought Goku in the Universe 6 tournament." },
	SSJ4Vegeta = { saga = "Dragon Ball GT", text = "Super Saiyan 4 Vegeta has red fur and a Great Ape's power.", fact = "Bulma's machine helped him reach this form." },
	JornTitan = { saga = "Universe Survival Saga", text = "Kefla is the Potara fusion of Caulifla and Kale.", fact = "She fought Ultra Instinct Goku." },
	JanembaDivine = { saga = "Fusion Reborn", text = "Janemba is a demon born from evil spirits.", fact = "It took Gogeta to stop him." },
	-- Secret --------------------------------------------------------------------
	AzureCrimsonKairo = { saga = "Universe Survival Saga", text = "Toppo awakened God of Destruction mode in the Tournament of Power.", fact = "He is the candidate for the next God of Destruction of Universe 11." },
	SilverSignKairo = { saga = "Future Trunks Saga", text = "Super Saiyan Blue Vegito is the Potara fusion of Goku and Vegeta.", fact = "The fusion wore off far too early." },
	SilverInstinctKairo = { saga = "Universe Survival Saga", text = "Jiren is the strongest mortal of Universe 11.", fact = "He believes strength is the only thing you can trust." },
	BrakkBerserker = { saga = "Dragon Ball Super: Broly", text = "Super Saiyan Blue Gogeta defeated Broly.", fact = "He was formed with the Fusion Dance, not Potara." },
	OzarPrime = { saga = "Universe Survival Saga", text = "Goku mastered Ultra Instinct in the Tournament of Power.", fact = "Even gods have trouble mastering it." },
	BeastKael = { saga = "Super Hero / Granolah", text = "Ultra Ego Vegeta grows stronger with every hit he takes.", fact = "He trained this form with Beerus." },
	AzureVexar = { saga = "Future Trunks Saga", text = "Fused Zamasu is the immortal fusion of Zamasu and Goku Black.", fact = "He wanted to erase all mortals." },
	EgoVexar = { saga = "Super (manga)", text = "Black Frieza trained in the Hyperbolic Time Chamber for 10 years.", fact = "He defeated Goku and Vegeta in a single strike." },
	AzureVexkai = { saga = "Super Hero", text = "Beast Gohan unlocked his true potential after Piccolo was in danger.", fact = "He beat Cell Max." },
	-- Fusion (FusionConfig) -----------------------------------------------------
	Tiencha = { saga = "What if?", text = "Tiencha is what Tien and Yamcha could be as one fighter.", fact = "He only exists in video games." },
	Gokule = { saga = "What if?", text = "Gokule mixes Goku's power with Mr. Satan's showmanship.", fact = "He only exists in video games." },
	PiccoloNail = { saga = "Frieza Saga", text = "Nail gave Piccolo his power on Namek.", fact = "The fusion let Piccolo fight Frieza's second form as an equal." },
	SuperGogeta = { saga = "Fusion Reborn", text = "Super Gogeta is the Fusion Dance of Goku and Vegeta.", fact = "He beat Janemba in seconds." },
	SuperVegito = { saga = "Buu Saga", text = "Super Vegito is the Potara fusion of Goku and Vegeta.", fact = "He beat Super Buu even after being turned into candy." },
	VoidZarkon = { saga = "Battle of Gods", text = "Beerus is the God of Destruction of Universe 7.", fact = "He destroys planets when he is hungry or bored." },
}

function L.Get(id: string)
	return L.ById[id]
end

return L
