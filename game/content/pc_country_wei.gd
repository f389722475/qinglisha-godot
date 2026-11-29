extends RefCounted
## Original PC 4.6.1.0 Model 47 / Section 11, versioned Wei cohort.

const HEROES := {
	"gz_32002": {"name": "夏侯惇", "camp": "wei", "half_fish": 5, "female": false, "avatar": 313, "skills": ["ganglie"]},
	"gz_32003": {"name": "张辽", "camp": "wei", "half_fish": 4, "female": false, "avatar": 314, "skills": ["tuxi"]},
	"gz_32004": {"name": "许褚", "camp": "wei", "half_fish": 4, "female": false, "avatar": 19, "skills": ["luoyi"]},
	"gz_32005": {"name": "郭嘉", "camp": "wei", "half_fish": 3, "female": false, "avatar": 32005, "skills": ["tiandu", "yiji"]},
	"gz_32007": {"name": "夏侯渊", "camp": "wei", "half_fish": 4, "female": false, "avatar": 28, "skills": ["shensu"]},
	"gz_32010": {"name": "曹仁", "camp": "wei", "half_fish": 4, "female": false, "avatar": 30011, "skills": ["jushou"]},
	"gz_32011": {"name": "典韦", "camp": "wei", "half_fish": 4, "female": false, "avatar": 34, "skills": ["qiangxi"]},
	"gz_32014": {"name": "乐进", "camp": "wei", "half_fish": 4, "female": false, "avatar": 32014, "skills": ["xiaoguo"]},
}

const SPELLS := {
	"ganglie": {"id": 49, "name": "刚烈", "desc": "当你受到伤害后，你可以进行判定，若结果不为红桃，则伤害来源选择一项：1.弃置两张手牌；2.受到你造成的1点伤害。"},
	"tuxi": {"id": 11034, "name": "突袭", "desc": "摸牌阶段，你可以少摸任意张牌并获得等量的其他角色各一张手牌。"},
	"luoyi": {"id": 2142, "name": "裸衣", "desc": "摸牌阶段结束时，你可以弃一张牌。若如此做，你本回合使用【杀】或【决斗】对目标角色造成的伤害+1。"},
	"tiandu": {"id": 51, "name": "天妒", "desc": "当你的判定牌生效后，你可以获得此牌。"},
	"yiji": {"id": 52, "name": "遗计", "desc": "当你受到伤害后，你可以观看牌堆顶的两张牌，然后将这些牌交给任意角色。"},
	"shensu": {"id": 12137, "name": "神速", "desc": "你可做出如下选择： 1.跳过判定和摸牌阶段； 2.跳过出牌阶段。 每选一项，你视为使用一张无距离限制的普通【杀】。"},
	"jushou": {"id": 12001, "name": "据守", "desc": "结束阶段，你可以发动此技能。然后你摸X张牌（X为此时亮明势力数），弃置一张手牌，若以此法弃置的是装备牌，则改为你使用之。若X大于2，则你将武将牌翻面。"},
	"qiangxi": {"id": 12138, "name": "强袭", "desc": "出牌阶段限一次，你可对自己造成1点伤害或弃置一张武器牌，然后对你攻击范围内的一名其他角色造成1点伤害。"},
	"xiaoguo": {"id": 2100, "name": "骁果", "desc": "其他角色的结束阶段，你可以弃置一张基本牌，然后该角色选择一项：1.弃置一张装备牌，你摸一张牌；2.受到你造成的1点伤害。"},
}

const BONDS := [["gz_32000", "gz_32004"], ["gz_32000", "gz_32011"], ["gz_32002", "gz_32007"]]
