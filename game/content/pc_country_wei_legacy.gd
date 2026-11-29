extends RefCounted
## The other Wei ExType=28 rows of native 4.6.1.0, Model 47.

const HEROES := {
	"gz_32008": {"name": "张郃", "camp": "wei", "half_fish": 4, "female": false, "avatar": 50, "skills": ["qiaobian"]},
	"gz_32012": {"name": "荀彧", "camp": "wei", "half_fish": 3, "female": false, "avatar": 35, "skills": ["quhu", "jieming"]},
	"gz_32013": {"name": "曹丕", "camp": "wei", "half_fish": 3, "female": false, "avatar": 32013, "skills": ["fangzhu", "xingshang"]},
}

const SPELLS := {
	"qiaobian": {"id": 122, "name": "巧变", "desc": "你可以弃置一张手牌并跳过一个阶段。若你以此法跳过摸牌阶段，你可以获得至多两名角色的各一张手牌；若你以此法跳过出牌阶段，你可以将一名角色场上的一张牌置入另一名角色区域里的相应位置。"},
	"quhu": {"id": 92, "name": "驱虎", "desc": "出牌阶段限一次，你可以与一名体力值大于你的角色拼点。若你赢，该角色对其攻击范围内你选择的一名角色造成1点伤害；若你没赢，该角色对你造成1点伤害。"},
	"jieming": {"id": 93, "name": "节命", "desc": "当你受到伤害后，你可以令一名角色将手牌摸至X张（X为其体力上限且最多为5）。"},
	"fangzhu": {"id": 106, "name": "放逐", "desc": "当你受到伤害后，你可以令一名其他角色翻面，然后该角色摸X张牌（X为你已损失的体力值）。"},
	"xingshang": {"id": 105, "name": "行殇", "desc": "当其他角色死亡时，你可以获得其所有的牌。"},
}

# ChrCfgSel.lua:3919–3921; later non-standard generals are not in this pool.
const BONDS := [["gz_32013", "gz_32006"]]
