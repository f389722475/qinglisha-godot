extends RefCounted
## Retail PC config3.zip/LoadTips.lua; use entries that also describe local play.
## No VIP, recharge, server rank or reward promises in the offline client.
const PERIOD_MS := 3000 # LoadView L135–146; WaitScene L336–367.
const WAITING := "寻找对手中，不要着急哦~"
const CARD_TIPS := [
	"【酒】：喝完酒我似乎更勇猛了，我不能倒下",
	"【决斗】：（锦囊）我【杀】多，来单挑吧",
	"【过河拆桥】：（锦囊）我要扔掉你的牌",
	"【顺手牵羊】：（锦囊）你的就是我的，呵呵",
	"【无中生有】：（锦囊）我需要更多的牌",
	"【借刀杀人】：（锦囊）你的武器归我了",
	"【无懈可击】：（锦囊）休想得逞",
	"【南蛮入侵】：（锦囊）所有人，亮出你的兵器吧",
	"【万箭齐发】：（锦囊）所有人，展现你灵巧的身姿吧",
	"【桃园结义】：（锦囊）大家来一起喝一杯",
	"【五谷丰登】：（锦囊）大家都来选张牌吧",
	"【火攻】：（锦囊）出示你的牌，然后我会燃烧你",
	"【铁锁连环】：（锦囊）我觉得你们应该有难同当",
]
const LOBBY_TIPS := [
	"武将的技能一定要看清！",
	"一般情况下，每个自己的回合内只能使用一张【杀】",
	"【无中生有】：（锦囊）我需要更多的牌",
	"【无懈可击】：（锦囊）休想得逞",
]

var _started := 0
var _start_index := 0
var _interval := -1

func start(count: int) -> void:
	_started = Time.get_ticks_msec()
	_start_index = _started % maxi(1, count)
	_interval = -1

func paint(label: Label, tips: Array, initial := "") -> void:
	@warning_ignore("integer_division")
	var interval := (Time.get_ticks_msec() - _started) / PERIOD_MS
	if interval == _interval:
		return
	_interval = interval
	if interval == 0 and not initial.is_empty():
		label.text = initial
	elif not tips.is_empty():
		label.text = tips[(_start_index + interval - int(not initial.is_empty())) % tips.size()]
