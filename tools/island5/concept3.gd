extends SceneTree
## Concept v3 of the island: wild coast, organic towns, packed. A drawing, not built.
##   godot --path <come-up> -s ~/come-up-map/concept3.gd
## Units are a 3072 frame; the island is 5 km: metres = units * K.

const K := 5120.0 / 3072.0
const S := 2200.0 / 3072.0
const TOP := 60.0
const SIDE := 420.0
const W := 2200
const H := 2200

var font: Font
var rng := RandomNumberGenerator.new()
var coast_px: PackedVector2Array
var zones := {}
var placed: Array[Rect2] = []
var layer := "game"
var relief_tex: ImageTexture
var bridge_count := 0
const HASH := 14.0

# --- Land and sea -----------------------------------------------------------------------------------

const COAST := [
	# Gull Peninsula
	Vector2(300, 230), Vector2(420, 180), Vector2(560, 230), Vector2(640, 420), Vector2(700, 640),
	# Gull Fjord
	Vector2(760, 790), Vector2(820, 600), Vector2(800, 350), Vector2(860, 200),
	Vector2(1100, 175), Vector2(1350, 135), Vector2(1550, 200),
	# Smugglers' Bay
	Vector2(1620, 300), Vector2(1650, 500), Vector2(1720, 630), Vector2(1820, 610), Vector2(1870, 450), Vector2(1900, 260),
	Vector2(2050, 200), Vector2(2250, 250),
	# The Cape arm, out and back
	Vector2(2450, 320), Vector2(2650, 240), Vector2(2800, 120), Vector2(2950, 80), Vector2(3035, 165),
	Vector2(2965, 265), Vector2(2830, 335), Vector2(2700, 440), Vector2(2570, 570), Vector2(2520, 710),
	# Cape Sound shore, Cape Heights
	Vector2(2620, 820), Vector2(2800, 850), Vector2(2955, 950), Vector2(2985, 1150), Vector2(2900, 1300),
	# East Bay
	Vector2(2780, 1350), Vector2(2600, 1385), Vector2(2480, 1480), Vector2(2500, 1625), Vector2(2650, 1700), Vector2(2860, 1715), Vector2(2985, 1850),
	# The city's peninsula
	Vector2(3010, 2100), Vector2(2995, 2450), Vector2(2955, 2750), Vector2(2880, 2905),
	Vector2(2700, 2960), Vector2(2450, 2995), Vector2(2250, 2950),
	# Vlna delta
	Vector2(2120, 2995), Vector2(2000, 3035), Vector2(1900, 2985),
	# Salt Inlet
	Vector2(1780, 2900), Vector2(1700, 2650), Vector2(1640, 2400), Vector2(1600, 2150), Vector2(1530, 1960),
	Vector2(1460, 1900), Vector2(1400, 1960), Vector2(1370, 2200), Vector2(1330, 2450), Vector2(1270, 2700), Vector2(1200, 2900),
	# Ember Sound
	Vector2(1000, 2880), Vector2(850, 2780), Vector2(700, 2660), Vector2(560, 2570), Vector2(400, 2570),
	# Lantern Spit, hooked
	Vector2(250, 2630), Vector2(120, 2710), Vector2(70, 2630), Vector2(180, 2510), Vector2(150, 2350),
	Vector2(90, 2200), Vector2(60, 2000), Vector2(150, 1880),
	# Hollow Bay
	Vector2(330, 1865), Vector2(480, 1785), Vector2(525, 1620), Vector2(440, 1470), Vector2(280, 1420), Vector2(120, 1465),
	Vector2(60, 1300), Vector2(95, 1100), Vector2(55, 900), Vector2(150, 780), Vector2(230, 690), Vector2(200, 500), Vector2(180, 350),
]
## Separate islands, outlines.
const ISLES := {
	"ember": [Vector2(260, 2860), Vector2(330, 2740), Vector2(480, 2760), Vector2(640, 2800), Vector2(760, 2880), Vector2(720, 3000),
		Vector2(560, 3045), Vector2(380, 3040), Vector2(270, 2980)],
	"gull": [Vector2(70, 80), Vector2(180, 50), Vector2(270, 100), Vector2(220, 170), Vector2(100, 165)],
	"rook": [Vector2(1490, 2985), Vector2(1540, 2960), Vector2(1580, 2990), Vector2(1540, 3025)],
	"key1": [Vector2(2950, 2980), Vector2(3010, 2950), Vector2(3050, 2990), Vector2(3000, 3030)],
	"key2": [Vector2(2820, 3020), Vector2(2880, 3005), Vector2(2900, 3050), Vector2(2840, 3060)],
	"seal": [Vector2(3030, 330), Vector2(3055, 320), Vector2(3060, 350), Vector2(3035, 360)],
	"monk": [Vector2(800, 1040), Vector2(830, 1030), Vector2(845, 1055), Vector2(815, 1070)],
}
const BEACHES := [
	[Vector2(1100, 175), Vector2(1350, 135), Vector2(1550, 200)],
	[Vector2(1720, 630), Vector2(1820, 610), Vector2(1870, 450)],
	[Vector2(2880, 2905), Vector2(2700, 2960), Vector2(2450, 2995), Vector2(2250, 2950)],
	[Vector2(1000, 2880), Vector2(850, 2780), Vector2(700, 2660)],
	[Vector2(1600, 2150), Vector2(1530, 1960), Vector2(1460, 1900)],
	[Vector2(330, 1865), Vector2(480, 1785), Vector2(525, 1620)],
	[Vector2(250, 2630), Vector2(120, 2710), Vector2(70, 2630)],
	[Vector2(2480, 1480), Vector2(2500, 1625), Vector2(2650, 1700)],
]
const CLIFFS := [
	[Vector2(180, 350), Vector2(300, 230), Vector2(420, 180), Vector2(560, 230)],
	[Vector2(2800, 120), Vector2(2950, 80), Vector2(3035, 165), Vector2(2965, 265)],
	[Vector2(2800, 850), Vector2(2955, 950), Vector2(2985, 1150), Vector2(2900, 1300)],
	[Vector2(150, 2350), Vector2(90, 2200), Vector2(60, 2000), Vector2(150, 1880)],
	[Vector2(640, 420), Vector2(700, 640)], [Vector2(820, 600), Vector2(800, 350)],
	[Vector2(60, 1300), Vector2(95, 1100), Vector2(55, 900)],
]
const CITY := Rect2(2300, 2250, 480, 480)
const AIRPORT := Rect2(2430, 1800, 450, 250)
const RIVER := [Vector2(2150, 690), Vector2(2120, 820), Vector2(2180, 960), Vector2(2120, 1100), Vector2(2200, 1220), Vector2(2060, 1390),
	Vector2(2130, 1580), Vector2(1960, 1780), Vector2(2010, 2050), Vector2(1920, 2300), Vector2(1880, 2560), Vector2(1960, 2800), Vector2(2000, 3030)]
const CREEKS := [[Vector2(800, 1135), Vector2(780, 950), Vector2(760, 800)], [Vector2(1300, 1250), Vector2(1450, 1150), Vector2(1600, 1180), Vector2(1750, 1120)],
	[Vector2(500, 1300), Vector2(420, 1450)]]
const LAKES := [[Vector2(2150, 520), 190.0, 140.0, -0.3], [Vector2(830, 1060), 150.0, 95.0, 0.2], [Vector2(1180, 1500), 26.0, 18.0, 0.0],
	[Vector2(2750, 1000), 40.0, 25.0, 0.5]]
const DESERT := [Vector2(150, 1880), Vector2(480, 1790), Vector2(650, 1720), Vector2(900, 1760), Vector2(1200, 1800), Vector2(1400, 1960),
	Vector2(1350, 2400), Vector2(1220, 2900), Vector2(1000, 2900), Vector2(700, 2660), Vector2(400, 2560), Vector2(60, 2650), Vector2(60, 2000)]
const FARMS := [Vector2(900, 1180), Vector2(1150, 1120), Vector2(1450, 1150), Vector2(1800, 1250), Vector2(1900, 1500), Vector2(1800, 1760),
	Vector2(1500, 1820), Vector2(1200, 1790), Vector2(950, 1700), Vector2(860, 1450)]
const MARSH := [Vector2(1720, 2560), Vector2(1880, 2480), Vector2(1960, 2650), Vector2(2080, 2900), Vector2(1950, 3000), Vector2(1800, 2920), Vector2(1700, 2700)]
const SALT_PAN := [Vector2(820, 2330), 220.0, 120.0, 0.15]
const MESAS := [[Vector2(560, 2300), 65.0], [Vector2(1250, 2480), 45.0], [Vector2(240, 2480), 50.0], [Vector2(1060, 2560), 70.0], [Vector2(520, 1960), 35.0],
	[Vector2(250, 2200), 45.0]]
const CRATER := [Vector2(400, 2290), 70.0]
const CANYON := [Vector2(640, 1760), Vector2(600, 1900), Vector2(680, 2050), Vector2(620, 2200), Vector2(700, 2350), Vector2(660, 2500)]
const LAVA := [[Vector2(500, 2880), Vector2(560, 2960), Vector2(600, 3030)], [Vector2(500, 2880), Vector2(400, 2950), Vector2(330, 3020)]]
const FORESTS := [
	[Vector2(2560, 560), Vector2(2700, 500), Vector2(2820, 560), Vector2(2800, 720), Vector2(2650, 760), Vector2(2560, 680)],
	[Vector2(100, 820), Vector2(350, 760), Vector2(640, 860), Vector2(680, 1000), Vector2(640, 1300), Vector2(520, 1400), Vector2(300, 1380), Vector2(110, 1250)],
	[Vector2(250, 300), Vector2(480, 260), Vector2(580, 480), Vector2(560, 700), Vector2(330, 720), Vector2(230, 520)],
	[Vector2(960, 760), Vector2(1250, 830), Vector2(1560, 780), Vector2(1600, 900), Vector2(1350, 980), Vector2(1080, 960), Vector2(930, 880)],
	[Vector2(1930, 300), Vector2(2080, 260), Vector2(2000, 420), Vector2(1960, 700), Vector2(1890, 600)],
	[Vector2(2330, 380), Vector2(2450, 360), Vector2(2480, 620), Vector2(2380, 760), Vector2(2300, 700)],
	[Vector2(2580, 860), Vector2(2700, 880), Vector2(2660, 1150), Vector2(2560, 1250), Vector2(2520, 1050)],
	[Vector2(1600, 1950), Vector2(1700, 1900), Vector2(1780, 2100), Vector2(1720, 2300), Vector2(1640, 2200)],
	[Vector2(320, 2800), Vector2(420, 2780), Vector2(400, 2900), Vector2(300, 2930)],
]
## Massifs: outline, summit, tint ("" green hills, "ash" volcano).
const MOUNTAINS := [
	[[Vector2(900, 330), Vector2(1100, 240), Vector2(1350, 230), Vector2(1560, 360), Vector2(1600, 620), Vector2(1480, 760), Vector2(1260, 800),
		Vector2(1020, 760), Vector2(880, 600)], Vector2(1220, 480), ""],
	[[Vector2(1600, 930), Vector2(1760, 880), Vector2(1850, 990), Vector2(1760, 1100), Vector2(1620, 1060)], Vector2(1730, 990), ""],
	[[Vector2(2560, 860), Vector2(2900, 880), Vector2(2950, 1150), Vector2(2780, 1290), Vector2(2600, 1240)], Vector2(2800, 1080), ""],
	[[Vector2(120, 860), Vector2(400, 820), Vector2(560, 950), Vector2(520, 1250), Vector2(300, 1350), Vector2(120, 1200)], Vector2(330, 1060), ""],
	[[Vector2(1900, 330), Vector2(2380, 300), Vector2(2470, 600), Vector2(2380, 800), Vector2(1950, 800)], Vector2(2150, 520), ""],
	[[Vector2(300, 250), Vector2(520, 230), Vector2(600, 480), Vector2(500, 650), Vector2(280, 600)], Vector2(420, 420), ""],
	[ISLES["ember"], Vector2(500, 2880), "ash"],
]
const VINEYARD := Rect2(2200, 1450, 170, 190)
const GOLF := [[Vector2(2850, 1150), Vector2(2900, 1250)], [Vector2(2920, 1000), Vector2(2900, 1120)], [Vector2(2700, 1200), Vector2(2800, 1260)]]

# --- Ways --------------------------------------------------------------------------------------------

const ROUTE1 := [Vector2(2450, 2250), Vector2(2370, 2050), Vector2(2360, 1780), Vector2(2300, 1520), Vector2(2330, 1250), Vector2(2400, 980),
	Vector2(2470, 800), Vector2(2400, 500), Vector2(2250, 330), Vector2(2050, 420), Vector2(1900, 700), Vector2(1740, 730), Vector2(1600, 620),
	Vector2(1560, 320), Vector2(1350, 210), Vector2(1100, 240), Vector2(880, 290), Vector2(600, 360), Vector2(450, 440), Vector2(260, 650),
	Vector2(220, 900), Vector2(190, 1150), Vector2(300, 1360), Vector2(560, 1420), Vector2(640, 1650), Vector2(520, 1900), Vector2(340, 2050),
	Vector2(500, 2160), Vector2(800, 2100), Vector2(960, 1990), Vector2(1160, 2060), Vector2(1370, 2200), Vector2(1630, 2230),
	Vector2(1820, 2290), Vector2(2050, 2350), Vector2(2300, 2450)]
const ROUTE2 := [Vector2(2400, 2730), Vector2(2200, 2700), Vector2(2000, 2620), Vector2(1880, 2480), Vector2(1760, 2300), Vector2(1650, 2080),
	Vector2(1520, 1850), Vector2(1390, 1650), Vector2(1300, 1400), Vector2(1310, 1150), Vector2(1450, 960), Vector2(1400, 820),
	Vector2(1500, 720), Vector2(1470, 580)]
const ROUTE2_N := [Vector2(1560, 430), Vector2(1580, 330)]
const ROADS := [
	[Vector2(1300, 1400), Vector2(1550, 1450), Vector2(1800, 1420), Vector2(2060, 1390), Vector2(2300, 1520)],
	[Vector2(1300, 1400), Vector2(1050, 1360), Vector2(820, 1330), Vector2(650, 1300), Vector2(560, 1420)],
	[Vector2(1310, 1150), Vector2(1500, 1110), Vector2(1650, 1080), Vector2(1900, 950), Vector2(2120, 790), Vector2(2400, 980)],
	[Vector2(1310, 1150), Vector2(1170, 990), Vector2(1050, 900)],
	[Vector2(820, 1330), Vector2(780, 1180), Vector2(680, 1020), Vector2(620, 820), Vector2(880, 290)],
	[Vector2(1300, 1400), Vector2(1200, 1600), Vector2(1110, 1780), Vector2(960, 1990)],
	[Vector2(960, 1990), Vector2(820, 2230), Vector2(640, 2450), Vector2(420, 2560), Vector2(220, 2600), Vector2(110, 2660)],
	[Vector2(960, 1990), Vector2(1050, 2300), Vector2(1100, 2600), Vector2(1000, 2840)],
	[Vector2(1370, 2200), Vector2(1300, 2500), Vector2(1220, 2820)],
	[Vector2(1550, 1450), Vector2(1700, 1650), Vector2(1560, 1820), Vector2(1520, 1850)],
	[Vector2(1800, 1420), Vector2(1750, 1700), Vector2(1960, 1900), Vector2(2150, 2100), Vector2(2300, 2350)],
	[Vector2(2060, 1390), Vector2(2150, 1150), Vector2(2120, 1050)],
	[Vector2(2360, 1780), Vector2(2470, 1640), Vector2(2560, 1560)],
	[Vector2(2370, 2050), Vector2(2650, 2080), Vector2(2900, 2080), Vector2(2950, 2400), Vector2(2780, 2500)],
	[Vector2(2780, 2650), Vector2(2900, 2800), Vector2(2700, 2900), Vector2(2450, 2930), Vector2(2250, 2880), Vector2(2150, 2780)],
	[Vector2(2400, 980), Vector2(2600, 1000), Vector2(2750, 940), Vector2(2900, 1050), Vector2(2850, 1250), Vector2(2700, 1330), Vector2(2560, 1560)],
	[Vector2(2400, 500), Vector2(2550, 420), Vector2(2700, 330), Vector2(2850, 210), Vector2(2970, 160)],
	[Vector2(2250, 330), Vector2(2060, 260), Vector2(1960, 320)],
	[Vector2(1600, 620), Vector2(1700, 500), Vector2(1680, 360)],
	[Vector2(1400, 820), Vector2(1300, 680), Vector2(1350, 560), Vector2(1230, 490)],
	[Vector2(450, 440), Vector2(380, 300), Vector2(330, 250)],
	[Vector2(190, 1150), Vector2(150, 1000)],
	[Vector2(1650, 1080), Vector2(1730, 990)],
	[Vector2(1700, 1650), Vector2(1900, 1700), Vector2(1960, 1900)],
	[Vector2(1050, 1360), Vector2(1000, 1550), Vector2(1110, 1780)],
	[Vector2(800, 2100), Vector2(700, 1900), Vector2(680, 1760)],
	[Vector2(340, 2050), Vector2(200, 2200), Vector2(160, 2450)],
	[Vector2(1880, 2480), Vector2(1840, 2700), Vector2(1880, 2880)],
	[Vector2(1630, 2230), Vector2(1660, 2400), Vector2(1700, 2600)],
	[Vector2(2120, 790), Vector2(1980, 760), Vector2(1900, 700)],
]
const TRACKS := [
	[Vector2(1110, 1780), Vector2(1300, 1800)], [Vector2(900, 1200), Vector2(980, 1080)], [Vector2(1550, 1450), Vector2(1600, 1250)],
	[Vector2(560, 1420), Vector2(450, 1250), Vector2(380, 1100), Vector2(330, 1060)], [Vector2(2250, 1450), Vector2(2330, 1650)],
	[Vector2(1050, 900), Vector2(1000, 600), Vector2(1100, 330), Vector2(1230, 490)], [Vector2(2970, 160), Vector2(3030, 170)],
	[Vector2(640, 2450), Vector2(820, 2330)], [Vector2(420, 2560), Vector2(400, 2290)], [Vector2(1220, 2820), Vector2(1050, 2720)],
	[Vector2(1840, 2700), Vector2(1700, 2850)], [Vector2(2150, 2780), Vector2(2050, 2900)], [Vector2(600, 2200), Vector2(680, 2050), Vector2(620, 1900)],
	[Vector2(880, 600), Vector2(900, 480)], [Vector2(1680, 360), Vector2(1760, 330)], [Vector2(2850, 1250), Vector2(2950, 1350)],
	[Vector2(460, 2790), Vector2(500, 2880)], [Vector2(150, 1000), Vector2(120, 1100)], [Vector2(1300, 1800), Vector2(1400, 1960)],
]
const RAIL := [Vector2(2520, 2250), Vector2(2400, 2120), Vector2(2280, 1820), Vector2(2240, 1500), Vector2(2160, 1250), Vector2(1900, 1180),
	Vector2(1620, 1260), Vector2(1350, 1380), Vector2(1170, 1560), Vector2(1100, 1760), Vector2(950, 1950), Vector2(700, 2040), Vector2(450, 2100)]
const TUNNELS := [[Vector2(1470, 580), Vector2(1560, 430)], [Vector2(560, 1420), Vector2(640, 1650)]]
const CABLE := [Vector2(1050, 900), Vector2(1220, 490)]
const FERRIES := [[Vector2(2450, 3000), Vector2(1800, 3060), Vector2(900, 3060), Vector2(700, 2990)], [Vector2(880, 260), Vector2(500, 120), Vector2(270, 110)],
	[Vector2(2560, 1560), Vector2(2750, 1500), Vector2(3030, 1500)], [Vector2(2450, 3000), Vector2(2900, 3060), Vector2(2990, 3000)]]
const BRIDGES := [[Vector2(860, 300), Vector2(590, 370), "Fjord Bridge"], [Vector2(1370, 2200), Vector2(1630, 2230), "Inlet Bridge"],
	[Vector2(2120, 1240), Vector2(2240, 1220), "Gorge Trestle"], [Vector2(1940, 2330), Vector2(2080, 2360), "Vlna Bridge"],
	[Vector2(1860, 2500), Vector2(1960, 2560), "Delta Bridge"], [Vector2(640, 2660), Vector2(600, 2780), "Ember Causeway"],
	[Vector2(1265, 2660), Vector2(1760, 2700), "Long Causeway"]]

# --- Towns and places --------------------------------------------------------------------------------

## Towns: centre, streets, houses per street, reach (units), seed.
const TOWNS := [
	[Vector2(1300, 1400), 6, 14, 95.0, 1], [Vector2(560, 1700), 5, 12, 80.0, 2], 	[Vector2(2390, 1560), 5, 11, 75.0, 4], [Vector2(2000, 800), 4, 10, 70.0, 5], 	[Vector2(1050, 900), 4, 8, 55.0, 7], [Vector2(2700, 2880), 4, 9, 55.0, 8], [Vector2(480, 2960), 3, 7, 45.0, 9],
	[Vector2(2160, 2350), 4, 9, 60.0, 10], [Vector2(2880, 2400), 3, 8, 50.0, 11], [Vector2(2600, 2150), 2, 6, 40.0, 12],
]
## Villages: centre, houses, seed.
const VILLAGES := [
	[Vector2(180, 1000), 10], [Vector2(780, 1180), 9], [Vector2(650, 1300), 10], [Vector2(1680, 1110), 7], [Vector2(1700, 1650), 10],
	[Vector2(1050, 1650), 8], [Vector2(690, 1800), 9], [Vector2(340, 2050), 9], [Vector2(640, 2440), 8], [Vector2(1520, 1840), 10],
	[Vector2(1250, 2300), 8], [Vector2(140, 2620), 6], [Vector2(2060, 280), 10], [Vector2(2080, 1390), 8],
	[Vector2(2150, 1060), 6], [Vector2(2700, 340), 9], [Vector2(2960, 170), 7], [Vector2(1400, 230), 8], [Vector2(1500, 960), 6],
	[Vector2(380, 330), 8], [Vector2(1720, 2280), 6], [Vector2(2300, 1720), 7],
]
const PLACES := [
	["THE SPIRE", Vector2(1345, 410), "mountain · 380 m", 2], ["GULL PENINSULA", Vector2(420, 560), "cliffs & pines", 2],
	["HOLLOW WOODS", Vector2(330, 1250), "forest hills", 2], ["MIRROR LAKE", Vector2(830, 930), "lake & monastery isle", 2],
	["KETTLE RESERVOIR", Vector2(2150, 470), "lake & dam", 2], ["VLNA GORGE", Vector2(2280, 1130), "river canyon", 2],
	["THE CAPE", Vector2(2780, 200), "clifftop villas & marina", 2], ["CAPE HEIGHTS", Vector2(2830, 860), "hills, golf, statue", 2],
	["RED FLATS", Vector2(760, 2160), "desert", 2], ["SALT PAN", Vector2(820, 2400), "dry lake · raceway", 2],
	["EMBER ISLE", Vector2(500, 2800), "volcano · 260 m", 2], ["SALT INLET", Vector2(1430, 2590), "sea inlet", 2],
	["FERRY MARSH", Vector2(1690, 2470), "river delta", 2], ["SMUGGLERS' BAY", Vector2(1760, 420), "sea caves", 2],
	["EAST BAY", Vector2(2700, 1500), "port & oil jetty", 2], ["HOLLOW BAY", Vector2(300, 1620), "sheltered bay", 2],
	["SUNNY STRAND", Vector2(2420, 2950), "beach, pier & fairground", 2], ["MILLBROOK VALE", Vector2(1500, 1300), "farmland", 2],
	["Millbrook", Vector2(1300, 1500), "farm town", 1], ["Baywater", Vector2(600, 1790), "harbour town", 1],
	["GULLHAVEN", Vector2(1010, 440), "old harbour city, crooked lanes", 3], ["MIRAGE", Vector2(1080, 1960), "neon desert city on the Strip", 3],
	["MARSHPORT", Vector2(1900, 2700), "canal city on the delta", 3], ["HIGHCLIFF", Vector2(2640, 1270), "villas down the ridges", 3],
	["Harbourside", Vector2(2390, 1650), "port town", 1], ["Ridgeway", Vector2(2000, 880), "dam town", 1],
	["Pinecrest", Vector2(1050, 970), "mountain village", 1], ["Strand Resort", Vector2(2720, 2830), "hotels & casino", 1],
	["Ashford", Vector2(480, 3020), "volcano village", 1], ["Riverbend", Vector2(2150, 2430), "riverside suburb", 1],
	["Seabreeze", Vector2(2890, 2470), "seaside suburb", 1], ["Northside", Vector2(2600, 2190), "airport village", 1],
	["Westcliff", Vector2(185, 1060), "cliff village", 0], ["Lakeside", Vector2(780, 1230), "lake village", 0], ["Oakridge", Vector2(650, 1350), "village", 0],
	["Castleton", Vector2(1680, 1160), "under the castle", 0], ["Brookside", Vector2(1700, 1700), "village", 0], ["Hay Hollow", Vector2(1050, 1700), "farm hamlet", 0],
	["Redrock", Vector2(700, 1850), "miners' village", 0], ["Silverton", Vector2(320, 2090), "ghost town", 0], ["Mesa Springs", Vector2(640, 2490), "oasis", 0],
	["Saltby", Vector2(1520, 1890), "fishing village", 0], ["Westshore", Vector2(1250, 2350), "inlet village", 0],
	["Beacon", Vector2(140, 2670), "spit hamlet", 0], ["Cove End", Vector2(2060, 330), "north coast village", 0], ["Elm Ford", Vector2(2080, 1440), "ford hamlet", 0],
	["Gorge Halt", Vector2(2150, 1100), "railway halt", 0], ["Cape Marina", Vector2(2700, 390), "marina", 0], ["Northbank", Vector2(1400, 270), "beach village", 0],
	["Fernhill", Vector2(1500, 1000), "pass village", 0], ["Pinegate", Vector2(380, 380), "peninsula village", 0],
	["Inlet Rest", Vector2(1720, 2320), "truck stop", 0], ["Vineyard", Vector2(2300, 1760), "winery", 0],
	["Gull Isle", Vector2(170, 105), "island prison", 0], ["Fort Rook", Vector2(1535, 2990), "sea fort", 0], ["Seal Rocks", Vector2(3045, 340), "seals", 0],
	["Coral Keys", Vector2(2930, 3020), "private islands", 0], ["Oil Rig", Vector2(3030, 1500), "offshore", 0], ["Monk Isle", Vector2(822, 1050), "monastery", 0],
	["Ridge Observatory", Vector2(1020, 560), "telescope", 0], ["Ski Lodge", Vector2(1100, 330), "slopes", 0], ["Castle Ruin", Vector2(1730, 990), "on Castle Hill", 0],
	["Kettle Dam", Vector2(2150, 700), "dam & spillway", 0], ["Wind Farm", Vector2(2350, 820), "turbines", 0], ["Giant Statue", Vector2(2820, 1110), "on the summit", 0],
	["Starfall Crater", Vector2(400, 2290), "meteor crater", 0], ["Dry Creek Canyon", Vector2(660, 2280), "canyon & arch", 0],
	["Fort Sable", Vector2(1180, 2440), "army base", 0], ["Old Airfield", Vector2(1050, 2760), "plane boneyard", 0],
	["Ship Graveyard", Vector2(880, 2930), "wrecks in the shallows", 0], ["Hot Springs", Vector2(620, 2830), "steaming pools", 0],
	["Copper Mine", Vector2(480, 2040), "mine & rail end", 0], ["Quarry", Vector2(1300, 1800), "terraced pit", 0], ["The Pit", Vector2(420, 1160), "sinkhole", 0],
	["Sawmill", Vector2(380, 1080), "logging", 0], ["Fjord Falls", Vector2(760, 760), "waterfall", 0], ["Fish Farm", Vector2(740, 560), "fjord pens", 0],
	["Standing Stones", Vector2(1560, 1560), "stone circle", 0], ["Horse Ranch", Vector2(950, 1480), "ranch", 0], ["Windmills", Vector2(1150, 1250), "old mills", 0],
	["Motocross", Vector2(1420, 1730), "dirt jumps", 0], ["Junkyard", Vector2(2180, 2200), "chop shop", 0], ["Speedway", Vector2(2080, 2050), "oval track", 0],
	["Funland", Vector2(2150, 2810), "abandoned theme park", 0], ["Drive-In", Vector2(2230, 1950), "cinema", 0], ["Power Station", Vector2(2560, 1430), "chimneys", 0],
	["Smugglers' Cave", Vector2(1650, 560), "sea cave", 0], ["Lighthouse", Vector2(3030, 165), "Cape Light", 0], ["Radio Mast", Vector2(1230, 480), "summit", 0],
	["Trailer Park", Vector2(250, 2300), "trailers", 0], ["Stadium", Vector2(2400, 2640), "in the city", 0],
	["Water Tower", Vector2(1330, 1340), "Millbrook's flag", 0], ["Fire Lookout", Vector2(240, 1420), "over the woods", 0],
	["Dish Array", Vector2(150, 2420), "radio telescopes", 0], ["TV Tower", Vector2(2520, 2330), "the City's needle", 0],
	["Marsh Spire", Vector2(2010, 2600), "cathedral", 0], ["Radar Domes", Vector2(2860, 620), "abandoned base", 0],
	["Rocket Range", Vector2(1150, 2620), "test pads", 0], ["Sugar Mill", Vector2(2000, 1800), "old chimney", 0],
]
## Rival crews: name, colour, what they run, turf (zone keys: city names, City districts, "town:<seed>").
const CREWS := [
	["the Varga family", "2bb3c0", "in the game: the docks, Old Town", ["The Docks", "Old Town", "MARSHPORT", "GULLHAVEN"]],
	["the Kings", "e04a3c", "in the game: downtown, suburbs", ["Downtown", "Southgate", "Eastside", "town:12", "town:4"]],
	["Neon Syndicate", "e040a0", "new: gambling, laundering", ["MIRAGE", "town:8"]],
	["Dust Riders", "f08a24", "new: car theft, desert runs", ["town:2", "town:9"]],
	["Crown Family", "f2c94c", "new: old money, bribes", ["Crown Hills", "HIGHCLIFF"]],
]
## Game spots: kind -> [colour, glyph, legend], then where.
const SPOT_KINDS := {
	"start": ["2ecc71", "S", "Start: your first garage"], "police": ["2f6fd6", "P", "Police station"],
	"hospital": ["e74c3c", "+", "Hospital"], "safe": ["7f8c8d", "H", "Safehouse"], "fixer": ["ecf0f1", "J", "Fixer (jobs)"],
	"chop": ["e67e22", "C", "Chop shop"], "print": ["27ae60", "$", "Print shop (fake cash)"],
	"cove": ["16a5b8", "~", "Smuggling cove / drop"], "fence": ["8e44ad", "F", "Fence / black market"],
	"front": ["d4ac0d", "L", "Front (laundering)"], "respray": ["c0392b", "R", "Respray (lose heat)"],
	"station": ["34495e", "T", "Rail station (fast travel)"], "boat": ["2980b9", "B", "Marina & boat shop"],
	"gas": ["f39c12", "G", "Gas & diner"], "hall": ["7d5fff", "M", "City Hall (bribes)"],
	"rival": ["1c2328", "X", "Rival front (shakedown)"],
}
const SPOTS := {
	"start": [Vector2(2240, 2470)],
	"police": [Vector2(2600, 2430), Vector2(960, 380), Vector2(1060, 2010), Vector2(1940, 2760), Vector2(1320, 1430), Vector2(2400, 1610), Vector2(2010, 830)],
	"hospital": [Vector2(2340, 2380), Vector2(1190, 2075), Vector2(1060, 330), Vector2(1350, 1470)],
	"safe": [Vector2(2140, 2450), Vector2(1690, 1180), Vector2(1270, 2370), Vector2(2075, 350), Vector2(395, 400), Vector2(495, 3035)],
	"fixer": [Vector2(2430, 2410), Vector2(615, 1815), Vector2(2030, 885), Vector2(990, 470), Vector2(1000, 1950)],
	"chop": [Vector2(2195, 2220), Vector2(725, 1885), Vector2(2630, 2170), Vector2(2095, 1460)],
	"print": [Vector2(2380, 2485), Vector2(1870, 2850), Vector2(1070, 995), Vector2(340, 2115)],
	"cove": [Vector2(1650, 580), Vector2(380, 1655), Vector2(880, 2950), Vector2(2930, 3040), Vector2(2965, 2560), Vector2(745, 580), Vector2(140, 2695)],
	"fence": [Vector2(2770, 2325), Vector2(900, 1905), Vector2(900, 325), Vector2(1735, 2340)],
	"front": [Vector2(2620, 2705), Vector2(2380, 1695), Vector2(1150, 2055), Vector2(2730, 2855), Vector2(1290, 1545)],
	"respray": [Vector2(2290, 2300), Vector2(850, 2000), Vector2(1560, 1460), Vector2(880, 450), Vector2(2480, 1560), Vector2(1960, 2850)],
	"station": [Vector2(2470, 2200), Vector2(2280, 1820), Vector2(2160, 1250), Vector2(1900, 1180), Vector2(1350, 1380), Vector2(1100, 1760),
		Vector2(950, 1950), Vector2(450, 2100)],
	"boat": [Vector2(2700, 420), Vector2(790, 360), Vector2(560, 1720), Vector2(1860, 2960), Vector2(2470, 2960), Vector2(2620, 1580)],
	"gas": [Vector2(2330, 1250), Vector2(2050, 420), Vector2(1250, 225), Vector2(450, 440), Vector2(200, 1170), Vector2(640, 1650),
		Vector2(500, 2160), Vector2(1390, 1650), Vector2(1420, 900), Vector2(2200, 2700), Vector2(2360, 1900)],
	"hall": [Vector2(2650, 2470)],
	"rival": [Vector2(2860, 2630), Vector2(2540, 2400), Vector2(1100, 2000), Vector2(560, 1760), Vector2(2560, 1180)],
}
const JUMPS := [Vector2(1300, 620), Vector2(1435, 1745), Vector2(650, 2100), Vector2(2235, 1185), Vector2(905, 2335), Vector2(2195, 730),
	Vector2(2175, 2795), Vector2(1315, 1820), Vector2(2620, 1185), Vector2(385, 1185), Vector2(2960, 255), Vector2(780, 2700)]
const STASHES := ["Radio Mast", "Castle Ruin", "The Pit", "Monk Isle", "Fort Rook", "Gull Isle", "Seal Rocks", "Lighthouse",
	"Starfall Crater", "Smugglers' Cave", "Fjord Falls", "Standing Stones", "Kettle Dam", "Giant Statue", "Ship Graveyard", "Hot Springs"]
## Research pass (2026-12-09): routes, travel, off-road, chases, landmarks, activities, water, callouts.
const DOWNHILL := [Vector2(1230, 480), Vector2(1290, 560), Vector2(1200, 620), Vector2(1290, 700), Vector2(1180, 760), Vector2(1240, 840),
	Vector2(1120, 900), Vector2(1050, 970)]
const TRAILS := [[Vector2(330, 1060), Vector2(260, 1200), Vector2(330, 1330), Vector2(450, 1380)], [Vector2(380, 1080), Vector2(450, 950), Vector2(560, 900)],
	[Vector2(420, 2560), Vector2(560, 2650), Vector2(800, 2620), Vector2(1000, 2520), Vector2(1100, 2600)], [Vector2(160, 2450), Vector2(300, 2400), Vector2(400, 2290)],
	[Vector2(1730, 990), Vector2(1700, 800), Vector2(1650, 580)]]
const EXTRA_ROADS := [[Vector2(220, 900), Vector2(420, 880), Vector2(620, 820)], [Vector2(1760, 2700), Vector2(1840, 2700)],
	[Vector2(2150, 2100), Vector2(2370, 2050)], [Vector2(1960, 1900), Vector2(2230, 1950), Vector2(2360, 1780)], [Vector2(1265, 2660), Vector2(1210, 2655)]]
const STORM_DRAIN := [Vector2(2300, 2200), Vector2(2330, 2330), Vector2(2310, 2450), Vector2(2350, 2560), Vector2(2330, 2700), Vector2(2380, 2820), Vector2(2420, 2960)]
const SMUGGLE_RUNS := [[Vector2(2930, 3040), Vector2(3060, 2850), Vector2(3040, 2650), Vector2(2995, 2600)],
	[Vector2(1650, 580), Vector2(1700, 420), Vector2(1500, 100), Vector2(900, 120), Vector2(745, 300)],
	[Vector2(880, 2950), Vector2(700, 3080), Vector2(300, 3010), Vector2(140, 2700)]]
const CHOKEPOINTS := [Vector2(725, 335), Vector2(1500, 2215), Vector2(2010, 2345), Vector2(1910, 2530), Vector2(1515, 505), Vector2(600, 1535),
	Vector2(1500, 720), Vector2(1512, 2680)]
const RACES := [Vector2(2110, 2040), Vector2(880, 2380), Vector2(1250, 470), Vector2(2760, 2450), Vector2(1450, 1720), Vector2(1800, 2900),
	Vector2(2470, 1830), Vector2(870, 1010)]
const LANDMARKS := ["Radio Mast", "Lighthouse", "Giant Statue", "Power Station", "Kettle Dam", "Wind Farm", "Castle Ruin", "Ridge Observatory",
	"Water Tower", "Fire Lookout", "Dish Array", "TV Tower", "Marsh Spire", "Sugar Mill"]
const NEW_TOWERS := ["Water Tower", "Fire Lookout", "Dish Array", "TV Tower", "Marsh Spire", "Sugar Mill"]
const LEGEND := [
	["Deep sea", "24506b"], ["Shallows", "4f8fa8"], ["Lakes & rivers", "5fa6c6"], ["Beach", "e6d39c"], ["Meadows", "8fae5a"],
	["Farmland", "d3c164"], ["Forest", "3c6636"], ["Marsh", "6d8c64"], ["Desert", "c8763f"], ["Salt pan", "ece4cc"],
	["Hills", "a3a36e"], ["Mountain rock", "998c7c"], ["Peaks", "efebe2"], ["Volcanic ash", "4a3d38"], ["Lava", "e8552c"],
	["Towns", "b9785e"], ["City", "bab4aa"],
]


func _initialize() -> void:
	font = ThemeDB.fallback_font
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--layer="):
			layer = a.substr(8)
	rng.seed = 11
	var vp := SubViewport.new()
	vp.size = Vector2i(W + int(SIDE), H + int(TOP))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var c := Control.new()
	c.size = Vector2(vp.size)
	vp.add_child(c)
	c.draw.connect(_paint.bind(c))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var out := ProjectSettings.globalize_path("res://tools/island5/out/")
	DirAccess.make_dir_recursive_absolute(out)
	img.save_png(out + "island_concept_v3_%s.png" % layer)
	img.save_jpg(out + "island_concept_v3_%s.jpg" % layer, 0.92)
	print("CONCEPT saved")
	quit()


# --- Helpers -----------------------------------------------------------------------------------------

func P(v: Vector2) -> Vector2:
	return v * S + Vector2(0, TOP)


func col(hex: String) -> Color:
	return Color(hex)


## Catmull-Rom through `a` (units), in pixels; `wob` jitters each point (units) for a ragged line.
func pts(a: Array, closed := false, steps := 7, wob := 0.0) -> PackedVector2Array:
	var src: Array = []
	for p: Vector2 in a:
		src.append(p + Vector2(sin(p.y * 0.05 + p.x * 0.01), cos(p.x * 0.04)) * wob)
	var out := PackedVector2Array()
	var n := src.size()
	var last := n if closed else n - 1
	for i in last:
		var p0: Vector2 = src[(i - 1 + n) % n] if closed or i > 0 else src[0]
		var p1: Vector2 = src[i]
		var p2: Vector2 = src[(i + 1) % n]
		var p3: Vector2 = src[(i + 2) % n] if closed or i + 2 < n else src[n - 1]
		for k in steps:
			var t := float(k) / steps
			var t2 := t * t
			var t3 := t2 * t
			var p := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			out.append(P(p))
	if not closed:
		out.append(P(src[n - 1]))
	return out


## A ragged closed outline: each smoothed point pushed in or out by a few pixels of noise.
func ragged(a: Array, amount := 4.0) -> PackedVector2Array:
	var base := pts(a, true, 8)
	var out := PackedVector2Array()
	for i in base.size():
		var p := base[i]
		var q := base[(i + 1) % base.size()]
		var nrm := (q - p).normalized().orthogonal()
		out.append(p + nrm * amount * (sin(i * 1.7) * 0.6 + sin(i * 0.43 + p.x * 0.01) * 0.4))
	return out


func ellipse(c: Vector2, rx: float, rz: float, rot: float, wobble := 0.08) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 56:
		var a := TAU * i / 56.0
		var r := 1.0 + wobble * sin(a * 3.0 + rx) + wobble * 0.5 * sin(a * 5.0 + rz)
		out.append(P(c + Vector2(cos(a) * rx * r, sin(a) * rz * r).rotated(rot)))
	return out


func inside(p: Vector2, poly: PackedVector2Array) -> bool:
	return Geometry2D.is_point_in_polygon(p, poly)


func scatter(c: Control, poly: PackedVector2Array, per_px: float, draw: Callable) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	for i in int(box.get_area() * per_px):
		var p := Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
		if inside(p, poly):
			draw.call(p)


func _dashed(c: Control, line: PackedVector2Array, colour: Color, w: float, dash := 8.0) -> void:
	var on := true
	var left := dash
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var seg := a.distance_to(b)
		var t := 0.0
		while t < seg:
			var step := minf(left, seg - t)
			if on:
				c.draw_line(a.lerp(b, t / seg), a.lerp(b, (t + step) / seg), colour, w)
			t += step
			left -= step
			if left <= 0.0:
				on = not on
				left = dash


func _stroke(c: Control, line: PackedVector2Array, outer: String, inner: String, w: float) -> void:
	c.draw_polyline(line, col(outer), w + 3.0, true)
	c.draw_polyline(line, col(inner), w, true)


func _label(c: Control, text: String, at: Vector2, size: int, colour: Color, outline := 5) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := at - Vector2(w / 2.0, -size * 0.35)
	c.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.85))
	c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


# --- Painting ----------------------------------------------------------------------------------------

func _paint(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), col("1c2328"))
	coast_px = pts(COAST, true, 6)
	placed.clear()
	c.draw_rect(Rect2(0, TOP, W, H), col("24506b"))
	# Sea swell.
	for i in 900:
		var p := Vector2(rng.randf_range(0, W), rng.randf_range(TOP, TOP + H))
		c.draw_line(p, p + Vector2(10, 0), col("2b5c7a"), 2.0)
	var coast := ragged(COAST, 3.0)
	var isles: Array[PackedVector2Array] = []
	for k: String in ISLES:
		isles.append(ragged(ISLES[k], 2.0))
	var land: Array[PackedVector2Array] = [coast]
	land.append_array(isles.filter(func(p: PackedVector2Array) -> bool: return p != isles[ISLES.keys().find("monk")]))
	for g: Array in [[52.0, "2f6584"], [32.0, "3f7d99"], [16.0, "5a9bb0"], [6.0, "78b4bf"]]:
		for l in land:
			for poly in Geometry2D.offset_polygon(l, g[0] * (1.0 if l == coast else 0.6)):
				c.draw_colored_polygon(poly, col(g[1]))
	for l in land:
		c.draw_colored_polygon(l, col("8fae5a"))
	scatter(c, coast, 0.0012, func(p: Vector2) -> void: c.draw_circle(p, rng.randf_range(2, 7), col("86a653") if rng.randf() < 0.5 else col("99b766")))
	_desert(c, coast)
	_farms(c)
	for m: Array in MOUNTAINS:
		_massif(c, m[0], m[1], m[2])
	_volcano(c)
	_marsh(c)
	for l: Array in LAKES:
		c.draw_colored_polygon(ellipse(l[0], l[1] + 6, l[2] + 6, l[3]), col("4f8fa8"))
		c.draw_colored_polygon(ellipse(l[0], l[1], l[2], l[3]), col("5fa6c6"))
	c.draw_colored_polygon(ragged(ISLES["monk"], 1.0), col("8fae5a"))
	_rivers(c)
	for f: Array in FORESTS:
		_forest(c, ragged(f, 6.0))
	_coastline(c)
	_relief(c)
	_specials(c)
	_city(c)
	_airport(c)
	_gullhaven(c)
	_mirage(c)
	_marshport(c)
	_highcliff(c)
	for t: Array in TOWNS:
		_town(c, t[0], t[1], t[2], t[3], t[4])
	for v: Array in VILLAGES:
		_village(c, v[0], v[1])
	_ways(c)
	if layer == "game":
		c.draw_rect(Rect2(0, TOP, W, H), Color(0.04, 0.06, 0.1, 0.3))
		_turf(c)
	_icons(c)
	if layer == "game":
		_game(c)
	_grid(c)
	_labels(c)
	_side(c)


func _desert(c: Control, coast: PackedVector2Array) -> void:
	var d := ragged(DESERT, 8.0)
	for halo: Array in [[30.0, 0.25], [15.0, 0.5]]:
		for poly in Geometry2D.offset_polygon(d, halo[0]):
			for part in Geometry2D.intersect_polygons(poly, coast):
				c.draw_colored_polygon(part, Color(col("c8763f"), halo[1]))
	for poly in Geometry2D.intersect_polygons(d, coast):
		c.draw_colored_polygon(poly, col("c8763f"))
		scatter(c, poly, 0.0009, func(p: Vector2) -> void:
			c.draw_line(p, p + Vector2(14, 4), col("b6652f"), 2.0)
			c.draw_line(p + Vector2(4, 5), p + Vector2(16, 8), col("d58a52"), 1.5))
	c.draw_colored_polygon(ellipse(SALT_PAN[0], SALT_PAN[1], SALT_PAN[2], SALT_PAN[3], 0.14), col("ece4cc"))
	var oval := ellipse(SALT_PAN[0] + Vector2(-30, 10), 150, 60, SALT_PAN[3], 0.0)
	oval.append(oval[0])
	c.draw_polyline(oval, col("8a6a48"), 4.0)
	for m: Array in MESAS:
		var at: Vector2 = m[0]
		c.draw_colored_polygon(ellipse(at + Vector2(10, 12), m[1], m[1] * 0.7, 0.4, 0.2), col("7c3f22"))
		c.draw_colored_polygon(ellipse(at, m[1], m[1] * 0.7, 0.4, 0.2), col("a3532c"))
		c.draw_colored_polygon(ellipse(at - Vector2(8, 8), m[1] * 0.65, m[1] * 0.42, 0.4, 0.2), col("c06a3c"))
	# Starfall Crater: a rim and a dark bowl.
	c.draw_colored_polygon(ellipse(CRATER[0], CRATER[1] + 14, CRATER[1] + 10, 0.0, 0.05), col("e0a070"))
	c.draw_colored_polygon(ellipse(CRATER[0], CRATER[1], CRATER[1] * 0.9, 0.0, 0.05), col("7c3f22"))
	c.draw_colored_polygon(ellipse(CRATER[0] + Vector2(6, 6), CRATER[1] * 0.5, CRATER[1] * 0.45, 0.0, 0.05), col("5a2a16"))
	var canyon := pts(CANYON, false, 10)
	c.draw_polyline(canyon, col("5e2a16"), 20.0, true)
	c.draw_polyline(canyon, col("94482a"), 9.0, true)


func _farms(c: Control) -> void:
	var zone := ragged(FARMS, 10.0)
	var palette := ["d3c164", "c9b456", "b9c26a", "a7b85c", "d8ca7c", "9e8f52", "c2a04f", "8fae5a"]
	for i in 420:
		var centre := Vector2(rng.randf_range(850, 1950), rng.randf_range(1100, 1850))
		if not inside(P(centre), zone) or centre.distance_to(Vector2(1300, 1400)) < 110:
			continue
		var rot := 0.5 * sin(centre.x * 0.004) + 0.4 * cos(centre.y * 0.005)
		var half := Vector2(rng.randf_range(20, 45), rng.randf_range(14, 30))
		var quad := PackedVector2Array()
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			quad.append(P(centre + (half * k).rotated(rot)))
		var colour := col(palette[rng.randi() % palette.size()])
		c.draw_colored_polygon(quad, colour)
		for f in 3:
			c.draw_line(quad[0].lerp(quad[3], (f + 1) / 4.0), quad[1].lerp(quad[2], (f + 1) / 4.0), colour.darkened(0.12), 1.0)
	# Hedgerows.
	for i in 60:
		var a := Vector2(rng.randf_range(900, 1900), rng.randf_range(1150, 1800))
		if inside(P(a), zone):
			var b := a + Vector2(rng.randf_range(40, 90), 0).rotated(rng.randf() * TAU)
			c.draw_line(P(a), P(b), col("4f6f36"), 2.0)
	for o: Vector2 in [Vector2(1650, 1500), Vector2(1000, 1250), Vector2(1450, 1700)]:
		for r in 5:
			for k in 7:
				c.draw_circle(P(o + Vector2(k * 12 - 40, r * 12 - 25).rotated(0.3)), 2.8, col("4f7a3c"))
	for r in 9:
		var y := VINEYARD.position.y + r * 20.0
		c.draw_line(P(Vector2(VINEYARD.position.x, y)), P(Vector2(VINEYARD.end.x, y + 30)), col("5d7a34"), 2.5)


func _massif(c: Control, outline: Array, peak: Vector2, tint: String) -> void:
	if tint == "ash":
		return
	var levels := [[1.0, "a3a36e"], [0.8, "9b9a6c"], [0.62, "998c7c"], [0.46, "a89c8a"], [0.32, "c4baa8"], [0.18, "e2dccf"], [0.08, "f6f3ec"]]
	if outline.size() < 6:
		levels = levels.slice(0, 5)
	for l: Array in levels:
		var ring: Array = []
		for i in outline.size():
			var p: Vector2 = outline[i]
			var jitter: Vector2 = Vector2(sin(i * 2.3 + l[0] * 7.0), cos(i * 1.9 + l[0] * 5.0)) * 18.0 * l[0]
			ring.append(peak.lerp(p + jitter, l[0]))
		var poly := pts(ring, true, 7)
		var shadow := PackedVector2Array()
		for p in poly:
			shadow.append(p + Vector2(5, 6))
		c.draw_colored_polygon(shadow, Color(0, 0, 0, 0.13))
		c.draw_colored_polygon(poly, col(l[1]))


func _volcano(c: Control) -> void:
	var isle: Array = ISLES["ember"]
	var peak := Vector2(500, 2880)
	for l: Array in [[0.85, "6b5a4a"], [0.65, "5a4a40"], [0.45, "4a3d38"], [0.28, "3a302c"]]:
		var ring: Array = []
		for p: Vector2 in isle:
			ring.append(peak.lerp(p, l[0]))
		c.draw_colored_polygon(pts(ring, true, 7), col(l[1]))
	for flow: Array in LAVA:
		var line := pts(flow, false, 8)
		c.draw_polyline(line, col("8a2a14"), 8.0, true)
		c.draw_polyline(line, col("e8552c"), 4.0, true)
	c.draw_colored_polygon(ellipse(peak, 38, 30, 0.0, 0.1), col("2a2220"))
	c.draw_colored_polygon(ellipse(peak, 22, 16, 0.0, 0.1), col("f08a3c"))
	c.draw_colored_polygon(ellipse(peak, 10, 7, 0.0, 0.1), col("ffd27a"))
	for i in 3:
		c.draw_circle(P(peak + Vector2(20 + i * 18, -40 - i * 24)), 10.0 + i * 5, Color(0.85, 0.85, 0.85, 0.35 - i * 0.08))


func _marsh(c: Control) -> void:
	var m := ragged(MARSH, 8.0)
	c.draw_colored_polygon(m, col("6d8c64"))
	scatter(c, m, 0.0006, func(p: Vector2) -> void:
		c.draw_colored_polygon(ellipse((p - Vector2(0, TOP)) / S, rng.randf_range(10, 28), rng.randf_range(6, 14), rng.randf() * 3.0), col("5fa6c6")))
	scatter(c, m, 0.004, func(p: Vector2) -> void: c.draw_line(p, p + Vector2(0, -5), col("3f5a34"), 1.5))


func _rivers(c: Control) -> void:
	var r := pts(RIVER, false, 10)
	c.draw_polyline(r, col("4f8fa8"), 12.0, true)
	c.draw_polyline(r, col("5fa6c6"), 8.0, true)
	for cr: Array in CREEKS:
		c.draw_polyline(pts(cr, false, 10), col("5fa6c6"), 3.5, true)
	var g := pts(RIVER.slice(1, 6), false, 10)
	for side in [-1.0, 1.0]:
		var wall := PackedVector2Array()
		for p in g:
			wall.append(p + Vector2(side * 16, 0))
		c.draw_polyline(wall, col("6e5a44"), 6.0, true)


func _forest(c: Control, poly: PackedVector2Array) -> void:
	scatter(c, poly, 0.045, func(p: Vector2) -> void:
		var r := rng.randf_range(3.0, 6.0)
		c.draw_circle(p + Vector2(1.5, 2), r, col("1f3a1e"))
		c.draw_circle(p, r, col("3c6636") if rng.randf() < 0.6 else col("4b7a40")))


func _coastline(c: Control) -> void:
	for stretch: Array in BEACHES:
		c.draw_polyline(pts(stretch, false, 8), col("e6d39c"), 14.0, true)
	for stretch: Array in CLIFFS:
		var line := pts(stretch, false, 8)
		c.draw_polyline(line, col("5e5146"), 5.0, true)
		for i in range(0, line.size() - 1, 2):
			var d := (line[i + 1] - line[i]).normalized().orthogonal() * 7.0
			c.draw_line(line[i], line[i] - d, col("5e5146"), 2.0)


func _specials(c: Control) -> void:
	# Golf fairways, the oil rig, wrecks, the sinkhole, the speedway, the theme park, the stadium, the base.
	for f: Array in GOLF:
		c.draw_line(P(f[0]), P(f[1]), col("b5d67a"), 12.0)
		c.draw_circle(P(f[1]), 8.0, col("cfe89a"))
	c.draw_rect(Rect2(P(Vector2(3010, 1480)), Vector2(26, 26)), col("6a6a6a"))
	c.draw_line(P(Vector2(3022, 1480)), P(Vector2(3022, 1440)), col("e8552c"), 3.0)
	for w: Vector2 in [Vector2(860, 2950), Vector2(910, 2915), Vector2(940, 2960), Vector2(2250, 2990)]:
		c.draw_colored_polygon(PackedVector2Array([P(w), P(w + Vector2(22, -6)), P(w + Vector2(28, 2)), P(w + Vector2(4, 8))]), col("6b4a30"))
	c.draw_colored_polygon(ellipse(Vector2(420, 1160), 18, 18, 0.0, 0.1), col("1c1c1c"))
	var oval := ellipse(Vector2(2080, 2050), 50, 28, 0.3, 0.0)
	oval.append(oval[0])
	c.draw_polyline(oval, col("3a3a3a"), 5.0)
	c.draw_arc(P(Vector2(2150, 2810)), 12.0, 0, TAU, 24, col("e2463c"), 3.0)
	var coaster := pts([Vector2(2110, 2780), Vector2(2190, 2770), Vector2(2200, 2840), Vector2(2120, 2850), Vector2(2110, 2780)], false, 8)
	c.draw_polyline(coaster, col("c0392b"), 2.5)
	var base := Rect2(P(Vector2(1100, 2400)), Vector2(140, 90) * S)
	c.draw_rect(base, col("9a8f6a"))
	for k in 3:
		c.draw_rect(Rect2(base.position + Vector2(8 + k * 22, 8), Vector2(14, 30)), col("5d6a4a"))
	_dashed(c, PackedVector2Array([base.position, Vector2(base.end.x, base.position.y), base.end, Vector2(base.position.x, base.end.y), base.position]), col("c0392b"), 2.0, 5.0)
	c.draw_rect(Rect2(P(Vector2(950, 2760)), Vector2(280, 14) * S), col("6a6a6a"))
	# Wind turbines.
	for t: Vector2 in [Vector2(2300, 800), Vector2(2340, 840), Vector2(2380, 860), Vector2(2420, 880)]:
		c.draw_line(P(t), P(t) + Vector2(0, -12), Color.WHITE, 2.0)
		c.draw_line(P(t) + Vector2(-6, -15), P(t) + Vector2(6, -9), Color.WHITE, 2.0)
	# Dam wall.
	c.draw_line(P(Vector2(2060, 660)), P(Vector2(2240, 680)), col("d9d3c8"), 7.0)


# --- Organic settlements -----------------------------------------------------------------------------
# Every city and town is grown, not drawn: a lumpy outline merged from blobs and cut to the coast, streets
# that wander out from seeds and sprout side streets until they hit the edge or another street, and houses
# along them. Each place only changes the knobs, so each comes out its own shape.

func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return absf(a) / 2.0


func _largest(polys: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p in polys:
		if _area(p) > _area(best):
			best = p
	return best


## A lumpy blob (units in, pixels out): its radius wobbles with a few random harmonics, so no two match.
func _blob(r: RandomNumberGenerator, at: Vector2, rx: float, rz: float, rot: float) -> PackedVector2Array:
	var harm: Array[Vector3] = []
	for k in range(2, 7):
		harm.append(Vector3(k, r.randf_range(0.0, 0.3 / (k - 1)), r.randf() * TAU))
	var out := PackedVector2Array()
	for i in 72:
		var a := TAU * i / 72.0
		var f := 1.0
		for h in harm:
			f += h.y * sin(a * h.x + h.z)
		out.append(P(at + Vector2(cos(a) * rx * f, sin(a) * rz * f).rotated(rot)))
	return out


## A settlement outline: overlapping blobs [centre, rx, rz, rot] merged, then cut to the coast.
func _footprint(r: RandomNumberGenerator, blobs: Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for b: Array in blobs:
		var e := _blob(r, b[0], b[1], b[2], b[3])
		poly = e if poly.is_empty() else _largest(Geometry2D.merge_polygons(poly, e))
	var land := _largest(Geometry2D.intersect_polygons(poly, coast_px))
	for k: String in ISLES:
		if land.size() < 3:
			land = _largest(Geometry2D.intersect_polygons(poly, pts(ISLES[k], true, 6)))
	return land


func _near(taken: Dictionary, p: Vector2, radius: float, cell: float, skip: int) -> Vector2:
	var k := Vector2i((p / cell).floor())
	var best := Vector2.INF
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for e: Array in taken.get(k + Vector2i(dx, dy), []):
				var q: Vector2 = e[0]
				if e[1] != skip and p.distance_to(q) < radius and p.distance_to(q) < p.distance_to(best):
					best = q
	return best


func _mark(taken: Dictionary, p: Vector2, cell: float, id: int) -> void:
	var k := Vector2i((p / cell).floor())
	if not taken.has(k):
		taken[k] = []
	taken[k].append([p, id])


func _mark_line(taken: Dictionary, line: PackedVector2Array, cell: float, id: int) -> void:
	for i in line.size() - 1:
		var n := maxi(1, int(line[i].distance_to(line[i + 1]) / (cell * 0.4)))
		for k in n:
			_mark(taken, line[i].lerp(line[i + 1], float(k) / n), cell, id)
	_mark(taken, line[line.size() - 1], cell, id)


## Marks the inside of `poly` so streets stop at it and houses keep off it (parks, harbours).
func _mark_area(taken: Dictionary, poly: PackedVector2Array, cell: float) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			if inside(Vector2(x, y), poly):
				_mark(taken, Vector2(x, y), cell, -1)
			x += cell * 0.4
		y += cell * 0.4


## Grows streets inside `area`. Seeds are [start (units), heading]. Returns [line, depth, id] per street.
func _streets(r: RandomNumberGenerator, area: PackedVector2Array, seeds: Array, o: Dictionary, taken: Dictionary) -> Array:
	var out: Array = []
	var gap: float = o["gap"]
	var queue: Array = []
	for s: Array in seeds:
		queue.append([P(s[0]), float(s[1]), 0])
	var id := 0
	var tries := int(o["max"]) * 6
	while out.size() < int(o["max"]) and tries > 0:
		if queue.is_empty():
			# Infill: once the first growth dies out, sprout more side streets off random existing ones.
			tries -= 1
			if out.is_empty():
				break
			var from: PackedVector2Array = out[r.randi() % out.size()][0]
			if from.size() < 4:
				continue
			var at := r.randi_range(1, from.size() - 3)
			var along := (from[at + 1] - from[at]).angle()
			var turn_to := 1.0 if r.randf() < 0.5 else -1.0
			queue.append([from[at], along + turn_to * (PI / 2.0 + r.randf_range(-float(o["skew"]), float(o["skew"]))), 1])
		var q: Array = queue.pop_front()
		var p: Vector2 = q[0]
		var h: float = q[1]
		var depth: int = q[2]
		id += 1
		var line := PackedVector2Array([p])
		var steps := int(o["steps"]) if depth == 0 else int(float(o["steps"]) * r.randf_range(0.25, 0.75))
		var turn: float = o["turn"] if depth == 0 else o["side_turn"]
		var kids: Array = []
		for i in steps:
			h += r.randf_range(-turn, turn)
			var n: Vector2 = p + Vector2(float(o["seg"]), 0).rotated(h)
			if not inside(n, area):
				break
			var hit := _near(taken, n, gap, HASH, id) if i > 1 else Vector2.INF
			if hit != Vector2.INF:
				line.append(hit)
				break
			line.append(n)
			p = n
			if depth < int(o["depth"]) and i > 1 and r.randf() < float(o["branch"]):
				var side := 1.0 if r.randf() < 0.5 else -1.0
				kids.append([p, h + side * (PI / 2.0 + r.randf_range(-float(o["skew"]), float(o["skew"]))), depth + 1])
		if line.size() < (3 if depth == 0 else 5):
			continue
		_mark_line(taken, line, HASH, id)
		out.append([line, depth, id])
		queue.append_array(kids)
	return out


func _houses(c: Control, r: RandomNumberGenerator, area: PackedVector2Array, streets: Array, o: Dictionary, taken: Dictionary) -> void:
	var gap: float = o["gap"]
	var pal: Array = o["palette"]
	for s: Array in streets:
		var line: PackedVector2Array = s[0]
		var id: int = s[2]
		if o.has("skip_id") and id == int(o["skip_id"]):
			continue
		for i in line.size() - 1:
			var dir := (line[i + 1] - line[i]).normalized()
			var mid := line[i].lerp(line[i + 1], 0.5)
			for side: float in [-1.0, 1.0]:
				if r.randf() > float(o["fill"]):
					continue
				var w: Vector2 = o["w"]
				var d: Vector2 = o["d"]
				var size := Vector2(r.randf_range(w.x, w.y), r.randf_range(d.x, d.y))
				var colour := col(pal[r.randi() % pal.size()])
				if o.has("core"):
					var t := mid.distance_to(P(o["core"])) / (float(o["core_r"]) * S)
					if t < 1.0 and r.randf() > t:
						var cp: Array = o["core_palette"]
						colour = col(cp[r.randi() % cp.size()])
						size *= float(o["core_scale"])
				var centre := mid + dir.orthogonal() * side * (float(o["setback"]) + size.y / 2.0)
				if not inside(centre, area):
					continue
				if _near(taken, centre, minf(float(o["setback"]) + size.y * 0.4, gap), HASH, id) != Vector2.INF:
					continue
				_house(c, centre, dir, size / 2.0, colour)
				if r.randf() < float(o.get("pool", 0.0)):
					var pc := centre + dir.orthogonal() * side * (size.y / 2.0 + 3.0)
					c.draw_rect(Rect2(pc - Vector2(2.5, 2.5), Vector2(5, 5)), col("4fc3e8"))
				_mark(taken, centre, HASH, id)


## Grows one settlement and draws it; `under` paints and marks water or parks before the streets grow.
func _settlement(c: Control, seed: int, blobs: Array, seeds: Array, o: Dictionary, under := Callable()) -> Dictionary:
	return _grow(c, seed, blobs, seeds, o, under, {}, [])


## As `_settlement`, sharing `taken` with neighbours and keeping clear of the `avoid` outlines.
func _grow(c: Control, seed: int, blobs: Array, seeds: Array, o: Dictionary, under: Callable, taken: Dictionary, avoid: Array) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var area := _footprint(r, blobs)
	for a: PackedVector2Array in avoid:
		if area.size() >= 3:
			area = _largest(Geometry2D.clip_polygons(area, a))
	if area.size() < 3:
		return {}
	if o.has("zone"):
		zones[o["zone"]] = area
	if o.has("ground"):
		c.draw_colored_polygon(area, col(o["ground"]))
		c.draw_polyline(area + PackedVector2Array([area[0]]), col(o["edge"]), 1.5, true)
	if under.is_valid():
		under.call(area, taken, r)
	var streets := _streets(r, area, seeds, o, taken)
	var w: float = o.get("street_w", 2.5)
	for s: Array in streets:
		c.draw_polyline(s[0], col(o.get("casing", "8a8378")), (w + 1.5 if s[1] == 0 else w) + 1.5, true)
	for s: Array in streets:
		c.draw_polyline(s[0], col(o.get("street", "efe9dc")), w + 1.5 if s[1] == 0 else w, true)
	_houses(c, r, area, streets, o, taken)
	return {"area": area, "streets": streets}


func _house(c: Control, centre: Vector2, dir: Vector2, half: Vector2, colour: Color) -> void:
	var quad := PackedVector2Array()
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var off: Vector2 = half * q
		quad.append(centre + dir * off.x + dir.orthogonal() * off.y)
	c.draw_colored_polygon(quad, colour)
	quad.append(quad[0])
	c.draw_polyline(quad, col("3a2e26"), 1.0)


## The City: districts grown side by side, each its own street pattern, tied together by winding boulevards.
func _city(c: Control) -> void:
	var core := Vector2(2570, 2460)
	var taken := {}
	var boulevards: Array[PackedVector2Array] = []
	for b: Array in [[Vector2(2520, 2420), Vector2(2440, 2375), Vector2(2290, 2330)], [Vector2(2300, 2600), Vector2(2450, 2540), Vector2(2560, 2620), Vector2(2610, 2520)],
			[Vector2(2610, 2470), Vector2(2690, 2360), Vector2(2790, 2230)], [Vector2(2640, 2500), Vector2(2790, 2540), Vector2(2990, 2620)],
			[Vector2(2420, 2800), Vector2(2480, 2700), Vector2(2560, 2620)], [Vector2(2700, 2810), Vector2(2690, 2700), Vector2(2790, 2540)]]:
		var line := pts(b, false, 10, 22.0)
		boulevards.append(line)
		_mark_line(taken, line, HASH, -1)
	var used: Array = []
	var districts := [
		# Downtown: towers on long, barely bending avenues that cross almost square.
		[[[core, 132.2, 97.7, 0.3], [Vector2(2640, 2400), 80.5, 69.0, 0.0]],
			[[core, 0.15], [core, 1.72], [core, 3.29], [core, 4.86]],
			{"seg": 14.0, "turn": 0.03, "side_turn": 0.05, "steps": 30, "branch": 0.35, "skew": 0.1, "depth": 2, "max": 70, "gap": 13.0,
			"fill": 0.95, "setback": 3.0, "w": Vector2(10, 16), "d": Vector2(9, 14), "street_w": 3.0,
			"palette": ["5f5850", "4d4a52", "6e6a74", "3e3b44", "7a7480"], "ground": "9d978d", "edge": "6a645a"}, "Downtown", Vector2(2640, 2395)],
		# Old Town: crooked lanes and red roofs, the oldest part.
		[[[Vector2(2390, 2440), 132.2, 97.7, -0.3], [Vector2(2330, 2350), 80.5, 69.0, 0.5]],
			[[Vector2(2400, 2440), 0.3], [Vector2(2400, 2440), 2.0], [Vector2(2400, 2440), 3.6], [Vector2(2400, 2440), 5.0]],
			{"seg": 7.0, "turn": 0.32, "side_turn": 0.45, "steps": 40, "branch": 0.5, "skew": 0.6, "depth": 4, "max": 220, "gap": 7.0,
			"fill": 0.95, "setback": 2.0, "w": Vector2(4, 7), "d": Vector2(3.5, 5.5), "street_w": 1.8,
			"palette": ["c96f4a", "b55a3c", "d98b5f", "e8dcc4"], "ground": "c6b9a2", "edge": "8a7a6a"}, "Old Town", Vector2(2360, 2420)],
		# Eastside: housing-project slabs on stiff, straight streets.
		[[[Vector2(2750, 2330), 115.0, 92.0, 0.4], [Vector2(2700, 2255), 74.8, 57.5, 0.0]],
			[[Vector2(2740, 2330), 0.6], [Vector2(2740, 2330), 2.2], [Vector2(2740, 2330), 3.8]],
			{"seg": 12.0, "turn": 0.05, "side_turn": 0.07, "steps": 25, "branch": 0.4, "skew": 0.15, "depth": 2, "max": 70, "gap": 12.0,
			"fill": 0.9, "setback": 3.0, "w": Vector2(15, 21), "d": Vector2(5, 6), "street_w": 2.2,
			"palette": ["a7a29a", "958f86", "b4ada2", "8c8a8f"], "ground": "a9a59c", "edge": "77736a"}, "Eastside", Vector2(2770, 2300)],
		# The Docks: warehouses and containers running down to the piers.
		[[[Vector2(2890, 2590), 172.5, 92.0, 0.3], [Vector2(3080, 2630), 190.0, 80.0, 0.1]],
			[[Vector2(2860, 2590), 0.3], [Vector2(2860, 2590), 1.9], [Vector2(2860, 2590), 3.4]],
			{"seg": 13.0, "turn": 0.04, "side_turn": 0.04, "steps": 22, "branch": 0.45, "skew": 0.05, "depth": 2, "max": 50, "gap": 12.0,
			"fill": 0.95, "setback": 3.0, "w": Vector2(14, 22), "d": Vector2(7, 11), "street_w": 2.2,
			"palette": ["8b6a54", "7d8a94", "a0705a", "6f7a80", "c0503c", "3f6f8f"], "ground": "9c9a94", "edge": "66645e"}, "The Docks", Vector2(2900, 2560)],
		# Crown Hills: big villas with pools on lanes that wind round the hill.
		[[[Vector2(2460, 2290), 138.0, 69.0, -0.15], [Vector2(2580, 2290), 80.5, 57.5, 0.3]],
			[[Vector2(2470, 2290), 0.0], [Vector2(2470, 2290), 3.1]],
			{"seg": 10.0, "turn": 0.4, "side_turn": 0.55, "steps": 30, "branch": 0.3, "skew": 0.7, "depth": 2, "max": 40, "gap": 12.0,
			"fill": 0.6, "setback": 4.0, "w": Vector2(8, 11), "d": Vector2(6, 9), "pool": 0.6,
			"palette": ["f4efe4", "efe6d2", "e6ddd0"], "ground": "b3c08f", "edge": "8a9670"}, "Crown Hills", Vector2(2440, 2270)],
		# Southgate: suburbs of cul-de-sacs and loops, a stadium among them.
		[[[Vector2(2450, 2660), 172.5, 92.0, 0.2], [Vector2(2690, 2680), 149.5, 97.7, -0.3], [Vector2(2570, 2770), 115.0, 69.0, 0.0]],
			[[Vector2(2560, 2680), 0.1], [Vector2(2560, 2680), 3.2], [Vector2(2470, 2660), 1.4], [Vector2(2690, 2690), 1.7]],
			{"seg": 9.0, "turn": 0.22, "side_turn": 0.45, "steps": 40, "branch": 0.4, "skew": 0.5, "depth": 3, "max": 160, "gap": 9.0,
			"fill": 0.8, "setback": 2.5, "w": Vector2(5, 7), "d": Vector2(4, 6), "pool": 0.2,
			"palette": ["d8c7a8", "c9a27a", "b9785e", "e2d6bf"], "ground": "b4b998", "edge": "858a6c"}, "Southgate", Vector2(2640, 2745)],
	]
	var labels: Array = []
	for i in districts.size():
		var d: Array = districts[i]
		var under := Callable()
		if i == 0:
			under = func(area: PackedVector2Array, t: Dictionary, r: RandomNumberGenerator) -> void:
				var plaza := _blob(r, Vector2(2530, 2430), 28.0, 20.0, 0.4)
				c.draw_colored_polygon(plaza, col("7fa25a"))
				_mark_area(t, plaza, HASH)
		elif i == 3:
			under = func(area: PackedVector2Array, t: Dictionary, r: RandomNumberGenerator) -> void:
				_piers(c, area)
		elif i == 5:
			under = func(area: PackedVector2Array, t: Dictionary, r: RandomNumberGenerator) -> void:
				var park := _blob(r, Vector2(2690, 2600), 40.0, 25.0, 0.2)
				c.draw_colored_polygon(park, col("7fa25a"))
				_mark_area(t, park, HASH)
				var stadium := ellipse(Vector2(2400, 2640), 24, 16, 0.4, 0.0)
				c.draw_colored_polygon(stadium, col("d9d3c8"))
				c.draw_colored_polygon(ellipse(Vector2(2400, 2640), 17, 10, 0.4, 0.0), col("5f8a4a"))
				_mark_area(t, stadium, HASH)
		d[2]["zone"] = d[3]
		var grown := _grow(c, 1001 + i * 17, d[0], d[1], d[2], under, taken, used)
		if grown.has("area"):
			used.append(grown["area"])
		labels.append([d[3], d[4]])
	for line in boulevards:
		c.draw_polyline(line, col("8a7a5a"), 6.5, true)
	for line in boulevards:
		c.draw_polyline(line, col("f2e3b0"), 4.0, true)
	for l: Array in labels:
		_label(c, l[0], P(l[1]), 13, col("fff3c4"), 4)
	c.draw_rect(Rect2(P(Vector2(2445, 2950)), Vector2(8, 60 * S)), col("a58f68"))
	c.draw_arc(P(Vector2(2449, 3015)), 10, 0, TAU, 24, col("e2463c"), 3.0)


## Piers and cranes off the seaward side of the docks.
func _piers(c: Control, area: PackedVector2Array) -> void:
	var east := -INF
	for p in area:
		east = maxf(east, p.x)
	var done: Array[float] = []
	for p in area:
		if p.x < east - 22.0 or done.any(func(y: float) -> bool: return absf(y - p.y) < 13.0):
			continue
		done.append(p.y)
		c.draw_rect(Rect2(p + Vector2(-4, -3), Vector2(30, 6)), col("a58f68"))
		c.draw_rect(Rect2(p + Vector2(-4, -3), Vector2(30, 6)), col("4a3a30"), false, 1.0)
		c.draw_line(p + Vector2(8, -3), p + Vector2(8, -13), col("e0b030"), 2.5)
		c.draw_line(p + Vector2(8, -13), p + Vector2(20, -13), col("e0b030"), 2.5)


## Gullhaven: an old harbour town of crooked lanes packed up the slope from the fjord, a citadel above it.
func _gullhaven(c: Control) -> void:
	var blobs := [[Vector2(900, 330), 120.0, 75.0, 0.2], [Vector2(980, 440), 80.0, 120.0, -0.4], [Vector2(1080, 330), 85.0, 55.0, -0.3],
		[Vector2(900, 520), 60.0, 85.0, 0.5], [Vector2(1060, 520), 55.0, 45.0, 0.0]]
	var seeds := [[Vector2(840, 330), 0.15], [Vector2(840, 330), 0.95], [Vector2(840, 330), 1.6], [Vector2(980, 450), -1.1],
		[Vector2(980, 450), 2.3], [Vector2(980, 450), 0.4]]
	var o := {"seg": 7.0, "turn": 0.32, "side_turn": 0.45, "steps": 45, "branch": 0.5, "skew": 0.6, "depth": 4, "max": 360,
		"gap": 7.0, "fill": 0.95, "setback": 2.0, "w": Vector2(4, 7), "d": Vector2(3.5, 5.5), "street_w": 1.8,
		"palette": ["c96f4a", "e8dcc4", "d98b5f", "b55a3c", "efe3cc", "e8dcc4"], "ground": "cbbfa8", "edge": "8a7a6a", "zone": "GULLHAVEN"}
	_settlement(c, 2002, blobs, seeds, o, func(area: PackedVector2Array, taken: Dictionary, r: RandomNumberGenerator) -> void:
		var harbour := _blob(r, Vector2(820, 325), 42.0, 30.0, 0.3)
		c.draw_colored_polygon(harbour, col("5fa6c6"))
		_mark_area(taken, harbour, HASH)
		for k in 3:
			c.draw_line(P(Vector2(835, 305 + k * 16)), P(Vector2(800, 300 + k * 18)), col("a58f68"), 3.0))
	var top := P(Vector2(1095, 455))
	var fort := PackedVector2Array()
	for i in 5:
		fort.append(top + Vector2(15 + (i % 2) * 4, 0).rotated(TAU * i / 5.0 + 0.3))
	c.draw_colored_polygon(fort, col("8a7a6a"))
	fort.append(fort[0])
	c.draw_polyline(fort, col("3a2e26"), 1.5)


## Mirage: a desert sprawl strung along the Strip, which bends where the old wash did; looping suburbs off it.
func _mirage(c: Control) -> void:
	var blobs := [[Vector2(820, 1880), 120.0, 80.0, 0.5], [Vector2(970, 1960), 160.0, 100.0, 0.45], [Vector2(1130, 2050), 130.0, 95.0, 0.6],
		[Vector2(1260, 2130), 90.0, 60.0, 0.3], [Vector2(1010, 1840), 85.0, 65.0, -0.2], [Vector2(1060, 2130), 80.0, 55.0, 0.1]]
	var seeds := [[Vector2(760, 1860), 0.42], [Vector2(1000, 1985), 2.1], [Vector2(1150, 2070), -1.0], [Vector2(880, 1920), -1.4]]
	var o := {"seg": 12.0, "turn": 0.07, "side_turn": 0.32, "steps": 70, "branch": 0.32, "skew": 0.5, "depth": 3, "max": 260,
		"gap": 10.0, "fill": 0.9, "setback": 3.0, "w": Vector2(5, 8), "d": Vector2(4, 6), "skip_id": 1,
		"palette": ["e6c9a0", "f0dcb8", "d8b48a", "c9a27a"], "ground": "d9bf94", "edge": "a8865a", "zone": "MIRAGE"}
	var town := _settlement(c, 3003, blobs, seeds, o)
	var strip: PackedVector2Array = town["streets"][0][0]
	c.draw_polyline(strip, col("2a1f2e"), 11.0, true)
	c.draw_polyline(strip, col("ff4fa8"), 3.5, true)
	var neon := ["ff4fa8", "ffd75e", "5ff0e0", "b07aff", "ff8a3c"]
	var r := RandomNumberGenerator.new()
	r.seed = 404
	for i in range(1, strip.size() - 1, 2):
		var dir := (strip[i + 1] - strip[i]).normalized()
		for side: float in [-1.0, 1.0]:
			var size := Vector2(r.randf_range(9, 15), r.randf_range(7, 11))
			var centre := strip[i] + dir.orthogonal() * side * (size.y / 2.0 + 7.0)
			_house(c, centre, dir, size, col("2e2a36"))
			_house(c, centre, dir, size * 0.55, col(neon[r.randi() % neon.size()]))
	var end := strip[strip.size() - 1]
	c.draw_colored_polygon(PackedVector2Array([end + Vector2(-16, 12), end + Vector2(16, 12), end + Vector2(0, -16)]), col("3a3040"))
	c.draw_circle(strip[0], 9.0, col("ffd75e"))
	c.draw_circle(strip[0], 4.0, col("2e2a36"))


## Marshport: a town built over the delta, its streets cut short by the river's wandering channels.
func _marshport(c: Control) -> void:
	var blobs := [[Vector2(1880, 2630), 95.0, 80.0, 0.3], [Vector2(1930, 2770), 140.0, 105.0, -0.2], [Vector2(1850, 2890), 120.0, 65.0, 0.15],
		[Vector2(2020, 2860), 85.0, 60.0, -0.5]]
	var seeds := [[Vector2(1850, 2620), 0.2], [Vector2(1975, 2700), 2.9], [Vector2(1820, 2790), -0.3], [Vector2(2010, 2860), 3.3],
		[Vector2(1890, 2920), -1.4], [Vector2(1930, 2760), 1.2]]
	var o := {"seg": 8.0, "turn": 0.12, "side_turn": 0.2, "steps": 40, "branch": 0.45, "skew": 0.25, "depth": 3, "max": 300,
		"gap": 8.0, "fill": 0.9, "setback": 2.5, "w": Vector2(4, 6), "d": Vector2(3.5, 5),
		"palette": ["c96f4a", "e8dcc4", "d9a066", "8fb3a8"], "ground": "cfc6b2", "edge": "8d8572", "zone": "MARSHPORT"}
	_settlement(c, 4004, blobs, seeds, o, func(area: PackedVector2Array, taken: Dictionary, r: RandomNumberGenerator) -> void:
		var channels: Array[PackedVector2Array] = []
		var starts: Array = [[P(Vector2(1905, 2520)), PI / 2.0, 70]]
		while not starts.is_empty():
			var s: Array = starts.pop_back()
			var p: Vector2 = s[0]
			var h: float = s[1]
			var line := PackedVector2Array([p])
			for i in int(s[2]):
				h = lerpf(h + r.randf_range(-0.35, 0.35), PI / 2.0, 0.12)
				p += Vector2(6, 0).rotated(h)
				line.append(p)
				if channels.size() < 7 and i > 6 and r.randf() < 0.06:
					starts.append([p, h + (0.9 if r.randf() < 0.5 else -0.9), int(r.randf_range(15, 40))])
			channels.append(line)
		var wet: Array[PackedVector2Array] = []
		for line in channels:
			wet.append_array(Geometry2D.intersect_polyline_with_polygon(line, coast_px))
		channels = wet
		for line in channels:
			c.draw_polyline(line, col("5fa6c6"), 6.0, true)
			_mark_line(taken, line, HASH, -1)
		for line in channels:
			for i in range(8, line.size() - 1, 17):
				var dir := (line[i + 1] - line[i]).normalized().orthogonal()
				c.draw_line(line[i] - dir * 6.0, line[i] + dir * 6.0, col("f2efe6"), 2.5))


## Highcliff: villas and pools strung along lanes that wind down the ridges of Cape Heights from a hotel on top.
func _highcliff(c: Control) -> void:
	var crown := Vector2(2690, 1000)
	var blobs := [[crown, 70.0, 50.0, 0.0]]
	var seeds: Array = []
	for f: Array in [[2.3, 230.0], [3.0, 170.0], [1.65, 250.0], [0.95, 150.0], [-2.55, 140.0]]:
		blobs.append([crown + Vector2(f[1] / 2.0, 0).rotated(f[0]), f[1] / 2.0 + 25.0, 30.0, f[0]])
		seeds.append([crown, f[0]])
	var o := {"seg": 9.0, "turn": 0.45, "side_turn": 0.6, "steps": 34, "branch": 0.35, "skew": 0.8, "depth": 2, "max": 90,
		"gap": 11.0, "fill": 0.6, "setback": 4.0, "w": Vector2(6, 9), "d": Vector2(5, 7), "pool": 0.55,
		"palette": ["f4efe4", "efe6d2", "e6ddd0"], "ground": "c9c7a8", "edge": "9a987c", "zone": "HIGHCLIFF"}
	_settlement(c, 5005, blobs, seeds, o)
	var top := P(crown)
	c.draw_colored_polygon(_blob(RandomNumberGenerator.new(), crown, 16.0, 11.0, 0.3), col("f4efe4"))
	c.draw_rect(Rect2(top + Vector2(-4, 10), Vector2(12, 6)), col("4fc3e8"))


func _airport(c: Control) -> void:
	var r := Rect2(P(AIRPORT.position), AIRPORT.size * S)
	c.draw_colored_polygon(ellipse(AIRPORT.get_center(), AIRPORT.size.x / 2, AIRPORT.size.y / 2, 0.0, 0.03), col("a9b07e"))
	var a := P(AIRPORT.position + Vector2(20, 80))
	var b := P(AIRPORT.end - Vector2(20, 150))
	c.draw_line(a, b, col("4a4a4a"), 14.0)
	_dashed(c, PackedVector2Array([a, b]), col("f2efe6"), 2.0, 10.0)
	c.draw_line(P(AIRPORT.position + Vector2(60, 150)), P(AIRPORT.end - Vector2(60, 70)), col("6a6a6a"), 7.0)
	c.draw_rect(Rect2(P(AIRPORT.position + Vector2(170, 170)), Vector2(100, 30)), col("d9d3c8"))
	c.draw_rect(Rect2(P(AIRPORT.position + Vector2(330, 160)), Vector2(10, 34)), col("6a6a6a"))


## A town grown like the cities: a through road or two from its square, lanes branching off, a lumpy edge.
func _town(c: Control, at: Vector2, streets: int, per: int, reach: float, seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed * 977
	var blobs := [[at, reach * 0.8, reach * 0.6, r.randf() * PI]]
	for k in 2:
		blobs.append([at + Vector2(reach * 0.6, 0).rotated(r.randf() * TAU), reach * 0.55, reach * 0.4, r.randf() * PI])
	var seeds: Array = []
	var start := r.randf() * TAU
	for s in streets:
		seeds.append([at, start + TAU * s / streets + r.randf_range(-0.5, 0.5)])
	var o := {"seg": 8.0, "turn": 0.22, "side_turn": 0.32, "steps": int(reach * S / 8.0 * 1.4), "branch": 0.28, "skew": 0.45,
		"depth": 2, "max": streets * per / 2, "gap": 8.0, "fill": 0.85, "setback": 2.5, "w": Vector2(5, 8), "d": Vector2(4, 6),
		"palette": ["b9785e", "b9785e", "8a7a6a", "d1a46a", "c96f4a"], "street_w": 2.2, "zone": "town:%d" % seed}
	_settlement(c, seed * 31 + 7, blobs, seeds, o)
	c.draw_circle(P(at), 5.0, col("d9d3c8"))


func _village(c: Control, at: Vector2, n: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(at.x * 31 + at.y)
	var ang := r.randf() * TAU
	var a := P(at + Vector2(-35, 0).rotated(ang))
	var b := P(at + Vector2(35, 0).rotated(ang + r.randf_range(-0.5, 0.5)))
	c.draw_line(a, b, col("efe9dc"), 2.0)
	for k in n:
		var p := P(at + Vector2(r.randf_range(-32, 32), r.randf_range(-16, 16)).rotated(ang))
		var rect := Rect2(p - Vector2(3, 2.5), Vector2(r.randf_range(5, 7), r.randf_range(4, 6)))
		c.draw_rect(rect, col("b9785e") if r.randf() < 0.6 else col("8a7a6a"))
		c.draw_rect(rect, col("4a3a30"), false, 1.0)


func _ways(c: Control) -> void:
	var drain := pts(STORM_DRAIN, false, 10)
	c.draw_polyline(drain, col("5a564e"), 13.0, true)
	c.draw_polyline(drain, col("a8a398"), 10.0, true)
	c.draw_polyline(drain, col("5fa6c6"), 2.5, true)
	for run: Array in SMUGGLE_RUNS:
		_dashed(c, pts(run, false, 10), col("2bd0e0"), 2.5, 4.0)
	for t: Array in TRAILS:
		_dashed(c, pts(t, false, 8), col("7a5e3c"), 2.5, 6.0)
	var hill := pts(DOWNHILL, false, 10)
	c.draw_polyline(hill, col("f2efe6"), 5.0, true)
	_dashed(c, hill, col("8b3a1a"), 3.0, 5.0)
	for r: Array in EXTRA_ROADS:
		_stroke(c, pts(r, false, 8), "2f2f2f", "f2efe6", 3.0)
	for t: Array in TRACKS:
		_dashed(c, pts(t, false, 8), col("7a5e3c"), 2.5, 6.0)
	for r: Array in ROADS:
		_stroke(c, pts(r, false, 8), "2f2f2f", "f2efe6", 3.0)
	for f: Array in FERRIES:
		_dashed(c, pts(f, false, 8), col("bfe3f0"), 2.0, 9.0)
	var rail := pts(RAIL, false, 10)
	c.draw_polyline(rail, col("222222"), 5.0, true)
	_dashed(c, rail, col("f2efe6"), 2.0, 6.0)
	_stroke(c, pts(ROUTE1, false, 10), "3a2a10", "f0b43a", 6.0)
	_stroke(c, pts(ROUTE2, false, 10), "3a1a10", "e0703a", 5.0)
	_stroke(c, pts(ROUTE2_N, false, 10), "3a1a10", "e0703a", 5.0)
	for t: Array in TUNNELS:
		var a := P(t[0])
		var b := P(t[1])
		c.draw_line(a, b, col("6a5a4a"), 9.0)
		_dashed(c, PackedVector2Array([a, b]), col("f0b43a"), 3.0, 5.0)
	_dashed(c, PackedVector2Array([P(CABLE[0]), P(CABLE[1])]), col("c0392b"), 2.5, 6.0)
	bridge_count = BRIDGES.size() + _river_bridges(c)
	for b: Array in BRIDGES:
		var a := P(b[0])
		var z := P(b[1])
		c.draw_line(a, z, col("f2efe6"), 12.0)
		c.draw_line(a, z, col("222222") if b[2] == "Gorge Trestle" else col("f0b43a"), 6.0)
		_label(c, b[2], (a + z) / 2.0 + Vector2(0, -15), 14, Color.WHITE)


## Rival turf: a tinted halo and a dashed rim in the crew's colour round each settlement it holds.
func _turf(c: Control) -> void:
	for crew: Array in CREWS:
		var tint := col(crew[1])
		for key: String in crew[3]:
			if not zones.has(key):
				continue
			for poly in Geometry2D.offset_polygon(zones[key], 5.0):
				c.draw_colored_polygon(poly, Color(tint, 0.2))
				var rim := poly + PackedVector2Array([poly[0]])
				c.draw_polyline(rim, Color(0.1, 0.1, 0.1, 0.6), 6.5, true)
				_dashed(c, rim, tint, 4.0, 8.0)


func _flag(c: Control, at: Vector2) -> void:
	c.draw_line(at + Vector2(0, 4), at + Vector2(0, -18), col("1c2328"), 2.5)
	for i in 3:
		for j in 2:
			c.draw_rect(Rect2(at + Vector2(1 + i * 5, -18 + j * 5), Vector2(5, 5)), Color.WHITE if (i + j) % 2 == 0 else col("1c2328"))
	c.draw_rect(Rect2(at + Vector2(1, -18), Vector2(15, 10)), col("1c2328"), false, 1.5)


func _roadblock(c: Control, at: Vector2) -> void:
	c.draw_rect(Rect2(at - Vector2(13, 5), Vector2(26, 10)), col("1c2328"))
	for i in 4:
		c.draw_rect(Rect2(at + Vector2(-12 + i * 6, -4), Vector2(6, 8)), col("e03c31") if i % 2 == 0 else Color.WHITE)


func _rings(c: Control, at: Vector2) -> void:
	for k in 3:
		c.draw_arc(at, 15.0 + k * 8.0, 0, TAU, 40, Color(1, 1, 0.85, 0.5 - k * 0.14), 2.0)


func _tower(c: Control, at: Vector2) -> void:
	c.draw_line(at, at + Vector2(0, -16), col("1c2328"), 3.0)
	c.draw_rect(Rect2(at + Vector2(-4, -21), Vector2(8, 6)), col("d9d3c8"))
	c.draw_rect(Rect2(at + Vector2(-4, -21), Vector2(8, 6)), col("1c2328"), false, 1.5)


## A 10 x 10 grid (500 m squares) so co-op players can call out "meet at F7".
func _grid(c: Control) -> void:
	var step := 3072.0 / 10.0
	for i in range(1, 10):
		c.draw_line(P(Vector2(i * step, 0)), P(Vector2(i * step, 3072)), Color(1, 1, 1, 0.09), 1.5)
		c.draw_line(P(Vector2(0, i * step)), P(Vector2(3072, i * step)), Color(1, 1, 1, 0.09), 1.5)
	for i in 10:
		_label(c, "ABCDEFGHIJ"[i], P(Vector2((i + 0.5) * step, 0)) + Vector2(0, 14), 16, Color(1, 1, 1, 0.7), 4)
		_label(c, str(i + 1), P(Vector2(0, (i + 0.5) * step)) + Vector2(14, 0), 16, Color(1, 1, 1, 0.7), 4)


func _badge(c: Control, at: Vector2, kind: String, radius := 9.0) -> void:
	var k: Array = SPOT_KINDS[kind]
	c.draw_circle(at, radius + 2.0, col("1c2328"))
	c.draw_circle(at, radius, col(k[0]))
	var size := int(radius * 1.45)
	var w := font.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string(font, at + Vector2(-w / 2.0, size * 0.36), k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size,
		col("1c2328") if kind == "fixer" else Color.WHITE)


func _jump(c: Control, at: Vector2) -> void:
	var tri := PackedVector2Array([at + Vector2(-9, 6), at + Vector2(9, 6), at + Vector2(9, -7)])
	c.draw_colored_polygon(tri, col("ff5a36"))
	tri.append(tri[0])
	c.draw_polyline(tri, col("1c2328"), 2.0)


func _star(c: Control, at: Vector2, r := 9.0) -> void:
	var s := PackedVector2Array()
	for i in 10:
		s.append(at + Vector2(0, -(r if i % 2 == 0 else r * 0.45)).rotated(TAU * i / 10.0))
	c.draw_colored_polygon(s, col("ffe14d"))
	s.append(s[0])
	c.draw_polyline(s, col("1c2328"), 1.5)


func _game(c: Control) -> void:
	for p: Array in PLACES:
		if p[0] in LANDMARKS:
			_rings(c, P(p[1]))
		if p[0] in NEW_TOWERS:
			_tower(c, P(p[1]))
	_rings(c, P(Vector2(2449, 3015)))
	for at: Vector2 in CHOKEPOINTS:
		_roadblock(c, P(at) + Vector2(0, 14))
		placed.append(Rect2(P(at) + Vector2(-13, 9), Vector2(26, 10)))
	for at: Vector2 in RACES:
		_flag(c, P(at))
		placed.append(Rect2(P(at) + Vector2(-2, -19), Vector2(18, 24)))
	for at: Vector2 in JUMPS:
		placed.append(Rect2(P(at) - Vector2(10, 8), Vector2(20, 15)))
	for name: String in STASHES:
		for p: Array in PLACES:
			if p[0] == name:
				_star(c, P(p[1] + Vector2(24, -20)))
				placed.append(Rect2(P(p[1] + Vector2(24, -20)) - Vector2(10, 10), Vector2(20, 20)))
	for j: Vector2 in JUMPS:
		_jump(c, P(j))
	for kind: String in SPOTS:
		for at: Vector2 in SPOTS[kind]:
			_badge(c, P(at), kind, 13.0 if kind == "start" else 9.0)
			placed.append(Rect2(P(at) - Vector2(11, 11), Vector2(22, 22)))
	var s := P(SPOTS["start"][0])
	_fixed(c, "START", s + Vector2(0, 26), 16, col("7dff9e"), 5)


## Small bridges wherever a road crosses the river without a named one.
func _river_bridges(c: Control) -> int:
	var river := pts(RIVER, false, 10)
	var named: Array[Vector2] = []
	for b: Array in BRIDGES:
		named.append((P(b[0]) + P(b[1])) / 2.0)
	var lines: Array[PackedVector2Array] = [pts(ROUTE1, false, 10), pts(ROUTE2, false, 10)]
	for r: Array in ROADS + EXTRA_ROADS:
		lines.append(pts(r, false, 8))
	var found: Array[Vector2] = []
	for line in lines:
		for i in line.size() - 1:
			for k in river.size() - 1:
				var hit: Variant = Geometry2D.segment_intersects_segment(line[i], line[i + 1], river[k], river[k + 1])
				if hit == null:
					continue
				var h: Vector2 = hit
				if named.any(func(n: Vector2) -> bool: return n.distance_to(h) < 40.0) or found.any(func(n: Vector2) -> bool: return n.distance_to(h) < 20.0):
					continue
				found.append(h)
				var dir := (line[i + 1] - line[i]).normalized()
				c.draw_line(h - dir * 13.0, h + dir * 13.0, col("2f2f2f"), 11.0)
				c.draw_line(h - dir * 13.0, h + dir * 13.0, col("d9d3c8"), 7.0)
	return found.size()


func _icons(c: Control) -> void:
	for p: Array in PLACES:
		if p[3] == 0:
			var at := P(p[1])
			c.draw_circle(at, 5.5, col("1c2328"))
			c.draw_circle(at, 3.6, col("ffd75e"))
			placed.append(Rect2(at - Vector2(5, 5), Vector2(10, 10)))


func _labels(c: Control) -> void:
	var city := P(Vector2(2560, 2570))
	_fixed(c, "THE CITY", city, 36, Color.WHITE, 7)
	_fixed(c, "six districts", city + Vector2(0, 28), 14, col("ffe9a8"))
	_fixed(c, "VLNA AIRPORT", P(AIRPORT.get_center() + Vector2(0, -10)), 18, Color.WHITE)
	for p: Array in PLACES:
		var at := P(p[1])
		if p[3] == 3:
			_fixed(c, p[0], at, 30, Color.WHITE, 7)
			_fixed(c, p[2], at + Vector2(0, 24), 15, col("ffe9a8"))
		elif p[3] == 2:
			_fixed(c, p[0], at, 25, Color.WHITE, 6)
			_fixed(c, p[2], at + Vector2(0, 21), 14, col("ffe9a8"))
	for t: Array in [["Route 1", Vector2(1300, 175), "f0b43a", 14], ["Route 1", Vector2(160, 900), "f0b43a", 14], ["Route 2", Vector2(1600, 1960), "e0703a", 14],
			["Spire Downhill", Vector2(1390, 640), "ffb08a", 14], ["Storm Drain", Vector2(2250, 2760), "d9e6ee", 13], ["smuggling run", Vector2(1150, 95), "2bd0e0", 13],
			["Spire Pass", Vector2(1560, 760), "ffffff", 13], ["Saddle Tunnel", Vector2(1640, 470), "ffffff", 13], ["Bay Tunnel", Vector2(680, 1540), "ffffff", 13],
			["cable car", Vector2(1180, 700), "ff8a7a", 12], ["Island Railway", Vector2(1750, 1240), "ffffff", 12], ["ferry", Vector2(1400, 3060), "bfe3f0", 12],
			["prison boat", Vector2(520, 160), "bfe3f0", 12], ["Vlna River", Vector2(1940, 2150), "bfe3f0", 12]]:
		_fixed(c, t[0], P(t[1]), t[3], col(t[2]), 4)
	for p: Array in PLACES:
		if p[3] == 1:
			_place(c, p[0], p[2], P(p[1]), 19, 12, col("fff2d0"), col("ffe9a8"), 9.0)
	for p: Array in PLACES:
		if p[3] == 0:
			_place(c, p[0], p[2], P(p[1]), 13, 11, Color.WHITE, col("ffe9a8"), 13.0)


## Hill shading: a height field (mountains, mesas, the crater, rolling noise) lit from the north-west, laid over the land.
func _relief(c: Control) -> void:
	var cell := 5.0
	var n := int(W / cell)
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.0025
	noise.fractal_octaves = 3
	var peaks: Array = []
	for m: Array in MOUNTAINS:
		var r := 0.0
		for q: Vector2 in m[0]:
			r = maxf(r, q.distance_to(m[1]))
		var ring := false
		for l: Array in LAKES:
			ring = ring or (l[0] as Vector2).distance_to(m[1]) < 80.0
		peaks.append([m[1], r, r * 0.8, ring])
	var isles: Array[PackedVector2Array] = []
	for k: String in ISLES:
		isles.append(pts(ISLES[k], true, 6))
	var hts := PackedFloat32Array()
	hts.resize(n * n)
	var land := PackedByteArray()
	land.resize(n * n)
	for j in n:
		for i in n:
			var px := Vector2((i + 0.5) * cell, TOP + (j + 0.5) * cell)
			var on := inside(px, coast_px)
			if not on:
				for isle in isles:
					if inside(px, isle):
						on = true
						break
			if not on:
				continue
			var u := (px - Vector2(0, TOP)) / S
			var wet := false
			for l: Array in LAKES:
				var q := (u - (l[0] as Vector2)).rotated(-float(l[3]))
				wet = wet or pow(q.x / float(l[1]), 2) + pow(q.y / float(l[2]), 2) <= 1.0
			if wet:
				continue
			var h := 10.0 + noise.get_noise_2dv(u) * 22.0
			for pk: Array in peaks:
				var d := u.distance_to(pk[0]) / float(pk[1])
				h += float(pk[2]) * (exp(-pow(d - 0.8, 2) * 10.0) if pk[3] else exp(-d * d * 2.2))
			for m: Array in MESAS:
				h += 45.0 * clampf((float(m[1]) - u.distance_to(m[0])) / 12.0 + 0.5, 0.0, 1.0)
			var cd := u.distance_to(CRATER[0]) / float(CRATER[1])
			h += 35.0 * exp(-pow((cd - 1.0) * 4.0, 2)) - (30.0 if cd < 0.9 else 0.0)
			hts[j * n + i] = h
			land[j * n + i] = 1
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var light := Vector3(-1.0, -1.2, 1.3).normalized()
	var span := 2.0 * cell / S
	for j in range(1, n - 1):
		for i in range(1, n - 1):
			if land[j * n + i] == 0:
				continue
			var dx := (hts[j * n + i + 1] - hts[j * n + i - 1]) / span
			var dy := (hts[(j + 1) * n + i] - hts[(j - 1) * n + i]) / span
			var v := Vector3(-dx * 1.6, -dy * 1.6, 1.0).normalized().dot(light) - light.z
			if v < 0.0:
				img.set_pixel(i, j, Color(0.1, 0.07, 0.05, minf(-v * 1.1, 0.42)))
			else:
				img.set_pixel(i, j, Color(1.0, 0.97, 0.85, minf(v * 0.8, 0.22)))
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	relief_tex = ImageTexture.create_from_image(img)
	c.draw_texture_rect(relief_tex, Rect2(0, TOP, n * cell, n * cell), false)


func _label_box(text: String, at: Vector2, size: int) -> Rect2:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return Rect2(at.x - w / 2.0 - 2.0, at.y - size * 0.5, w + 4.0, size * 1.1)


func _free(box: Rect2) -> bool:
	for r in placed:
		if r.intersects(box):
			return false
	return true


## Name and subtitle placed where they hit nothing already on the map; the subtitle goes if nothing fits.
func _place(c: Control, name: String, sub: String, at: Vector2, ns: int, ss: int, nc: Color, sc: Color, line: float) -> void:
	var nw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
	var tries := [[Vector2(0, -line), Vector2(0, line * 0.9)], [Vector2(0, line), Vector2(0, line * 2.0)],
		[Vector2(0, -line * 2.0), Vector2(0, -line * 1.05)], [Vector2(nw / 2.0 + 12.0, -line * 0.45), Vector2(nw / 2.0 + 12.0, line * 0.55)],
		[Vector2(-nw / 2.0 - 12.0, -line * 0.45), Vector2(-nw / 2.0 - 12.0, line * 0.55)]]
	for t: Array in tries:
		var a := _label_box(name, at + t[0], ns)
		var b := _label_box(sub, at + t[1], ss)
		if _free(a) and _free(b):
			placed.append(a)
			placed.append(b)
			_label(c, name, at + t[0], ns, nc, 4)
			_label(c, sub, at + t[1], ss, sc, 4)
			return
	for t: Array in tries:
		var a := _label_box(name, at + t[0], ns)
		if _free(a):
			placed.append(a)
			_label(c, name, at + t[0], ns, nc, 4)
			return
	_label(c, name, at + tries[0][0], ns, nc, 4)


func _fixed(c: Control, text: String, at: Vector2, size: int, colour: Color, outline := 5) -> void:
	placed.append(_label_box(text, at, size))
	_label(c, text, at, size, colour, outline)


func _side(c: Control) -> void:
	c.draw_string(font, Vector2(24, 42), "COME UP  -  island concept v3  ·  %s" % ("map" if layer == "map" else "game layer"), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, col("f2e6c4"))
	c.draw_string(font, Vector2(W - 400, 40), "5 x 5 km  ·  north up  ·  not built yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col("c9c2b0"))
	var x := W + 24.0
	var y := TOP + 34.0
	c.draw_string(font, Vector2(x, y), "Land", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col("f2e6c4"))
	y += 14
	for row: Array in LEGEND:
		c.draw_rect(Rect2(x, y, 26, 16), col(row[1]))
		c.draw_string(font, Vector2(x + 38, y + 14), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		y += 24
	y += 22
	c.draw_string(font, Vector2(x, y), "Ways", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col("f2e6c4"))
	y += 20
	var ways := [["Route 1 (coast loop)", "f0b43a", 6.0], ["Route 2 (island spine)", "e0703a", 5.0], ["Country road", "f2efe6", 3.0],
		["Dirt track", "7a5e3c", 2.5], ["Island Railway", "222222", 5.0], ["Cable car", "c0392b", 2.5], ["Ferry", "bfe3f0", 2.0]]
	for w: Array in ways:
		c.draw_line(Vector2(x, y + 8), Vector2(x + 30, y + 8), col(w[1]), w[2])
		c.draw_string(font, Vector2(x + 40, y + 14), w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		y += 25
	c.draw_circle(Vector2(x + 14, y + 8), 5.5, col("1c2328"))
	c.draw_circle(Vector2(x + 14, y + 8), 3.6, col("ffd75e"))
	c.draw_string(font, Vector2(x + 40, y + 14), "Place to visit", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 46
	if layer == "game":
		y = _side_game(c, x, y)
	c.draw_line(Vector2(x, y), Vector2(x + 500.0 / K * S, y), Color.WHITE, 5.0)
	c.draw_string(font, Vector2(x, y - 10), "500 m  (one grid square)", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 46
	_side_notes(c, x, y)


func _side_game(c: Control, x: float, y: float) -> float:
	c.draw_string(font, Vector2(x, y), "The game", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col("f2e6c4"))
	y += 16
	for kind: String in SPOT_KINDS:
		_badge(c, Vector2(x + 14, y + 9), kind)
		c.draw_string(font, Vector2(x + 40, y + 15), SPOT_KINDS[kind][2], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		y += 26
	_jump(c, Vector2(x + 14, y + 9))
	c.draw_string(font, Vector2(x + 40, y + 15), "Stunt jump (%d)" % JUMPS.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 26
	_star(c, Vector2(x + 14, y + 9))
	c.draw_string(font, Vector2(x + 40, y + 15), "Hidden stash (%d)" % STASHES.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 26
	_flag(c, Vector2(x + 8, y + 18))
	c.draw_string(font, Vector2(x + 40, y + 15), "Race / challenge (%d)" % RACES.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 26
	_roadblock(c, Vector2(x + 14, y + 9))
	c.draw_string(font, Vector2(x + 40, y + 15), "Chokepoint (police roadblock)", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 26
	c.draw_arc(Vector2(x + 14, y + 9), 9.0, 0, TAU, 24, Color(1, 1, 0.85, 0.8), 2.0)
	c.draw_string(font, Vector2(x + 40, y + 15), "Landmark seen from afar", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 26
	_dashed(c, PackedVector2Array([Vector2(x, y + 9), Vector2(x + 28, y + 9)]), col("8b3a1a"), 3.0, 5.0)
	c.draw_string(font, Vector2(x + 40, y + 15), "Downhill bike trail", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 26
	_dashed(c, PackedVector2Array([Vector2(x, y + 9), Vector2(x + 28, y + 9)]), col("2bd0e0"), 2.5, 4.0)
	c.draw_string(font, Vector2(x + 40, y + 15), "Smuggling run (boat)", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	y += 40
	c.draw_string(font, Vector2(x, y), "Rival crews (turf)", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col("f2e6c4"))
	y += 14
	for crew: Array in CREWS:
		_dashed(c, PackedVector2Array([Vector2(x, y + 9), Vector2(x + 28, y + 9)]), col(crew[1]), 4.0, 6.0)
		c.draw_string(font, Vector2(x + 40, y + 14), crew[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col(crew[1]).lightened(0.25))
		c.draw_string(font, Vector2(x + 40, y + 32), crew[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col("c9c2b0"))
		y += 42
	c.draw_string(font, Vector2(x + 40, y + 10), "Riverbend & farm towns: free to take", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col("c9c2b0"))
	return y + 64


func _side_notes(c: Control, x: float, y: float) -> void:
	var land_km2 := _area(coast_px) / (S * S) * K * K / 1000000.0
	var towns := 0
	var small := 0
	for p: Array in PLACES:
		if p[3] == 1 or p[3] == 3:
			towns += 1
		elif p[3] == 0:
			small += 1
	var notes := ["On the island:", "· land %.0f km² (the game's island today: ~6)" % land_km2, "· grid squares of 500 m for callouts","· 5 cities, each its own shape:", "  the City (sprawl), Gullhaven (old lanes),",
		"  Mirage (the Strip), Marshport (delta),", "  Highcliff (ridge lanes)", "· %d more towns" % (towns - 4), "· %d villages & hamlets" % VILLAGES.size(),
		"· %d places to visit" % small, "· 7 islands: Ember Isle (volcano),", "  Gull Isle (prison), Fort Rook,",
		"  Coral Keys, Seal Rocks, Monk Isle", "· %d bridges, 2 tunnels, a railway" % bridge_count,
		"  with 8 stations, 6 marinas,", "  a cable car, 4 ferry runs",
		"", "The story opens the map:", "1  the City: start in Riverbend, in debt",
		"2  Vlna, Delta & Inlet bridges open:", "   Millbrook, Marshport, Mirage",
		"3  Spire Pass & Saddle Tunnel open:", "   Gullhaven, the north, the Cape",
		"·  islands: by boat, any time"]
	for n: String in notes:
		c.draw_string(font, Vector2(x, y), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col("d8d2c2") if n.begins_with("·") or n.begins_with(" ") else col("f2e6c4"))
		y += 20
