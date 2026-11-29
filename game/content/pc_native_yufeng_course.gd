extends RefCounted
## YuFengCfg.lua: original trial itinerary, not a retail server fixture.
## Geometry from FlappyBirdCfg.lua, pinned and matched across x64/x86.
const ID := "pc_4610_trial_1"
const RANGE := 2700
const ROUTE := [
	["tengman_2", 1080, 450],
	["tengman_1", 1880, 450],
	["tengman_4", 2430, 370],
	["shan_9", 400, 50],
	["shan_4", 775, -50],
	["shan_6", 1025, 150],
	["shan_8", 470, 100],
	["shan_4", 730, 550],
	["shan_2", 1500, 0],
	["shan_5", 1400, 500],
	["star", 630, 220],
	["star", 1350, 275],
	["shan_2", 1750, 320],
	["shan_9", 1900, 100],
	["shan_8", 2450, 200],
	["shan_1", 2220, 470],
	["shan_2", 2675, 350],
	["star", 2650, 150],
]
const TERRAIN := {
	"shan_1": { "picture": "fb_mountain_1.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-85, 88), Vector2(-56, 34), Vector2(-10, 0), Vector2(18, -18), Vector2(85, 95), Vector2(50, 136), Vector2(-14, 131)] },
	"shan_2": { "picture": "fb_mountain_2.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-85, 88), Vector2(-56, 34), Vector2(-10, 0), Vector2(18, -18), Vector2(85, 95), Vector2(50, 136), Vector2(-14, 131)] },
	"shan_3": { "picture": "fb_mountain_3.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-78, 40), Vector2(-28, -47), Vector2(-2, -108), Vector2(66, -44), Vector2(94, 86), Vector2(50, 136), Vector2(16, 122), Vector2(-46, 138), Vector2(-94, 122)] },
	"shan_4": { "picture": "fb_mountain_4.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-82, -128), Vector2(-39, -46), Vector2(19, -111), Vector2(127, 73), Vector2(-16, 135), Vector2(-85, 127), Vector2(-103, 18), Vector2(-137, -51), Vector2(-113, -105)] },
	"shan_5": { "picture": "fb_mountain_5.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-108, -107), Vector2(-76, -136), Vector2(-30, -110), Vector2(3, -139), Vector2(89, -100), Vector2(87, -3), Vector2(131, 26), Vector2(152, 59), Vector2(140, 103), Vector2(106, 91), Vector2(86, 139), Vector2(-77, 137), Vector2(-153, 72), Vector2(-144, 26), Vector2(-84, -63)] },
	"shan_6": { "picture": "fb_mountain_6.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-172, -172), Vector2(-140, -210), Vector2(180, -204), Vector2(161, -115), Vector2(136, 28), Vector2(87, 26), Vector2(58, 174), Vector2(26, 178), Vector2(-5, 122), Vector2(-62, 127), Vector2(-150, 40), Vector2(-65, -2)] },
	"shan_7": { "picture": "fb_mountain_7.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-140, -210), Vector2(-95, -142), Vector2(-43, -133), Vector2(50, -46), Vector2(88, -51), Vector2(100, -110), Vector2(120, -205)] },
	"shan_8": { "picture": "fb_mountain_8.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-127, -207), Vector2(156, -204), Vector2(68, -52), Vector2(-28, 90), Vector2(-67, 75), Vector2(-90, 44), Vector2(-94, -10), Vector2(-112, -68), Vector2(-158, -123)] },
	"shan_9": { "picture": "fb_mountain_9.png", "scale": Vector2(1, 1), "radius": 0, "edges": [Vector2(-164, -209), Vector2(170, -209), Vector2(100, -39), Vector2(84, 56), Vector2(2, 86), Vector2(-71, 68), Vector2(-92, 4), Vector2(-160, -23), Vector2(-171, -50), Vector2(-121, -104)] },
	"star": { "picture": "fb_star.png", "scale": Vector2(1, 1), "radius": 25, "edges": [] },
	"tengman_1": { "picture": "fb_tengman_1.png", "scale": Vector2(2.5, 2.5), "radius": 0, "edges": [] },
	"tengman_2": { "picture": "fb_tengman_2.png", "scale": Vector2(1.7, 1.7), "radius": 0, "edges": [] },
	"tengman_3": { "picture": "fb_tengman_3.png", "scale": Vector2(1, 1), "radius": 0, "edges": [] },
	"tengman_4": { "picture": "fb_tengman_4.png", "scale": Vector2(1.3, 1.3), "radius": 0, "edges": [] },
}
