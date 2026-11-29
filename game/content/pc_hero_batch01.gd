extends RefCounted
## Independent of the eight legacy identity profiles and all Guozhan variants.
## Row: native hero ID -> [display name, faction, max HP, female, native spell IDs].
## Only rows whose complete starting loadout is implemented belong here.
const REVISION_V1 := "hero-batch01-slice1-v1"
const REVISION_V2 := "hero-batch01-slice2-v1"
const REVISION_V3 := "hero-batch01-slice3-v1"
const REVISION_V4 := "hero-batch01-slice4-v1"
const Duel30Profiles := preload("res://content/pc_native_1v1_profiles.gd")
const Batch02 := preload("res://content/pc_hero_batch02.gd")
const Batch03 := preload("res://content/pc_hero_batch03.gd")
const REVISION_V5 := "hero-batch01-slice5-v2"
const REVISION_B2_V1 := "hero-batch02-slice1-v1"
const REVISION_B2_V2 := "hero-batch02-slice2-v1"
const REVISION_B2_V3 := "hero-batch02-slice3-v1"
const REVISION_B2_V4 := "hero-batch02-slice4-v1"
const REVISION_B2_V5 := "hero-batch02-slice5-v1"
const REVISION_B2_V6 := "hero-batch02-slice6-v1"
const REVISION_B2_V7 := "hero-batch02-slice7-v1"
const REVISION_B2_V8 := "hero-batch02-slice8-v1"
const Batch04 := preload("res://content/pc_hero_batch04.gd")
const REVISION_B3_V1 := "hero-batch03-slice1-v1"
const REVISION_B4_V1 := "hero-batch04-slice1-v1"
const Batch05 := preload("res://content/pc_hero_batch05.gd")
const REVISION_B5_V1 := "hero-batch05-slice1-v1"
# Stage 4 is opt-in until the full 123-person phase gate.
const REVISION := REVISION_B3_V1
const LEGACY_REVISIONS := [REVISION_V1, REVISION_V2]
const REVISIONS := [REVISION_V1, REVISION_V2, REVISION_V3, REVISION_V4, REVISION_V5, REVISION_B2_V1, REVISION_B2_V2, REVISION_B2_V3, REVISION_B2_V4, REVISION_B2_V5, REVISION_B2_V6, REVISION_B2_V7, REVISION_B2_V8, REVISION_B3_V1, REVISION_B4_V1, REVISION_B5_V1]
# The first 40, 56, 79 and 102 rows are the frozen legacy schedules.
const ROWS := {
	3: ["张飞", "蜀", 4, false, [34]],
	4: ["诸葛亮", "蜀", 3, false, [35, 36]],
	5: ["赵云", "蜀", 4, false, [37]],
	6: ["马超", "蜀", 4, false, [70, 38]],
	7: ["黄月英", "蜀", 3, true, [39, 40]],
	8: ["孙权", "吴", 4, false, [53, 54]],
	9: ["甘宁", "吴", 4, false, [57]],
	10: ["吕蒙", "吴", 4, false, [63]],
	11: ["黄盖", "吴", 4, false, [62]],
	12: ["周瑜", "吴", 3, false, [55, 56]],
	13: ["大乔", "吴", 3, true, [60, 61]],
	14: ["陆逊", "吴", 3, false, [58, 59]],
	16: ["司马懿", "魏", 3, false, [47, 48]],
	17: ["夏侯惇", "魏", 4, false, [49]],
	18: ["张辽", "魏", 4, false, [44]],
	19: ["许褚", "魏", 4, false, [50]],
	20: ["郭嘉", "魏", 3, false, [51, 52]],
	21: ["甄姬", "魏", 3, true, [45, 46]],
	22: ["华佗", "群", 3, false, [64, 65]],
	23: ["吕布", "群", 4, false, [66]],
	24: ["貂蝉", "群", 3, true, [67, 68]],
	25: ["孙尚香", "吴", 3, true, [41, 69]],
	26: ["黄忠", "蜀", 4, false, [71]],
	27: ["魏延", "蜀", 4, false, [72]],
	34: ["典韦", "魏", 4, false, [91]],
	36: ["庞统", "蜀", 3, false, [94, 95]],
	37: ["卧龙诸葛", "蜀", 3, false, [96, 97, 98]],
	39: ["庞德", "群", 4, false, [70, 100]],
	42: ["徐晃", "魏", 4, false, [104]],
	44: ["孙坚", "吴", 4, false, [108]],
	171: ["界华雄", "群", 6, false, [696]],
	214: ["华雄", "群", 6, false, [495]],
	308: ["界周瑜", "吴", 3, false, [712, 713]],
	312: ["界司马懿", "魏", 3, false, [718, 719]],
	401: ["界诸葛亮", "蜀", 3, false, [686, 36]],
	404: ["界甄姬", "魏", 3, true, [692, 46]],
	405: ["界貂蝉", "群", 3, true, [68, 695]],
	430: ["界典韦", "魏", 4, false, [11063]],
	436: ["界庞统", "蜀", 3, false, [11069, 11070]],
	443: ["界徐晃", "魏", 4, false, [380, 381]],
	1: ["刘备", "蜀", 4, false, [31, 32]],
	15: ["曹操", "魏", 4, false, [42, 43]],
	215: ["袁术", "群", 4, false, [11242, 11243]],
	299: ["界刘备", "蜀", 4, false, [699, 32]],
	311: ["界曹操", "魏", 4, false, [11033, 43]],
	314: ["界张辽", "魏", 4, false, [11034]],
	316: ["界郭嘉", "魏", 3, false, [51, 11036]],
	318: ["界华佗", "群", 3, false, [64, 693]],
	429: ["界卧龙诸葛", "蜀", 3, false, [96, 11061, 11062]],
	28: ["夏侯渊", "魏", 4, false, [73]],
	29: ["曹仁", "魏", 4, false, [74]],
	315: ["界许褚", "魏", 4, false, [11035]],
	402: ["界孙权", "吴", 4, false, [689, 690]],
	434: ["界庞德", "群", 4, false, [70, 364]],
	451: ["界孙坚", "吴", 4, false, [108, 11087]],
	309: ["界大乔", "吴", 3, true, [714, 61]],
	30: ["小乔", "吴", 3, true, [75, 1200]],
	31: ["周泰", "吴", 4, false, [77]],
	32: ["张角", "群", 3, false, [78, 79, 80]],
	35: ["荀彧", "魏", 3, false, [92, 93]],
	38: ["太史慈", "吴", 4, false, [99]],
	40: ["颜良文丑", "群", 4, false, [101]],
	41: ["袁绍", "群", 4, false, [102, 103]],
	43: ["曹丕", "魏", 3, false, [105, 106, 107]],
	45: ["董卓", "群", 8, false, [109, 110, 111, 112]],
	46: ["祝融", "蜀", 4, true, [113, 114]],
	47: ["孟获", "蜀", 4, false, [115, 116]],
	54: ["孙策", "吴", 4, false, [130, 131, 132]],
	57: ["蔡文姬", "群", 3, true, [137, 138]],
	210: ["界周泰", "吴", 4, false, [466, 467]],
	212: ["界张角", "群", 3, false, [755, 79, 80]],
	431: ["界荀彧", "魏", 3, false, [92, 11064]],
	437: ["界颜良文丑", "群", 4, false, [11071]],
	438: ["界袁绍", "群", 4, false, [11072, 103]],
	444: ["界孟获", "蜀", 4, false, [115, 11077]],
	445: ["界祝融", "蜀", 4, true, [113, 11078]],
	450: ["界曹丕", "魏", 3, false, [11085, 11086, 107]],
	452: ["界董卓", "群", 8, false, [11088, 110, 111, 112]],
	474: ["界蔡文姬", "群", 3, true, [11100, 138]],
	49: ["鲁肃", "吴", 3, false, [120, 121]],
	50: ["张郃", "魏", 4, false, [122]],
	51: ["邓艾", "魏", 4, false, [123, 124]],
	52: ["姜维", "蜀", 4, false, [125, 126]],
	53: ["刘禅", "蜀", 3, false, [127, 128, 129]],
	55: ["张昭张纮", "吴", 3, false, [133, 134]],
	302: ["界赵云", "蜀", 4, false, [37, 11032]],
	306: ["界吕蒙", "吴", 4, false, [63, 709]],
	307: ["界黄盖", "吴", 4, false, [710, 711]],
	319: ["界吕布", "群", 5, false, [66, 11043]],
	362: ["王基", "魏", 3, false, [273, 274]],
	400: ["界黄月英", "蜀", 3, true, [687, 688]],
	403: ["界孙尚香", "吴", 3, true, [691, 41]],
	417: ["王平", "蜀", 4, false, [11106, 143]],
	418: ["陆绩", "吴", 3, false, [144, 145, 146]],
	424: ["界伊籍", "蜀", 3, false, [11056, 11057]],
	457: ["陈到", "蜀", 4, false, [157]],
	458: ["诸葛瞻", "蜀", 3, false, [158, 159]],
	466: ["郝昭", "魏", 4, false, [166]],
	472: ["界邓艾", "魏", 4, false, [11098, 124]],
	473: ["界姜维", "蜀", 4, false, [11099, 11107]],
	305: ["界甘宁", "吴", 4, false, [57, 708]],
	310: ["界陆逊", "吴", 3, false, [715, 716]],
	48: ["贾诩", "群", 3, false, [117, 118, 119]],
	416: ["严颜", "蜀", 4, false, [141]],
	419: ["孙亮", "吴", 3, false, [147, 148, 149]],
	463: ["陆抗", "吴", 4, false, [162, 163, 164]],
	465: ["张绣", "群", 4, false, [170, 171]],
	301: ["界张飞", "蜀", 4, false, [697, 11249]],
	303: ["界马超", "蜀", 4, false, [70, 704]],
	420: ["蒯越蒯良", "魏", 3, false, [150, 151]],
	421: ["许攸", "群", 3, false, [152, 153, 154]],
	422: ["卢植", "群", 3, false, [155, 156]],
	456: ["毌丘俭", "魏", 4, false, [11137, 11138]],
	459: ["周妃", "吴", 3, true, [160, 161]],
	467: ["仲帝袁术", "群", 4, false, [11140, 11141]],
	100: ["界袁术", "群", 4, false, [757, 758]],
	313: ["界夏侯惇", "魏", 4, false, [720, 11150]],
	33: ["于吉", "群", 3, false, [81]],
	211: ["界于吉", "群", 3, false, [469]],
	2: ["关羽", "蜀", 4, false, [16042, 33]],
	300: ["界关羽", "蜀", 4, false, [16042, 685, 11040]],
}
# Acquired, not active at the start of the match. Mirrors CharacterData.GetSpell.
const GAINED := {
	54: [55, 108],
	51: [139],
	52: [35],
	53: [32],
	306: [304],
	472: [139],
	473: [686],
	463: [165],
	456: [11139],
	100: [11242],
	211: [470],
}
const SPELLS := {
	34: ["paoxiao", "咆哮"], 37: ["longdan", "龙胆"], 39: ["jizhi", "集智"], 40: ["qicai", "奇才"],
	44: ["tuxi", "突袭"], 45: ["luoshen", "洛神"], 46: ["qingguo", "倾国"], 47: ["fankui", "反馈"],
	48: ["guicai", "鬼才"], 49: ["ganglie", "刚烈"], 50: ["luoyi", "裸衣"], 57: ["qixi", "奇袭"],
	58: ["qianxun", "谦逊"], 59: ["lianying", "连营"], 60: ["guose", "国色"], 61: ["liuli", "流离"],
	62: ["kurou", "苦肉"], 63: ["keji", "克己"], 64: ["jijiu", "急救"], 65: ["qingnang", "青囊"],
	66: ["wushuang", "无双"], 67: ["biyue", "闭月"], 68: ["lijian", "离间"], 72: ["kuanggu", "狂骨"],
	495: ["yaowu", "耀武"], 695: ["jie_biyue", "闭月"], 696: ["jie_yaowu", "耀武"],
	35: ["guanxing", "观星"], 36: ["kongcheng", "空城"], 38: ["tieji", "铁骑"], 70: ["mashu", "马术"],
	53: ["zhiheng", "制衡"], 54: ["jiuyuan", "救援"], 55: ["yingzi", "英姿"], 56: ["fanjian", "反间"],
	41: ["xiaoji", "枭姬"], 69: ["jieyin", "结姻"], 71: ["liegong", "烈弓"],
	91: ["qiangxi", "强袭"], 96: ["bazhen", "八阵"], 97: ["huoji", "火计"], 98: ["kanpo", "看破"],
	104: ["duanliang", "断粮"], 380: ["jie_duanliang", "断粮"], 381: ["jiezhi", "截辎"],
	686: ["jie_guanxing", "观星"], 692: ["jie_luoshen", "洛神"], 712: ["jie_yingzi", "英姿"],
	713: ["jie_fanjian", "反间"], 11063: ["jie_qiangxi", "强袭"],
	51: ["tiandu", "天妒"], 52: ["yiji", "遗计"], 94: ["lianhuan", "连环"], 95: ["niepan", "涅槃"],
	100: ["mengjin", "猛进"], 108: ["yinghun", "英魂"], 718: ["jie_fankui", "反馈"], 719: ["jie_guicai", "鬼才"],
	11069: ["jie_lianhuan", "连环"], 11070: ["jie_niepan", "涅槃"],
	31: ["rende", "仁德"], 32: ["jijiang", "激将"], 42: ["jianxiong", "奸雄"], 43: ["hujia", "护驾"],
	11242: ["wangzun", "妄尊"], 11243: ["tongji", "同疾"], 699: ["jie_rende", "仁德"], 11033: ["jie_jianxiong", "奸雄"],
	11034: ["jie_tuxi", "突袭"], 11036: ["jie_yiji", "遗计"], 693: ["jie_qingnang", "青囊"],
	11061: ["jie_huoji", "火计"], 11062: ["jie_kanpo", "看破"],
	73: ["shensu", "神速"], 74: ["jushou", "据守"], 11035: ["jie_luoyi", "裸衣"],
	689: ["jie_zhiheng", "制衡"], 690: ["jie_jiuyuan", "救援"], 364: ["jianchu", "鞬出"], 11087: ["polu", "破虏"],
	714: ["jie_guose", "国色"],
	75: ["tianxiang", "天香"],
	1200: ["hongyan", "红颜"],
	77: ["buqu", "不屈"],
	78: ["leiji", "雷击"],
	79: ["guidao", "鬼道"],
	80: ["huangtian", "黄天"],
	92: ["quhu", "驱虎"],
	93: ["jieming", "节命"],
	99: ["tianyi", "天义"],
	101: ["shuangxiong", "双雄"],
	102: ["luanji", "乱击"],
	103: ["xueyi", "血裔"],
	105: ["xingshang", "行殇"],
	106: ["fangzhu", "放逐"],
	107: ["songwei", "颂威"],
	109: ["jiuchi", "酒池"],
	110: ["roulin", "肉林"],
	111: ["benghuai", "崩坏"],
	112: ["baonue", "暴虐"],
	113: ["juxiang", "巨象"],
	114: ["lieren", "烈刃"],
	115: ["huoshou", "祸首"],
	116: ["zaiqi", "再起"],
	130: ["jiang", "激昂"],
	131: ["hunzi", "魂姿"],
	132: ["zhiba", "制霸"],
	137: ["beige", "悲歌"],
	138: ["duanchang", "断肠"],
	466: ["jie_buqu", "不屈"],
	467: ["fenji", "奋激"],
	755: ["jie_leiji", "雷击"],
	11064: ["jie_jieming", "节命"],
	11071: ["jie_shuangxiong", "双雄"],
	11072: ["jie_luanji", "乱击"],
	11077: ["jie_zaiqi", "再起"],
	11078: ["jie_lieren", "烈刃"],
	11085: ["jie_xingshang", "行殇"],
	11086: ["jie_fangzhu", "放逐"],
	11088: ["jie_jiuchi", "酒池"],
	11100: ["jie_beige", "悲歌"],
	120: ["haoshi", "好施"],
	121: ["dimeng", "缔盟"],
	122: ["qiaobian", "巧变"],
	123: ["tuntian", "屯田"],
	124: ["zaoxian", "凿险"],
	139: ["jixi", "急袭"],
	125: ["tiaoxin", "挑衅"],
	126: ["zhiji", "志继"],
	127: ["xiangle", "享乐"],
	128: ["fangquan", "放权"],
	129: ["ruoyu", "若愚"],
	133: ["zhijian", "直谏"],
	134: ["guzheng", "固政"],
	11032: ["yajiao", "涯角"],
	304: ["gongxin", "攻心"],
	709: ["qinxue", "勤学"],
	710: ["jie_kurou", "苦肉"],
	711: ["zhajiang", "诈降"],
	11043: ["jie_liyu", "利驭"],
	273: ["qizhi", "奇制"],
	274: ["jinqu", "进趋"],
	687: ["jie_jizhi", "集智"],
	688: ["jie_qicai", "奇才"],
	691: ["jie_jieyin", "结姻"],
	143: ["binglue", "兵略"],
	11106: ["feijun", "飞军"],
	144: ["huaiju", "怀橘"],
	145: ["yili", "遗礼"],
	146: ["zhenglun", "整论"],
	11056: ["jijie", "机捷"],
	11057: ["jiyuan", "急援"],
	157: ["wanglie", "往烈"],
	158: ["zuilun", "罪论"],
	159: ["fuyin", "父荫"],
	166: ["zhengu", "镇骨"],
	11098: ["jie_tuntian", "屯田"],
	11099: ["jie_tiaoxin", "挑衅"],
	11107: ["jie_zhiji", "志继"],
	708: ["fenwei", "奋威"],
	715: ["jie_qianxun", "谦逊"],
	716: ["jie_lianying", "连营"],
	117: ["wansha", "完杀"],
	118: ["luanwu", "乱武"],
	119: ["weimu", "帷幕"],
	141: ["juzhan", "拒战"],
	147: ["kuizhu", "溃诛"],
	148: ["chezheng", "掣政"],
	149: ["lijun", "立军"],
	162: ["qianjie", "谦节"],
	163: ["jueyan", "决堰"],
	164: ["poshi", "破势"],
	165: ["huairou", "怀柔"],
	170: ["xiongluan", "雄乱"],
	171: ["congjian", "从谏"],
	697: ["jie_paoxiao", "咆哮"],
	704: ["jie_tieqi", "铁骑"],
	11249: ["liyong", "厉勇"],
	150: ["jianxiang", "荐降"],
	151: ["shenshi", "审时"],
	152: ["chenglve", "成略"],
	153: ["shicai", "恃才"],
	154: ["cunmu", "寸目"],
	155: ["mingren", "明任"],
	156: ["zhenliang", "贞良"],
	160: ["liangyin", "良姻"],
	161: ["kongsheng", "箜声"],
	720: ["jie_ganglie", "刚烈"],
	757: ["jie_yongsi", "庸肆"],
	758: ["jixi_awakening", "觊玺"],
	11137: ["zhengrong", "征荣"],
	11138: ["hongju", "鸿举"],
	11139: ["qingce", "清侧"],
	11140: ["yongsi_zhongdi", "庸肆"],
	11141: ["weidi_zhongdi", "伪帝"],
	11150: ["qingjian", "清俭"],
	81: ["guhuo", "蛊惑"],
	469: ["jie_guhuo", "蛊惑"],
	470: ["chanyuan", "缠怨"],
	33: ["wusheng", "武圣"],
	685: ["jie_wusheng", "武圣"],
	11040: ["yijue", "义绝"],
}
# Keep the original config ID without offering this presentation-only
# counter as a battle ability. config5/gs_specialSpell_spellConfigData.lua:
# 9031-9040 and config2/skin.lua:4562-4587.
const COSMETIC_SPELLS := {
	16015: [1203, [668, 669]],
	16042: [[33, 685, 1217], 4, [30011]],
}

# Pinned SpellData.Attribute: 0x10.
const LOCKED := ["paoxiao", "qicai", "qianxun", "wushuang", "kuanggu", "yaowu", "jie_yaowu", "kongcheng", "mashu", "jiuyuan", "bazhen", "jiezhi", "jie_yingzi", "wangzun", "hongyan", "xueyi", "roulin", "benghuai", "juxiang", "huoshou", "hunzi", "duanchang", "jie_buqu", "zaoxian", "zhiji", "xiangle", "ruoyu", "qinxue", "zhajiang", "jie_qicai", "binglue", "huaiju", "fuyin", "jie_zhiji", "wansha", "weimu", "chezheng", "qianjie", "poshi", "jie_paoxiao", "liyong", "cunmu", "jie_yongsi", "jixi_awakening", "zhengrong", "hongju", "yongsi_zhongdi", "chanyuan", "jie_hunzi", "shixin", "jie_hongyan", "jie_jinqu", "shi_hongyi", "shi_yinzhan", "shi_kunfen", "shi_xiaoge", "shi_xianshuai", "shi_quanchong", "shi_zaoxian_1543", "shi_xiezhi", "shi_yunan", "shi_kechang", "shi_lulian", "shi_fentao", "mou_mingxuan", "mou_lueying", "mou_zhichi", "mou_enyuan", "mou_dujiang", "mou_zhaxiang", "mou_jizhi", "mou_tongye", "mou_jiuyuan", "mou_yingzi", "mou_huangtian", "mou_zhangwu", "mou_kongcheng", "mou_zhiji", "mou_liangzhu", "mou_biyue", "mou_xueyi", "mou_huoshou", "mou_yijue", "mou_jinjiu", "mou_paoxiao", "mou_hunzi", "mou_juxiang", "mou_qingjian", "mou_jingce", "mou_weimu", "mou_mingzhe", "mou_wushuang", "mou_yangshi", "shen_wushen", "shen_wuhun", "shen_feiying", "shen_kuangbao", "shen_wumou", "shen_juejing", "shen_renjie", "shen_baiyin", "shen_tianyi_11267", "shen_dulie", "shen_shenzhu", "shen_tianzuo", "shen_lingce", "shen_fuhai", "shen_pinghe", "shen_longnu", "shen_jieying_liu", "shen_junlue", "shen_zhiti", "shen_tiantao", "shen_yuli", "mobile_shanli", "sp_zhuiji", "sp_fuqi", "sp_jiaozi", "sp_baobian", "sp_jujia", "sp_chouhai", "sp_guiming", "sp_kunfen_255", "sp_fengliang", "sp_ranshang", "sp_juedi", "sp_lixia", "sp_linglong", "sp_fanxiang", "sp_gongao", "sp_juyi", "sp_weizhong", "sp_qianxin", "sp_xianfu", "sp_gongqing", "sp_yingbing", "sp_falu", "sp_danqi", "sp_nuzhan", "sp_zhengjian", "sp_liechi", "sp_juliao", "sp_shajue", "sp_zhiyi", "sp_zishu", "sp_luoyan", "sp_qizhou", "sp_weilu", "sp_xiefang", "sp_dangxian", "sp_zhanji", "sp_renshi", "sp_huaizi", "sp_zhaohan", "sp_xiahui", "sp_qianchong", "sp_shangjian", "sp_zhenlue", "sp_luanzhan", "sp_zhidao", "sp_jili_bandit", "sp_guju", "sp_baijia", "sp_fujian", "sp_fengji", "sp_zhixi", "sp_longyuan", "sp_qucheng", "sp_qiangyong", "sp_chonglei", "sp_heyu_1520", "sp_moucheng", "sp_yinshi", "sp_xunjie", "you_qihui", "you_gongli_xushu", "you_gongli_pangtong", "you_gongli_zhugeliang", "sp_xishang", "scs_danggu", "scs_mowang", "scs_zimou", "sp4_jintao", "sp4_yilie", "yj_wuyan", "yj_shibei", "yj_zongshi", "yj_anjian", "yj_yicong", "yj_qianju", "sp4_jiebing", "sp4_zhaohuo", "sp4_jueyong", "sp4_wangjing", "sp4_moucuan", "yj_zili", "jsrg_bahu_10007", "jsrg_liedu", "yj_fulin", "yj_lianhuo", "jsrg_zhenqiao", "yj_zhichi", "yj_jueqing", "sp4_yuhua", "sp4_xingtu", "sp4_yuxiang", "sp4_laishou", "sp4_weiming", "yj_zongzuo", "yj_enyuan", "sp4_bojian", "sp4_jiwei", "yj_jinjiu", "yj_shizhi", "yj_zhaofu", "sp4_chengye", "yj_benxi", "jsrg_yanhuo", "jsrg_zuozhan", "jsrg_langan", "jsrg_cuibing", "sp4_zhongchi", "sp4_youye", "jsrg_huilie", "sp4_guimou", "sp4_zhouxian", "sp4_shishu", "sp4_yijin", "sp4_fozong_black", "sp4_fozong_red", "sp4_fozong_both", "sp4_yinshi", "sp4_liuye_polu", "jsrg_chendu", "zhi_qinzheng", "zhi_wuku", "zhi_sanchen", "jie5_zongshi", "zhi_dingyi", "zhi_moushi", "zhi_guixiu", "zhi_qingyu", "zhi_zifu", "zhi_mibei", "zhi_yuanqing", "zhi_shuchen", "zhi_ejian", "zhi_tianyin", "zhi_jishi", "zhi_gebo", "zhi_mingshi", "zhi_difei", "zhi_jianyi", "zhi_fengjie", "zhi_yuyan", "zhi_xiangzhen", "zhi_fangzong", "zhi_xizhan", "zhi_zaoli", "zhi_liubing", "zhi_xianghai", "zhi_zhangming", "zhi_guying", "zhi_gonghuan", "zhi_jutu", "zhi_huaibi", "zhi_choujue", "star_weifeng", "star_shidi", "star_aosi", "star_zhenbian", "star_cangjia", "xinghe_kuangli", "xinghe_kuili", "xinghe_shishou", "xinghe_chenjie", "jie_yj_dangxian", "jie_yj_chengzhang", "jie5_yicong", "jie5_jinjiu", "jie5_anjian", "duel30_cuorui"]

# Pinned SpellData.Attribute: 0x80.
const LORD := ["jsrg_dangyi", "jiuyuan", "jijiang", "hujia", "jie_jiuyuan", "huangtian", "xueyi", "songwei", "baonue", "zhiba", "ruoyu", "lijun", "weidi_zhongdi", "mou_songwei", "mou_jiuyuan", "mou_hujia", "mou_huangtian", "mou_jijiang", "mou_xueyi", "mou_zhiba"]

# Local replay fixtures only: exact production Huashen pools not provided.
const AVATAR_FIXTURE_ROWS := {
	56: ["左慈", "群", 3, false, [135, 136]],
	480: ["界左慈", "群", 3, false, [11117, 11130]],
}
const AVATAR_FIXTURE_SPELLS := {
	135: ["huashen", "化身"],
	136: ["xinsheng", "新生"],
	11117: ["jie_huashen", "化身"],
	11130: ["jie_xinsheng", "新生"],
}
const AVATAR_EXCLUDED := ["jiuyuan", "niepan", "jie_niepan", "jijiang", "hujia", "jie_jiuyuan", "huangtian", "xueyi", "songwei", "baonue", "hunzi", "zhiba", "zaoxian", "zhiji", "ruoyu", "qinxue", "jie_zhiji", "fenwei", "luanwu", "lijun", "poshi", "xiongluan", "jixi_awakening", "hongju", "weidi_zhongdi", "jie_hunzi", "qimou"]


static func key(native_id: int) -> String:
	return "pc_hero_%d" % native_id


static func roster(revision := REVISION) -> Array:
	var ids := ROWS.keys()
	if revision == REVISION_V1:
		ids = ids.slice(0, 40)
	elif revision == REVISION_V2:
		ids = ids.slice(0, 56)
	elif revision == REVISION_V3:
		ids = ids.slice(0, 79)
	elif revision == REVISION_V4:
		ids = ids.slice(0, 102)
	elif revision == REVISION_B2_V1:
		ids.append_array(Batch02.ROWS.keys().slice(0, 9))
	elif revision == REVISION_B2_V2:
		ids.append_array(Batch02.ROWS.keys().slice(0, 11))
	elif revision == REVISION_B2_V3:
		ids.append_array(Batch02.ROWS.keys().slice(0, 14))
	elif revision == REVISION_B2_V4:
		ids.append_array(Batch02.ROWS.keys().slice(0, 22))
	elif revision == REVISION_B2_V5:
		ids.append_array(Batch02.ROWS.keys().slice(0, 26))
	elif revision == REVISION_B2_V6:
		ids.append_array(Batch02.ROWS.keys().slice(0, 30))
	elif revision == REVISION_B2_V7:
		ids.append_array(Batch02.ROWS.keys().slice(0, 34))
	elif revision in [REVISION_B2_V8, REVISION_B3_V1, REVISION_B4_V1, REVISION_B5_V1]:
		ids.append_array(Batch02.ROWS.keys())
		if revision in [REVISION_B3_V1, REVISION_B4_V1, REVISION_B5_V1]:
			ids.append_array(Batch03.ROWS.keys())
		if revision in [REVISION_B4_V1, REVISION_B5_V1]:
			ids.append_array(Batch04.ROWS.keys())
		if revision == REVISION_B5_V1:
			ids.append_array(Batch05.ROWS.keys().filter(func(id:int)->bool:return not Duel30Profiles.ROWS.has(id)))
	return ids.map(func(id: int) -> String: return key(id))


static func skill_row(spell_id: int) -> Array:
	if Batch05.SPELLS.has(spell_id):
		return Batch05.SPELLS[spell_id]
	return SPELLS.get(spell_id, Batch02.SPELLS.get(spell_id, Batch03.SPELLS.get(spell_id, Batch04.SPELLS.get(spell_id, Batch04.AUX_SPELLS.get(spell_id, AVATAR_FIXTURE_SPELLS.get(spell_id, []))))))


static func acquired_spells(native_id: int) -> Array:
	if Batch05.GAINED.has(native_id):
		return Batch05.GAINED[native_id]
	if Duel30Profiles.GAINED.has(native_id):return Duel30Profiles.GAINED[native_id]
	return GAINED.get(native_id, Batch02.GAINED.get(native_id, Batch03.GAINED.get(native_id, Batch04.GAINED.get(native_id, []))))


static func profile(hero: String) -> Dictionary:
	if not hero.begins_with("pc_hero_"):
		return {}
	var id := int(hero.trim_prefix("pc_hero_"))
	var row: Array = ROWS.get(id, Batch02.ROWS.get(id, Batch03.ROWS.get(id, Batch04.ROWS.get(id, AVATAR_FIXTURE_ROWS.get(id, [])))))
	if row.is_empty():
		row = Batch05.ROWS.get(id, [])
	if row.is_empty() and not Duel30Profiles.UNTRANSLATED_VARIANTS.has(id):
		row=Duel30Profiles.ROWS.get(id,[])
	if hero != key(id) or row.is_empty():
		return {}
	var playable: Array = row[4].filter(func(s: int) -> bool: return not COSMETIC_SPELLS.has(s))
	var meta := {"native_id": id, "name": row[0], "faction": row[1], "hp": row[2], "female": row[3],
		"spell_ids": playable,
		"skills": playable.map(func(s: int) -> String: return skill_row(s)[0]),
		"skill_names": playable.map(func(s: int) -> String: return skill_row(s)[1])}
	if row.size() > 5:
		if id in Batch02.FIXED_ENTRY_FACTION:
			meta.faction_forms = row[5].duplicate()
		else:
			meta.faction_choices = row[5].duplicate()
	if Batch04.FACTION_FORMS.has(id):
		meta.faction_choices = Batch04.FACTION_FORMS[id].duplicate()
	if Batch02.INIT_FACTION_CHOICES.has(id):
		meta.faction_choices = Batch02.INIT_FACTION_CHOICES[id].duplicate()
	if Batch02.INITIAL_SHIELDS.has(id):
		meta.initial_shield = int(Batch02.INITIAL_SHIELDS[id])
	elif Batch03.INITIAL_SHIELDS.has(id):
		meta.initial_shield = int(Batch03.INITIAL_SHIELDS[id])
	elif Batch04.INITIAL_SHIELDS.has(id):
		meta.initial_shield = int(Batch04.INITIAL_SHIELDS[id])
	elif Batch05.INITIAL_SHIELDS.has(id):
		meta.initial_shield = int(Batch05.INITIAL_SHIELDS[id])
	if Batch02.INITIAL_HP.has(id):
		meta.initial_hp = int(Batch02.INITIAL_HP[id])
	elif Batch03.INITIAL_HP.has(id):
		meta.initial_hp = int(Batch03.INITIAL_HP[id])
	elif Batch04.INITIAL_HP.has(id):
		meta.initial_hp = int(Batch04.INITIAL_HP[id])
	elif Batch05.INITIAL_HP.has(id):
		meta.initial_hp = int(Batch05.INITIAL_HP[id])
	if playable.size() != row[4].size():
		meta.source_spell_ids = row[4].duplicate()
		meta.appearance_spell_ids = row[4].filter(func(s: int) -> bool: return COSMETIC_SPELLS.has(s))
	meta.skill = meta.skills[0]
	meta.skill_name = meta.skill_names[0]
	return meta
