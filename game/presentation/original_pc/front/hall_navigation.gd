extends RefCounted
## Retail hall chrome order; availability comes from the current local client,
## never retail unlocks, account balances or the presence of a promotional image.
const TOP_SIZE := Vector2(70, 70)
const BOTTOM_SIZE := Vector2(105, 103)
const TOP_Y := 136.0 - 54.0
const TOP_INSET := 80.0
const TOP_PITCH := 82.0
const CORNER_ART_WIDTH := 214.0
const BOTTOM_OFF_X := -110.0

# Candidates are visited in presentation priority, without leaving holes for
# unavailable account/service items. The offline client only supplies local_notice.
const TOP := [
	{"id":"TopOnlinePack","label":"在线礼包","art":"lobbyui_btn_ogb","cap":"online_pack"},
	{"id":"TopFriendRequest","label":"好友申请","art":"lobbyui_btn_friend","cap":"friend_requests"},
	{"id":"MailTop","label":"邮件","art":"lobbyui_btn_email","cap":"mail"},
	{"id":"TopSignIn","label":"签到","art":"lobbyui_btn_signin","cap":"sign_in"},
	{"id":"Phone","label":"绑定手机","art":"lobbyui_btn_binding_phone","cap":"phone_binding"},
	{"id":"ChatTop","label":"咸话","art":"lobbyui_btn_xianhua","cap":"miniprogram"},
	{"id":"Pass","label":"周卡月卡","art":"lobbyui_btn_week_month_card","cap":"member_pass"},
	{"id":"HallNotice","label":"本地公告","art":"lobbyui_btn_notice","cap":"local_notice"},
]

# From the '+' corner toward the left (LobbyData.getBottomButtonList).
const BOTTOM := [
	{"id":"Characters","label":"武将","icon":4008,"source":"UiCltWarr","cap":"hero_book","reason":"本机没有可浏览的武将图鉴资料。"},
	{"id":"Skins","label":"皮肤","icon":4009,"source":"UiCltWarr:isSkin","cap":"skin_book",
	 "reason":"本机没有可浏览的皮肤图鉴资料。"},
	{"id":"OfficialRank","label":"官阶","icon":4028,"source":"OfficalUI","cap":"official_rank_reference",
	 "reason":"本机没有原版官阶配置或界面资源。","active_hint":"查看原版官阶条件；不读取账号官阶、排名或周薪资格。"},
	{"id":"Discount","label":"特惠","icon":4002,"source":"TeHuiMain","reason":"原版特惠和付费活动需要官方服务，本地未接入。"},
	{"id":"Shop","label":"商城","icon":4025,"source":"BigShop","reason":"本地不接入商品、交易或支付。"},
	{"id":"Growth","label":"成长","icon":4035,"source":"GrowingupView","reason":"官方成长任务未接入；本地对局记录请点「战绩」。"},
]
const LEFT := [
	{"id":"Union","label":"公会","art":"lobby_btn24_gonghui","source":"UnionScene","reason":"本地不连接公会或申请服务。"},
	{"id":"Friends","label":"好友","art":"lobby_btn24_haoyou","source":"showLobbyChatView","reason":"本地不连接好友或未读消息服务。"},
	{"id":"Competition","label":"比赛","art":"lobby_btn24_bisai","source":"Matchs","reason":"本地不连接原版比赛入口；此入口不是排位赛。"},
	{"id":"Video","label":"视频","art":"lobby_btn24_shortvideo","source":"ShortVideo","reason":"原版视频入口需要官方服务，本地未接入。"},
]
const MODES := {
	"Classic":{"label":"经典场","source":"ModeDetailView","cap":"classic"},
	"Ranked":{"label":"排位赛","source":"JingJiDetailScene","reason":"排位赛需要赛季和匹配服务。本地不读取段位，也不进入其他模式。"},
	"Landlord":{"label":"斗地主","source":"HappyFightScene","cap":"landlord_rules"},
	"Event":{"label":"活动场","source":"ActivityScene","cap":"local_activity","reason":"当前没有接入的本地活动玩法。不显示原服排期、资格或奖励。"},
	"Legend":{"label":"征战天下","source":"LegendScene","reason":"原版关卡、章节进度与星级服务未接入。"}
}

static func allows(row: Dictionary, local: Dictionary) -> bool:
	return bool(local.get(row.get("cap",""), false))

static func visible_top(local: Dictionary) -> Array[Dictionary]:
	var visible: Array[Dictionary] = []
	for row: Dictionary in TOP:
		if allows(row, local):
			visible.append(row)
	return visible

static func top_center(right_edge: float, slot: int) -> Vector2:
	return Vector2(right_edge - TOP_INSET - TOP_PITCH * slot, TOP_Y)

static func bottom_center(right_edge: float, bottom_edge: float, slot: int) -> Vector2:
	# ModeDetailView shared design scale is already applied by FrontShell. PC has no notch.
	var x := right_edge - CORNER_ART_WIDTH - BOTTOM_SIZE.x * (slot + 1) + BOTTOM_SIZE.x / 2.0 - BOTTOM_OFF_X
	return Vector2(x, bottom_edge - BOTTOM_SIZE.y / 2.0)
