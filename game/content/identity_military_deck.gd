extends RefCounted
## Complement of the v14 local deck to standard + EX + Military (with 木牛流马).
## The original PC client supplies spell/face IDs; public identity card tables
## establish physical multiplicities. No contemporary event-limited deck is implied.

# SpellId.lua:25–38,95–99,191–192,1804. 12134 supplies the native Wooden Ox
# artwork; the standard identity skill is not the 国战 variant at that ID.
const RETAIL_ART := {
	"chitu": 17, "zixin": 18, "dawan": 19, "jueying": 20, "dilu": 21, "zhuahuang": 22,
	"cixiong": 24, "qinglong": 26, "zhangba": 27, "guanshi": 28, "fangtian": 29, "qilin": 30,
	"guding": 86, "zhuque": 87, "tengjia": 88, "baiyin": 89, "hualiu": 90,
	"renwang": 200, "hanbing": 201, "muniu": 12134,
}
const SLOTS := ["weapon", "armor", "offensive_mount", "defensive_mount", "treasure"]
const RANGES := {
	"zhuge": 1, "qinggang": 2, "cixiong": 2, "hanbing": 2, "guding": 2,
	"qinglong": 3, "zhangba": 3, "guanshi": 3, "fangtian": 4, "zhuque": 4, "qilin": 5,
}

const COMPLEMENT := [
	["heart", 8, "shan"], ["heart", 9, "shan"], ["heart", 11, "shan"], ["heart", 12, "shan"],
	["diamond", 6, "shan"], ["diamond", 7, "shan"], ["diamond", 8, "shan"], ["diamond", 10, "shan"], ["diamond", 11, "shan"],
	["heart", 5, "tao"], ["heart", 6, "tao"], ["diamond", 2, "tao"], ["diamond", 3, "tao"],
	["heart", 1, "wuxie"], ["heart", 13, "wuxie"], ["spade", 13, "wuxie"],
	["spade", 2, "cixiong"], ["spade", 5, "qinglong"], ["spade", 12, "zhangba"],
	["diamond", 5, "guanshi"], ["diamond", 12, "fangtian"], ["heart", 5, "qilin"],
	["spade", 2, "hanbing"], ["spade", 1, "guding"], ["diamond", 1, "zhuque"],
	["club", 2, "renwang"], ["spade", 2, "tengjia"], ["club", 2, "tengjia"], ["club", 1, "baiyin"],
	["heart", 5, "chitu"], ["diamond", 13, "zixin"], ["spade", 13, "dawan"],
	["spade", 5, "jueying"], ["club", 5, "dilu"], ["heart", 13, "zhuahuang"], ["diamond", 13, "hualiu"],
	["diamond", 5, "muniu"],
]
