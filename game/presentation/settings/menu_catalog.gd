extends RefCounted
## Labels follow Liuli's visible entries; an entry is not proof of a native port.

const TABS := {"start": "开始", "options": "选项", "hero": "武将", "card": "卡牌", "extension": "扩展", "other": "其它"}
const OPTIONS := {"general": "通用", "appearance": "外观", "display": "显示", "sound": "音效", "skill": "技能", "files": "文件", "other": "其它"}
const MODES := {
	"identity": "身份", "guozhan": "国战", "versus": "对决", "boss": "挑战", "doudizhu": "斗地主",
	"single": "单挑", "brawl": "乱斗", "martial": "武皇争霸", "taixu": "太虚幻境", "chess": "战棋",
}
const PLAYABLE := ["identity", "single"]
const EXTENSIONS := {
	"desktop": ["电脑适配", "电脑适配"],
	"update": ["更新保护", "更新保护"],
	"dynamic": ["动皮管理", "十周年 UI＋皮肤切换"],
	"ban": ["禁将管理", "斗转星移"],
	"static": ["静皮管理", "千幻聆音"],
	"dragon": ["龙血玄黄", "龙血玄黄"],
	"marks": ["标记美化", "标记补充"],
	"base": ["基础美化", "十周年 UI"],
	"settlement": ["结算美化", "手杀 MVP"],
	"handsha": ["手杀美化", "手杀 ui"],
	"detail": ["细节美化", "选将美化"],
	"cards": ["卡牌美化", "史诗卡牌"],
	"taixu": ["太虚模式", "太虚幻境"],
	"martial": ["武皇模式", "武皇争霸"],
	"brawl": ["乱斗补丁", "末日乱斗"],
	"fun": ["娱乐补丁", "祖安武将"],
	"ai": ["人机增强", "AI优化"],
	"search": ["信息搜索", "全能搜索"],
	"packs": ["手杀将池", "手杀全扩"],
	"login": ["如真似幻", "如真似幻"],
	"rules": ["游戏补充", "雷霆万钧"],
	"patch": ["综合补丁", "笨蛋插件"],
	"ranked": ["制裁机制", "段位制裁"],
	"drop": ["拖拽读取", "拖拽读取"],
}
const DESCRIPTIONS := {
	"desktop": "原生显示设置已接入。自动按窗口重排，也可固定画布比例。",
	"base": "已接入独立的界面主题。主题不替换武将皮肤。",
	"settlement": "身份和点将单挑已使用琉璃风格结算名单；等级、星级和 MVP 评分未接入。",
	"marks": "牌桌已按原生状态显示身份、体力和出牌状态；源扩展的规则补丁没有一并载入。",
	"handsha": "手杀牌桌、计数器及这套菜单已原生重建，不加载原扩展的 JS。",
	"detail": "身份和点将的选将页面已经接入；不包含原扩展的所有细节。",
	"login": "已重建标题画面和单机入口；在线账号与原扩展脚本未接入。",
	"update": "本机原型不运行琉璃的更新脚本；没有移植此扩展。",
	"ai": "对局使用现有原生人机；原版 AI 优化扩展未接入。",
	"brawl": "僵尸、兼并和无尽等是挂在已有模式上的剧本，尚未接入。",
}
