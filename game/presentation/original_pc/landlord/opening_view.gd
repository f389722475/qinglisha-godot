extends Control
## Full-size local Rule55 staging, no battle authority or server impersonation.

const Opening := preload("res://rules/landlord_opening.gd")
const BidDialog := preload("res://presentation/original_pc/landlord/bid_dialog.gd")
const DealView := preload("res://presentation/original_pc/landlord/deal_view.gd")
const ChrTip := preload("res://presentation/original_pc/hud/character_tip.gd")
const Avatar := preload("res://presentation/original_pc/table/avatar_card.gd")
const Portrait := preload("res://appearance/pc_general_faces.gd")
const Forms := preload("res://content/pc_hero_batch01.gd")
const Local := preload("res://appearance/local_resources.gd")
const Prefs := preload("res://application/client_preferences.gd")
const STAGE := Vector2(1334, 750)
const STYLE := "original_pc/landlord_opening/"
const ROOM_ART := "original_pc/landlord_room/"
const INSPECTION := "original_pc/character_inspection/"
const BODY_PIPS := "original_pc/player/game_blood_%s.png"
const HP_PITCH := Vector2(20,19) # UIHpBar:L67–68, ordinary non-national.
const BACKDROP := "original_pc/board_surface/table_19_1.jpg"
const MIN_POOL := Opening.MIN_POOL
const NAMES := ["你", "本机席二", "本机席三"]
const CARD_EXTENT := Vector2(175, 233)
const SLOT_PITCH := 200.0 # HappyFightShowChrs L209-211: UICharacterSelCard.width + 25.
const SLOT_Y := 415.0 # L256-257: cy + cardh/2 + 60 - 20 - cardh/2 in Y-up.

var _app: Control
var _session := Opening.new()
var _background: TextureRect
var _cards: Control
var _heading: Label
var _hint: Label
var _footer: Label
var _seat_text: Array[Label] = []
var _seat_icon: Array[TextureRect] = []
var _advance: Button
var _confirm: Button
var _review_table: Button
var _deal_view: DealView
var _bid_dialog: BidDialog
var _selectable: Dictionary[String, Avatar] = {}
var _painted_phase := Opening.Phase.CLOSED
var _selected := ""
var _tip: ChrTip
var _release_point := Vector2.ZERO
var _from_mouse_release := false


static func _source_data(key: String) -> Dictionary:
	return ChrTip.source_data(key.trim_prefix("pc_hero_"))


static func local_pool() -> PackedStringArray:
	# A stable, already translated group; role-/event-specific hero catalogs
	# are not used as evidence of the online Rule55 offer count or lottery.
	var pool := PackedStringArray()
	for key: String in Forms.roster(Forms.REVISION_V1):
		var id := key.trim_prefix("pc_hero_").to_int()
		if ResourceLoader.exists(Local.path_for(Portrait.relative(id))):
			pool.append(key)
	return pool


static func resources_ready() -> bool:
	for name_ in ["game_chr_bg_onlyshow.png", "happy1v2_empselbg.png"]:
		if not ResourceLoader.exists(Local.path_for(STYLE + name_)):
			return false
	return ResourceLoader.exists(Local.path_for(BACKDROP))


func setup(app: Control, seed_value: int, pool: PackedStringArray) -> bool:
	if not _session.begin(seed_value, pool):
		return false
	_app = app
	name = "NativeLandlordOpening"
	size = STAGE
	mouse_filter = MOUSE_FILTER_IGNORE
	_background = _image(self, BACKDROP, Rect2(Vector2.ZERO, STAGE))
	_background.name = "OpeningBackdrop"
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image(self, "original_pc/front/login-bg.png", Rect2(180, 18, 974, 220))
	_heading = _label(self, "", 32, Vector2(667, 70), Vector2(790, 51), true)
	_heading.name = "OpeningHeading"
	_hint = _label(self, "", 21, Vector2(667, 186), Vector2(855, 36), true)
	_hint.name = "OpeningHint"
	for seat in Opening.SEATS:
		var x := 445.0 + 222.0*seat
		_seat_text.append(_label(self, "", 20, Vector2(x+15, 130), Vector2(202, 61), true))
		_seat_text[-1].name = "OpeningSeat%d" % seat
		_seat_icon.append(_image(self, ROOM_ART + "game_figure_nong.png", Rect2(x-106, 104, 43, 47)))
		_seat_icon[-1].name = "OpeningRole%d" % seat
	_cards = Control.new()
	_cards.name = "OpeningCards"
	_cards.size = STAGE
	_cards.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_cards)
	_bid_dialog = BidDialog.new()
	add_child(_bid_dialog)
	_bid_dialog.size = STAGE
	_bid_dialog.name = "OpeningBidDialog"
	for button in _bid_dialog.get_children():
		button.name = "Opening" + String(button.name)
	_bid_dialog.chosen.connect(_bid)
	_advance = _button("BeginLandlordBidding", "开始叫倍", Vector2(667, 625), _begin_bid)
	_confirm = _button("ConfirmLandlordHero", "确定武将", Vector2(667, 625), _choose)
	_review_table = _button("ReviewLandlordDealTable", "查看三席牌桌", Vector2(667, 625), _show_deal_table)
	_footer = _label(self, "", 21, Vector2(667, 698), Vector2(935, 39))
	_footer.name = "OpeningBoundary"
	_app.resized.connect(_fit)
	_fit()
	_render()
	return true


func _fit() -> void:
	var k: float = _app._stage.scale.x
	if k <= 0.0:
		return
	var field := _app.size/k
	_background.position = (STAGE-field)/2
	_background.size = field
	if is_instance_valid(_tip):
		_tip.fit(Rect2(_background.position,_background.size))


func _image(parent: Control, path: String, rect: Rect2) -> TextureRect:
	var n := TextureRect.new()
	n.texture = Local.get_local(path) as Texture2D
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.mouse_filter = MOUSE_FILTER_IGNORE
	n.position = rect.position
	n.size = rect.size
	parent.add_child(n)
	return n


func _label(parent: Control, value: String, fs: int, at: Vector2, extent: Vector2, ink := false) -> Label:
	var l := _app._label(parent, value, fs, at, extent) as Label
	if ink:
		l.add_theme_color_override("font_color", Color("#382317"))
		l.add_theme_color_override("font_outline_color", Color("#e6cf9f"))
		l.add_theme_constant_override("outline_size", 1)
	return l


func _button(id: String, text: String, at: Vector2, callback: Callable) -> Button:
	var extent := Vector2(218, 54)
	var b := _app._hit(self, id, text, at, extent, callback, "MidButton") as Button
	_image(b, "original_pc/front/lobby/ui/publicui_setting_btn_bg.png", Rect2(Vector2.ZERO, extent))
	_label(b, text, 24, extent/2, extent)
	return b


func _render() -> void:
	var v := _session.view_for(0)
	var phase: int = v.phase
	var order: PackedInt32Array = v.order
	for seat in Opening.SEATS:
		var caption: String = NAMES[seat]
		var sub := "尚未叫倍"
		if not v.called.is_empty():
			var value: int = v.called[seat]
			if value >= 0: sub = "%d 倍" % value if value > 0 else "放弃"
		if not order.is_empty():
			sub = "%s · %d号行动" % ["地主" if seat == v.landlord else "农民", order.find(seat)+1]
		_seat_text[seat].text = caption + "\n" + sub
		_seat_icon[seat].visible = not order.is_empty()
		_seat_icon[seat].texture = Local.get_local(ROOM_ART + ("game_figure_zhu.png" if seat == v.landlord else "game_figure_nong.png")) as Texture2D
	_advance.visible = phase == Opening.Phase.PREVIEW
	_confirm.visible = phase == Opening.Phase.PICK
	_review_table.visible = phase == Opening.Phase.READY
	_confirm.disabled = _selected.is_empty() or bool(v.locked[0])
	var prompt := ""
	match phase:
		Opening.Phase.PREVIEW:
			_heading.text = "欢乐斗地主 · 本人候选预览"
			prompt = "候选仅供查看；叫倍定身份后才确认武将。"
		Opening.Phase.BIDDING:
			_heading.text = "欢乐斗地主 · 叫倍"
			var seat: int = v.bid.active_seat
			prompt = "轮到你叫倍。" if seat == 0 else "等待%s叫倍。" % NAMES[seat]
		Opening.Phase.PICK:
			_heading.text = "欢乐斗地主 · 正式选将"
			prompt = ("你是第 %d 行动，请选择武将并确定。" % (order.find(0)+1)) if not v.locked[0] else "你已确定，等待本机席确定。"
		Opening.Phase.READY:
			_heading.text = "欢乐斗地主 · 开局准备完毕"
			prompt = "三席角色、行动序、倍数及武将已确定；牌组已准备。"
	_hint.text = prompt
	_footer.text = "本地开局准备 · 无匹配、无奖励；当前停在发牌前。"
	if phase != _painted_phase:
		_painted_phase = phase
		_rebuild_cards(v)
	if phase == Opening.Phase.BIDDING:
		_bid_dialog.present(v.bid)
		if v.bid.active_seat != 0:
			get_tree().create_timer(0.42).timeout.connect(_local_bid.bind(v.bid.active_seat, v.revision, v.bid.highest_bid))
	else:
		_bid_dialog.dismiss()
	if phase == Opening.Phase.PICK:
		for card: Avatar in _selectable.values():
			card.disabled = v.locked[0]


func _show_deal_table() -> void:
	if is_instance_valid(_deal_view) or _session.view_for(0).phase != Opening.Phase.READY:
		return
	var board := DealView.new()
	if not board.setup(_app, _session.handoff()):
		board.free()
		return
	for child in get_children():
		(child as Control).hide()
	_deal_view = board
	add_child(board)
	board.back_requested.connect(back_from_deal_table)
	(board.get_node("BackToLandlordSelection") as Button).grab_focus()


func back_from_deal_table() -> bool:
	if not is_instance_valid(_deal_view):
		return false
	var board := _deal_view
	_deal_view = null
	remove_child(board)
	board.queue_free()
	for child in get_children():
		(child as Control).show()
	_render()
	_review_table.grab_focus()
	return true


func _rebuild_cards(v: Dictionary) -> void:
	dismiss_inspection()
	_selectable.clear()
	for old in _cards.get_children():
		_cards.remove_child(old)
		old.queue_free()
	var preview: bool = v.phase in [Opening.Phase.PREVIEW, Opening.Phase.BIDDING]
	var ready: bool = v.phase == Opening.Phase.READY
	var shown: PackedStringArray = v.selected_heroes if ready else v.candidates
	var slots := shown.size()+Opening.LANDLORD_EXTRA if preview else shown.size()
	for i in slots:
		var center := Vector2(STAGE.x/2 + (i-(slots-1)*0.5)*SLOT_PITCH,SLOT_Y)
		var frame := _image(_cards,STYLE+"game_chr_bg_onlyshow.png",Rect2(center-Vector2(92,137),Vector2(184,274)))
		frame.name = "OpeningSlot%d" % i
		if i >= shown.size():
			var empty := _image(frame,STYLE+"happy1v2_empselbg.png",Rect2(-5,111,194,52))
			empty.name = "UnrevealedOffer"
			continue
		var key: String = shown[i]
		var card := Avatar.new()
		card.name = "OpeningHero%d" % i
		card.configure(key.trim_prefix("pc_hero_").to_int(), key)
		card.position = Vector2(5,11) # HappyFightShowChrs L80 (5,30) from Y-up bottom.
		card.size = CARD_EXTENT
		frame.add_child(card)
		card.select_face(true,false)
		if ready:
			card.mouse_filter = MOUSE_FILTER_IGNORE
			continue
		_selectable[key] = card
		var meta := Forms.profile(key)
		if preview:
			_candidate_hp(card,_source_data(key),str(meta.name))
		else:
			card.tooltip_text = "%s · %s · 体力 %s\n%s" % [meta.name, meta.faction, meta.hp, "、".join(meta.skill_names)]
		card.pressed.connect(_point_card.bind(key))


func _point_card(key: String) -> void:
	var v := _session.view_for(0)
	if not v.candidates.has(key):
		return
	if v.phase in [Opening.Phase.PREVIEW, Opening.Phase.BIDDING]:
		# HappyFightShowChrs:L85–94,314–327. Read CharacterData.sv only for this visible card.
		var brief: String = _source_data(key).get("brief","")
		var card: Avatar = _selectable.get(key)
		if brief.is_empty() or not is_instance_valid(card):return
		dismiss_inspection()
		var fallback := (get_global_transform_with_canvas().affine_inverse() *
			card.get_global_transform_with_canvas()) * (card.size/2)
		_tip = ChrTip.new()
		_tip.name = "OpeningChrTip"
		add_child(_tip)
		_tip.configure(brief,_release_point if _from_mouse_release else fallback,
			Rect2(_background.position,_background.size))
	elif v.phase == Opening.Phase.PICK and not v.locked[0]:
		_selected = key
		for other: String in _selectable.keys():
			_selectable[other].select_face(other == key, Prefs.live().motion == "full")
		_confirm.disabled = false


func _candidate_hp(card: Avatar, meta: Dictionary, display_name: String) -> void:
	var cap := int(meta.get("max_hp",0))
	if cap<=0:return
	var hp := clampi(int(meta.get("initial_hp",cap)),0,cap)
	var shield := maxi(int(meta.get("initial_shield",0)),0)
	# HappyFightShowChrs:L97–109 mounts the preview card's UIHpBar, not live table HP.
	var rail := Control.new()
	rail.name = "OpeningCandidateHP"
	rail.mouse_filter = MOUSE_FILTER_IGNORE
	rail.position = Vector2(CARD_EXTENT.x-6,CARD_EXTENT.y-50)
	rail.set_meta("base_hp",cap)
	rail.set_meta("initial_hp",hp)
	rail.set_meta("initial_shield",shield)
	card.add_child(rail)
	var ratio := float(hp)/cap
	var color := "green" if ratio>2.0/3.0 else ("yellow" if ratio>1.0/3.0 else "red")
	var compact := cap>5 or shield>0 or (cap==5 and display_name.length()>=4)
	for i in (1 if compact else cap):
		var pos := Vector2(-HP_PITCH.x,-HP_PITCH.y*(i+1))
		_image(rail,BODY_PIPS%"gray",Rect2(pos,HP_PITCH)).name = "HPSlot%d"%i
		if i<hp:
			_image(rail,BODY_PIPS%color,Rect2(pos+Vector2(1,1),HP_PITCH-Vector2(2,2))).name = "HPFill%d"%i
	if compact:
		_label(rail,"%d/%d"%[hp,cap],15,Vector2(-10,-31),Vector2(50,23))
	if shield:
		_image(rail,INSPECTION+"game_shield.png",Rect2(-22,-72,24,25)).name = "InitialShield"
		_label(rail,str(shield),14,Vector2(-10,-60),Vector2(24,23))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		# The old tip closes on release without consuming the underlying card/room click.
		dismiss_inspection()
		_release_point = get_global_transform_with_canvas().affine_inverse()*event.position
		_from_mouse_release = true
		_clear_release_flag.call_deferred()


func _clear_release_flag() -> void:
	_from_mouse_release = false


func dismiss_inspection() -> bool:
	if not is_instance_valid(_tip):return false
	remove_child(_tip)
	_tip.queue_free()
	_tip = null
	return true


func _begin_bid() -> void:
	if _session.advance_preview(0, _session.view_for(0).revision):
		_render()


func _bid(revision: int, value: int) -> void:
	if _session.submit_bid(0, revision, value):
		_render()


func _local_bid(seat: int, revision: int, highest: int) -> void:
	# Explicit local policy: one at an empty table; otherwise pass. It is
	# not used for the simulator preset panel, and never claimed as server AI.
	if is_inside_tree() and _session.submit_bid(seat, revision, 1 if highest == 0 else 0):
		_render()


func _choose() -> void:
	if _session.submit_hero(0, _session.view_for(0).revision, _selected):
		_render()
		# AI selection follows the same authority interface and disjoint offers.
		for seat in [1,2]:
			var projected := _session.view_for(seat)
			if projected.candidates.is_empty() or not _session.submit_hero(seat,projected.revision,projected.candidates[0]):
				break
		_render()


func _exit_tree() -> void:
	_session.abort()
