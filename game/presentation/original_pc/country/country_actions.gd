extends RefCounted
## Localized labels for legal, revision-bound country choices. This helper
## neither invents a command nor queries hidden state.

const C := preload("res://content/identity_catalog.gd")
const Country := preload("res://content/country_catalog.gd")
const TARGETED := ["gz_cut", "gf_gu_give", "wei_give"]
const MATERIAL := ["gz_junwei", "gz_pearl_select", "sb_gear_discard", "sb_extra_pay",
	"sb_select_marked", "gf_gu_select"]
const MULTI := ["gz_diaohu"]
const ZONES := ["dismantle", "ice_pick", "gf_hao_card", "wh_source_discard", "fankui_pick", "shu_lieren_take", "qun_chuli_pick", "qun_sijian_pick", "qun_jianchu_pick", "qun_kuangfu_pick"]
const PRIVATE_READS := ["gz_read", "pcgz_read"]
const PRACTICE_TARGET_ACTIONS := ["pcgz_mark_target", "pcgz_lijian_target", "wei_target", "shu_target", "wu_target", "qun_target"]
const PRACTICE_TARGET_KINDS := ["pcgz_vanguard_target", "pcgz_lijian_first", "pcgz_lijian_second",
	"wei_shensu", "wei_tuxi", "wei_qiangxi_target",
	"wei_qiao_hands", "wei_qiao_first", "wei_qiao_second", "wei_quhu_peer", "wei_quhu_hit", "wei_jieming", "wei_fangzhu",
	"shu_longdan_hurt", "shu_longdan_heal", "shu_rende_peer", "shu_fangquan_peer", "shu_shushen",
	"wu_yinghun_peer", "wu_fenxun", "wu_haoshi_peer", "wu_duanbing", "wu_fanjian_peer", "wu_jieyin_peer",
	"wu_tianyi_peer", "wu_dimeng_first", "wu_dimeng_second", "wu_zhijian_peer",
	"wu_mouduan_first", "wu_mouduan_second", "wu_tianxiang_peer",
	"qun_chuli_targets", "qun_shuangren_peer", "qun_shuangren_sha", "qun_qingcheng_peer",
	"qun_qingcheng_next", "qun_sijian", "qun_lirang_peer", "qun_leiji", "qun_luanwu_aim"]
const WU_PLAY := ["wu_fanjian", "wu_jieyin", "wu_tianyi", "wu_dimeng", "wu_zhijian", "wu_dushi_fire"]
const WU_MULTI := ["wu_yinghun_pay", "wu_haoshi_give", "wu_dimeng_pay", "wu_jieyin_pay"]
const QUN_PLAY := ["qun_chuli", "qun_luanji", "qun_luanwu", "qun_xiongyi", "qun_huoshui", "qun_qingcheng"]
const QUN_MULTI := ["qun_lirang_pay", "qun_luanji_pay", "qun_luanwu_spear", "qun_limit_pay", "qun_beige_discard"]
const MARK_KEYS := {"pcgz_vanguard_begin": "gz_vanguard", "pcgz_fish_draw": "gz_fish", "pcgz_fish_keep": "gz_fish",
	"pcgz_bond_draw": "gz_bond", "pcgz_bond_peach": "gz_bond"}
const LABELS := {
	"qun_chuli": "除疠", "qun_luanji": "乱击", "qun_luanwu": "乱武", "qun_xiongyi": "雄异", "qun_huoshui": "祸水 · 明置",
	"qun_qingcheng": "倾城", "qun_commit": "确定所选", "qun_main": "主将", "qun_vice": "副将",
	"qun_take": "获得一张", "qun_strip": "弃置一张", "qun_lose_hp": "失去1点体力", "qun_discard_all": "弃置所有手牌",
	"qun_spear": "发动丈八蛇矛",
	"gz_main": "明置主将", "gz_vice": "明置副将", "gz_both": "同时明置",
	"gz_look_hand": "观看手牌", "gz_look_main": "观看暗置主将", "gz_look_vice": "观看暗置副将",
	"gz_ack": "收起", "gz_fei_hand": "获得一张手牌", "gz_fei_fish": "获得阴阳鱼",
	"gz_fish_draw": "阴阳鱼 · 摸一张", "gz_pearl_begin": "制衡", "gz_pearl_exchange": "摸取等量牌",
	"gz_ox_store": "木牛 · 扣置一张", "gz_ox_take": "木牛 · 获得全部",
	"sb_draw": "摸牌", "sb_heal": "回复体力", "sb_show_main": "明置主将", "sb_show_vice": "明置副将",
	"sb_lose_hp": "失去1点体力", "sb_strip": "弃置全部装备", "sb_lightning_damage": "受到1点雷电伤害",
	"sb_protect": "发动护心镜", "sb_send": "交给该角色",
	"gf_hao_sha": "视为使用杀", "gf_hao_gain": "获得其一张牌", "gf_hao_discard": "弃置其一张牌",
	"gf_ke_draw": "摸牌", "gf_gu_commit": "完成弃牌",
	"wh_let_discard": "令其弃两种类别", "wh_choose_one": "由你弃一张",
	"abolish_weapon": "废除武器栏", "abolish_armor": "废除防具栏",
	"abolish_offensive_mount": "废除进攻坐骑栏", "abolish_defensive_mount": "废除防御坐骑栏",
	"abolish_treasure": "废除宝物栏", "abolish_combined_mount": "废除坐骑栏",
	"pcgz_zhiheng": "制衡", "pcgz_balance_commit": "弃牌并摸牌",
	"pcgz_lijian": "离间", "pcgz_vanguard_begin": "先驱", "pcgz_fish_draw": "阴阳鱼 · 摸牌", "pcgz_fish_keep": "阴阳鱼 · 手牌上限+2",
	"pcgz_bond_draw": "珠联璧合 · 摸牌", "pcgz_bond_peach": "珠联璧合 · 当桃",
	"pcgz_kuanggu_draw": "摸一张", "pcgz_kuanggu_heal": "回复体力",
	"pcgz_first_jianxiong": "先发动奸雄", "pcgz_first_fankui": "先发动反馈",
	"wei_start_qiangxi": "强袭", "wei_self_damage": "对自己造成伤害",
	"wei_start_quhu": "驱虎", "wei_qiao_commit": "获得所选角色手牌",
	"wei_commit": "确定目标", "wei_discard_two": "弃两张手牌", "wei_suffer": "受到一点伤害",
	"shu_rende": "仁德 · 赠牌", "shu_fangquan": "发动放权",
	"shu_star_done": "完成观星（余牌置底）",
	"wu_dushi_fire": "度势 · 移去三张节", "wu_fanjian": "反间", "wu_jieyin": "结姻",
	"wu_tianyi": "天义", "wu_dimeng": "缔盟", "wu_zhijian": "直谏",
	"wu_tian_hurt": "受到1点伤害，然后按已损失体力摸牌", "wu_tian_lose": "失去1点体力，然后获得这张天香牌",
	"wu_fanjian_lose": "失去1点体力", "wu_commit": "确认所选牌",
}
const PROMPTS := {
	"qun_chuli_targets": "除疠 · 选择 1–3 名势力不同或未确定势力的其他角色",
	"qun_chuli_self": "除疠 · 选择自己要弃的一张牌",
	"qun_chuli_pick": "除疠 · 弃置该角色的一张手牌或装备",
	"qun_luanwu_use": "乱武 · 对距离最小的一名其他角色使用杀，或失去1点体力",
	"qun_luanwu_aim": "乱武 · 丈八蛇矛，选择最近的一名角色",
	"qun_shuangren_peer": "双刃 · 选择一名有手牌的其他角色拼点",
	"qun_shuangren_first": "双刃 · 秘密选定拼点牌",
	"qun_shuangren_second": "双刃 · 双方选定后同时亮牌",
	"qun_shuangren_sha": "双刃 · 对拼点对象或其同势力的另一名角色使用杀",
	"qun_qingcheng_pay": "倾城 · 选择一张黑色牌；装备牌可再次选择目标",
	"qun_qingcheng_peer": "倾城 · 选择主副将均明置的其他角色",
	"qun_qingcheng_next": "倾城 · 可再选择一名主副将均明置的其他角色",
	"qun_qingcheng_slot": "倾城 · 选择暗置目标的主将或副将",
	"qun_sijian": "死谏 · 失去最后手牌，可弃置一名其他角色的一张牌",
	"qun_sijian_pick": "死谏 · 弃置对方的一张牌",
	"qun_lirang_peer": "礼让 · 选择所选弃牌的接收者",
	"qun_jianchu": "鞬出 · 弃置目标一张牌；装备禁闪，其余则交付此杀",
	"qun_jianchu_pick": "鞬出 · 弃置该角色的一张牌",
	"qun_weimu": "帷幕 · 可明置武将，取消这张黑色锦囊对你的指定",
	"qun_mingshi": "名士 · 伤害来源有暗将，可明置武将令伤害减1",
	"qun_guidao": "鬼道 · 选择一张黑色牌替换判定，获得原判定牌",
	"qun_leiji": "雷击 · 选择一名角色判定，黑桃则造成2点雷电伤害",
	"qun_luanji_draw": "乱击 · 已打出闪，是否摸一张牌？",
	"qun_beige": "悲歌 · 弃置一张牌，令受伤角色进行判定",
	"qun_kuangfu": "狂斧 · 选择获得或弃置对方的一张牌",
	"qun_kuangfu_pick": "狂斧 · 选择对方的一张牌",
	"qun_wansha": "完杀 · 明置武将，限制本回合的其他救援者使用桃？",
	"qun_suishi_draw": "随势 · 同势力角色造成濒死，可明置武将并摸一张",
	"qun_suishi_death": "随势 · 同势力角色阵亡，失去1点体力或弃置所有手牌",
	"qun_duanchang": "断肠 · 选择杀死你的角色永久失效的武将位",
	"gz_reveal": "准备阶段 · 是否明置武将？",
	"gz_discard": "以逸待劳 · 选择手牌或装备弃置",
	"gz_read": "知己知彼 · 仅你可见",
	"gz_sanjian": "三尖两刃刀 · 弃一张手牌，选择追击目标",
	"gz_feilong_hit": "飞龙夺凤 · 选择一项",
	"gz_ox_end": "木牛流马 · 可扣置一张，或取回其中的牌",
	"gz_pearl_pay": "定澜夜明珠 · 选择弃置牌，再摸取等量牌",
	"sb_feast": "联军盛宴 · 摸牌或回复体力",
	"sb_chiling": "敕令 · 明置武将、弃装备或失去体力",
	"sb_flood": "水淹七军 · 弃装备或受到雷电伤害",
	"sb_mirror": "护心镜 · 弃置此防具，防止这次伤害？",
	"sb_xie_pay": "挟天子以令诸侯 · 弃一张牌，获得额外回合",
	"sb_lianheng": "连横 · 选一张带连横标记的牌后交给目标",
	"gf_hao_reply": "号令天下 · 用杀、处理目标的一张牌或放弃",
	"gf_hao_pay": "号令天下 · 弃一张牌作为用杀的代价",
	"gf_ke_reply": "克复中原 · 选择杀的目标，或摸牌",
	"gf_gu_assign": "固国安邦 · 选择一张刚弃的牌与同势力目标",
	"wh_self_discard": "文和乱武 · 选择不同类别的手牌弃置",
	"jw_zhenchao_discard": "镇朝睚眦 · 弃置一张手牌或装备",
	"ae_banner": "盟军大纛 · 弃置两张牌可防止伤害",
	"ae_abolish": "霸王凶刃 · 选择废除的装备栏",
	"pcgz_luoshen": "洛神 · 是否判定？黑色可继续，结束后获得所有黑色判定牌。",
	"pcgz_shuangxiong": "双雄 · 是否以判定代替摸牌？",
	"pcgz_biyue": "结束阶段 · 是否发动闭月，摸一张牌？",
	"pcgz_wushuang": "无双 · 是否明置武将并发动？",
	"pcgz_lijian_pay": "离间 · 选择一张牌作为代价",
	"pcgz_lijian_first": "离间 · 选择使用决斗的男性角色",
	"pcgz_lijian_second": "离间 · 选择决斗的目标",
	"pcgz_vanguard_target": "先驱 · 选择一名有暗将的角色",
	"pcgz_inspect": "先驱 · 选择要查看的暗置武将",
	"pcgz_read": "先驱 · 仅你可见",
	"pcgz_kuanggu": "狂骨 · 可回复一点体力或摸一张牌",
	"pcgz_damage_order": "选择先发动的技能",
	"wei_luoyi": "裸衣 · 摸牌阶段结束，可弃一张牌，本回合杀和决斗伤害+1。",
	"wei_qiangxi_cost": "强袭 · 选一张武器牌弃置，或对自己造成一点伤害。",
	"wei_qiangxi_target": "强袭 · 选择攻击范围内的一名角色。",
	"wei_jushou_pay": "据守 · 选择一张手牌弃置，若为装备牌则改为使用。",
	"wei_xiaoguo": "骁果 · 可弃一张基本牌，令当前角色弃置装备牌或受伤。",
	"wei_xiaoguo_reply": "骁果 · 弃一张装备牌并令发动者摸一张，或受到一点伤害。",
	"wei_ganglie": "刚烈 · 是否进行判定？非红桃时对方弃两张手牌或受到一点伤害。",
	"wei_ganglie_reply": "刚烈 · 弃置两张手牌，或受到一点伤害。",
	"wei_tiandu": "天妒 · 是否获得最终判定牌？",
	"wei_yiji": "遗计 · 是否查看牌堆顶两张牌并分配？",
	"wei_yiji_give": "遗计 · 仅你可见。选择一张牌和接收者，可以留给自己。",
	"wei_qiao_first": "巧变 · 选择两名角色，移动场上一张牌",
	"wei_qiao_board": "巧变 · 选择一张能放入对侧相应区域的牌",
	"wei_quhu_peer": "驱虎 · 选择一名体力值比你高且有手牌的角色",
	"wei_pindian_first": "驱虎 · 选择一张手牌拼点。双方选定前不亮牌",
	"wei_pindian_second": "驱虎 · 请秘密选择一张手牌拼点",
	"wei_jieming": "节命 · 可令一名角色将手牌补至其体力上限，最多补至五张",
	"shu_guanxing": "观星 · 是否查看并调整牌堆顶？",
	"shu_shenzhi": "神智 · 弃置所有手牌；弃牌数达到当前体力时回复一点。",
	"shu_zaiqi": "再起 · 可改为亮出等同已损失体力的牌，红桃回血，其余获得。",
	"shu_rende_peer": "仁德 · 选择本阶段还未收过仁德牌的角色",
	"shu_rende_basic": "仁德 · 可视为使用一张基本牌",
	"shu_fangquan_pay": "放权 · 可弃一张手牌，让一名其他角色获得额外回合。",
	"shu_fangquan_peer": "放权 · 选择获得额外回合的角色",
	"shu_tieqi_slot": "铁骑 · 选择一张已明置的武将牌，其非锁定技本回合失效。",
	"shu_longdan_hurt": "龙胆 · 转化的杀被闪抵消，可对另一名角色造成一点伤害。",
	"shu_longdan_heal": "龙胆 · 你的闪抵消了杀，可令另一名角色回复一点体力。",
	"shu_niepan": "涅槃 · 是否弃置区域牌、复原武将牌，摸三张并回复至三点？",
	"shu_kongcheng": "空城 · 是否明置武将，取消本次杀或决斗对你的效果？",
	"shu_xiangle_reveal": "享乐 · 是否明置武将，让使用者弃一张基本牌？",
	"shu_xiangle_pay": "享乐 · 弃一张基本手牌，否则此杀对目标无效。",
	"shu_nanman": "南蛮入侵 · 是否明置武将并发动技能？",
	"shu_lieren_first": "烈刃 · 是否选择一张手牌与目标拼点？",
	"shu_lieren_second": "烈刃 · 秘密选择一张手牌，双方选定后同时亮牌。",
	"shu_lieren_take": "烈刃 · 你赢了拼点，获得目标一张牌。",
	"wu_yinghun_peer": "英魂 · 选择一名其他角色",
	"wu_yingzi": "英姿 · 明置武将，多摸一张，并以体力上限作为手牌上限。",
	"wu_haoshi": "好施 · 可多摸两张；超过五张后须交出一半手牌。",
	"wu_keji": "克己 · 本出牌阶段没有使用过两种颜色的牌，手牌上限 +4。",
	"wu_haoshi_peer": "好施 · 选择一名手牌最少的其他角色",
	"wu_fenxun": "奋迅 · 可选择一名其他角色，本回合你对其距离视为1。",
	"wu_fenji": "奋激 · 可令回合结束时没有手牌的角色摸两张，然后你失去一点体力。",
	"wu_guzheng_return": "固政 · 将此阶段弃置的一张手牌交还原主，可再获得其他弃牌。",
	"wu_guzheng_gain": "固政 · 是否获得此阶段其余仍在弃牌堆的牌？",
	"wu_xiaoji": "枭姬 · 你失去了一张装备区里的牌；是否摸两张？",
	"wu_buqu": "不屈 · 明置武将并翻一张创？点数未重复则体力回复至1。",
	"wu_qianxun": "谦逊 · 是否明置武将，取消这张只指定你的锦囊并存为节？",
	"wu_dushi": "度势 · 选择造成火焰伤害的牌和目标",
	"wu_duanbing": "短兵 · 可为杀增加一个距离为1的目标",
	"wu_hongyan": "红颜 · 是否明置武将，将黑桃视为红桃？",
	"wu_tianxiang_pay": "天香 · 可选择一张红桃手牌，防止这次伤害。",
	"wu_tianxiang_peer": "天香 · 选择一名其他角色",
	"wu_tianxiang_effect": "天香 · 你选择转移后的效果",
	"wu_fanjian_pay": "反间 · 选择一张手牌展示并送出",
	"wu_fanjian_peer": "反间 · 选择收牌的角色",
	"wu_jieyin_peer": "结姻 · 选择一名已受伤的男性角色",
	"wu_tianyi_peer": "天义 · 选择一名有手牌的其他角色进行拼点",
	"wu_tianyi_first": "天义 · 请选择拼点手牌，双方选定才亮相。",
	"wu_tianyi_second": "天义 · 请秘密选择一张手牌拼点",
	"wu_dimeng_first": "缔盟 · 选择第一名要交换手牌的角色",
	"wu_dimeng_second": "缔盟 · 选择另一名交换对象；费用为双方手牌差。",
	"wu_zhijian_pay": "直谏 · 选择手牌中能置入其他角色空装备栏的牌",
	"wu_zhijian_peer": "直谏 · 选择装备栏可接收的角色",
	"wu_mouduan_first": "谋断 · 选择两名角色，在两侧之间移动一张牌。",
	"wu_mouduan_second": "谋断 · 选择可移动的另一侧角色",
	"wu_mouduan_board": "谋断 · 移动一张场上的装备或判定牌",
}


static func for_action(action: String, decision: Dictionary, option: Dictionary, identify: Callable) -> String:
	if LABELS.has(action):
		return LABELS[action]
	match action:
		"invoke":
			if String(decision.kind).begins_with("pcgz_") or String(decision.kind).begins_with("wei_") or String(decision.kind).begins_with("shu_") or String(decision.kind).begins_with("wu_") or String(decision.kind).begins_with("qun_"):
				var name := Country.Practice.spell_name(option.get("skill", decision.effect))
				return "发动" + name + (" · 乘势" if option.skill == "liegong" and decision.get("charged", false) else "")
		"armor":
			if option.skill == "bazhen":
				return "发动八阵"
		"pcgz_prelight":
			return "明置 · " + Country.Practice.spell_name(option.skill)
		"shu_commit":
			return "交给对方" if decision.kind == "shu_rende_gift" else "弃置所选"
		"shu_star_top", "shu_star_bottom":
			var face: Dictionary = option.face
			return "%s%s %s → %s" % [C.SUITS[face.suit], C.RANKS[int(face.rank)],
				C.card_name(face.type, face.get("nature", "")), "顶" if action == "shu_star_top" else "底"]
		"shu_basic":
			var label := C.card_name(option.effective, option.get("nature", ""))
			return label + (" · " + String(identify.call(int(option.target))) if option.effective == "sha" else "")
		"shu_seal_slot":
			return "主将失效" if int(option.slot) == 1 else "副将失效"
		"wu_basic":
			return "%s · %s" % [C.card_name(option.effective, option.get("nature", "")), identify.call(int(option.target))]
		"wu_public":
			var card: Dictionary = option.face
			return "交还 %s%s %s" % [C.SUITS[card.suit], C.RANKS[int(card.rank)], C.card_name(card.type, card.get("nature", ""))]
		"wu_yinghun_draw":
			return "摸%d弃1" % int(decision.amount)
		"wu_yinghun_discard":
			return "摸1弃%d" % int(decision.amount)
		"wu_fanjian_show":
			return "亮手牌并弃置所有%s牌" % _suit(decision.suit)
		"pcgz_first_ganglie", "pcgz_first_yiji", "pcgz_first_jieming", "pcgz_first_fangzhu":
			return "先发动" + Country.Practice.spell_name(option.skill)
		"wei_move_field":
			return "%s → %s · %s" % [identify.call(int(option.from)), identify.call(int(option.target)), C.card_name(option.effective)]
		"pcgz_mark_target", "pcgz_lijian_target", "wei_target", "shu_target", "wu_target", "qun_target":
			var who := String(identify.call(int(option.target)))
			if decision.get("kind") == "wei_jieming":
				return "%s · 摸%d" % [who, int(decision.draw_counts.get(int(option.target), 0))]
			if decision.get("kind") in ["wei_qiao_hands", "qun_chuli_targets"] and int(option.target) in decision.get("selected_targets", []):
				return who + " ✓"
			return who
		"pass":
			if decision.get("shu_play_skip", false):
				return "正常出牌"
			if decision.kind == "pcgz_zhiheng_cards":
				return "取消制衡"
			if decision.kind in PRACTICE_TARGET_KINDS:
				return "取消选择"
			if decision.kind == "gz_reveal":
				return "暂不明置"
			if decision.kind in ["wei_qiao_board", "wei_pindian_first"]:
				return "取消"
			if String(decision.kind).begins_with("shu_") or String(decision.kind).begins_with("wu_") or String(decision.kind).begins_with("qun_") or decision.kind in PROMPTS or decision.kind in ["wei_jushou", "wei_qiao_pay", "wei_xingshang"]:
				return "不发动"
		"sb_look":
			return "查看%s" % String(identify.call(int(option.target)))
		"sb_lianheng_begin":
			return "连横 · %s" % String(identify.call(int(option.target)))
		"gf_ke_sha":
			return "杀 · %s" % String(identify.call(int(option.target)))
	return ""


static func prompt(decision: Dictionary, identify: Callable) -> String:
	var kind := String(decision.get("kind", ""))
	if kind == "qun_lirang_pay":
		return "礼让 · 选择任意张本次弃牌（已选 %d）" % decision.selected_ids.size()
	if kind == "qun_chuli_targets":
		return "%s · 当前 %d／3" % [PROMPTS[kind], decision.selected_targets.size()]
	if kind in QUN_MULTI:
		var label: String = {"qun_luanji_pay": "乱击 · 选未在本回合乱击用过花色的手牌", "qun_luanwu_spear": "乱武 · 丈八蛇矛",
			"qun_limit_pay": "弃牌阶段", "qun_beige_discard": "悲歌 · 梅花判定，请弃置牌"}.get(kind, "")
		return "%s（%d／%d）" % [label, decision.selected_ids.size(), int(decision.amount)]
	if kind in WU_MULTI:
		return "%s · 已选 %d／需选 %d 张" % [Country.Practice.spell_name(decision.effect),
			decision.selected_ids.size(), int(decision.amount)]
	match kind:
		"wu_fanjian_effect":
			return "反间 · 展示手牌并弃置所有%s牌，或失去1点体力" % _suit(decision.suit)
		"wu_yingzi":
			if decision.get("wu_only_limit", false):
				return "英姿 · 明置武将，以体力上限为手牌上限。"
		"wu_yinghun_branch":
			return "英魂 · 选择%s的摸弃方案（X = %d）" % [identify.call(int(decision.target)), int(decision.amount)]
		"play":
			if decision.get("shu_play_skip", false):
				return "放权 · 是否跳过出牌阶段？"
		"shu_strike":
			return "杀已指定%s · 可发动技能%s" % [identify.call(int(decision.target)),
				"（烈弓乘势，伤害 +1）" if decision.get("charged", false) else ""]
		"shu_tieqi_pay":
			return "铁骑 · 弃置一张%s牌，否则不能用闪。" % {"spade": "黑桃", "club": "梅花", "heart": "红桃", "diamond": "方块"}.get(decision.suit, "")
		"shu_stargaze":
			return "观星 · 仅你可见。按顺序选顶或底（顶 %d／底 %d）" % [int(decision.shu_top), int(decision.shu_bottom)]
		"shu_rende_gift":
			return "仁德 · 选择要一并交给%s的手牌（已选 %d）" % [identify.call(int(decision.target)), decision.selected_ids.size()]
		"shu_shushen":
			return "淑慎 · 令一名已确定同势力的角色摸一张（剩余 %d）" % int(decision.amount)
		"shu_stash":
			return "空城 · 明置并将收到的 %d 张牌置于武将牌上？" % int(decision.amount)
		"shu_limit":
			return "弃牌阶段 · 选 %d 张牌一并弃置（已选 %d）" % [int(decision.amount), decision.selected_ids.size()]
		"pcgz_zhiheng_cards":
			return "制衡 · 已选 %d／最多 %d 张" % [decision.selected_ids.size(), int(decision.maximum)]
		"gz_inspect":
			return "知己知彼 · 选择观看%s的内容" % String(identify.call(int(decision.target)))
		"gf_gu_pay":
			return "固国安邦 · 已选 %d／至少 %d 张" % [decision.selected_ids.size(), int(decision.minimum)]
		"wh_branch":
			return "文和乱武 · 选择对%s的处理" % String(identify.call(int(decision.target)))
		"wei_tuxi":
			return "突袭 · 选其他角色，摸牌数相应减少（已选 %d／%d）" % [decision.selected_targets.size(), int(decision.maximum)]
		"wei_shensu":
			return "神速 · 跳过%s，选择一名角色视为使用普通杀。" % ("判定和摸牌" if decision.skip_phase == "judge" else "出牌")
		"wei_jushou":
			return "据守 · 摸 %d 张再选一张手牌%s。" % [int(decision.amount), "；随后翻面" if int(decision.amount) > 2 else ""]
		"wei_ganglie_pay":
			return "刚烈 · 还需弃置 %d 张手牌" % int(decision.amount)
		"wei_qiao_pay":
			return "巧变 · 可弃一张手牌跳过%s" % C.phase_caption(decision.skip_phase)
		"wei_qiao_hands":
			return "巧变 · 请选择至多两名其他角色（已选 %d）" % decision.selected_targets.size()
		"wei_qiao_second":
			return "巧变 · 已选%s，再选择一名角色" % identify.call(int(decision.target))
		"wei_quhu_hit":
			return "驱虎 · 拼点赢，选择%s攻击范围内的一名角色受伤" % identify.call(int(decision.target))
		"wei_fangzhu":
			return "放逐 · 令一名其他角色翻面，然后摸 %d 张牌" % int(decision.amount)
		"wei_xingshang":
			return "行殇 · 是否获得%s的 %d 张手牌和装备？" % [identify.call(int(decision.target)), int(decision.amount)]
	return String(PROMPTS.get(kind, ""))


static func _suit(key: String) -> String:
	return {"spade": "黑桃", "club": "梅花", "heart": "红桃", "diamond": "方块"}.get(key, "")


static func matches_material(option: Dictionary, target: int) -> bool:
	if option.action in TARGETED:
		return int(option.target) == target
	return option.action in MATERIAL or option.action in ["pcgz_kurou", "wei_equip", "wei_pindian_lock"]
