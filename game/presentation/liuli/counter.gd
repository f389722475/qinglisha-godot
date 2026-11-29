extends Control
## Same column ordering as 手杀ui paidui; no access to the hidden draw order.

const C := preload("res://content/identity_catalog.gd")
const S := preload("res://presentation/liuli/skin.gd")
const U := preload("res://presentation/ui_kit.gd")
const TITLES := ["点数", "花色", "锦囊", "基本", "装备", "延时锦囊"]
const INK := Color("#d1c1a0")


func _ready() -> void:
	S.bind(self)
	$Dismiss.pressed.connect(hide)
	_build_columns()
	$Sheet/Scroll.resized.connect(_arrange)
	$Sheet/Scroll/Columns.minimum_size_changed.connect(_sync_scroll_extent)
	resized.connect(_arrange)
	_arrange()


func open() -> void:
	get_viewport().gui_release_focus()
	show()


func _build_columns() -> void:
	var ranks: Dictionary = {}
	var suits: Dictionary = {}
	var counts: Dictionary = {}
	var spades := 0
	var red_sha := 0
	var black_sha := 0
	for spec in C.DECK.SPECS:
		var suit: String = spec[0]
		var rank: int = spec[1]
		var card: String = spec[2]
		ranks[rank] = int(ranks.get(rank, 0)) + 1
		suits[suit] = int(suits.get(suit, 0)) + 1
		counts[card] = int(counts.get(card, 0)) + 1
		if suit == "spade" and rank >= 2 and rank <= 9:
			spades += 1
		if card == "sha":
			if C.is_red(suit):
				red_sha += 1
			else:
				black_sha += 1
	var groups := [[], [["黑桃2~9", spades]], [], [], [], []]
	for i in range(1, 14):
		groups[0].append([str(i), ranks.get(i, 0)])
	for suit in ["heart", "spade", "club", "diamond"]:
		groups[1].append([C.SUITS[suit], suits.get(suit, 0)])
	for kind in ["sha", "shan", "tao", "wuxie", "guohe", "wuzhong", "juedou", "zhuge", "qinggang", "bagua"]:
		var i := int({"basic": 3, "trick": 2, "weapon": 4, "armor": 4}[C.CARDS[kind].kind])
		groups[i].append([C.card_name(kind), counts.get(kind, 0)])
		if kind == "sha":
			for row in [["火杀", 0], ["雷杀", 0], ["红杀", red_sha], ["黑杀", black_sha]]:
				groups[i].append(row)
	groups[5].append(["—", 0])

	for i in range(TITLES.size()):
		var column := Control.new()
		column.name = "Column_%d" % i
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$Sheet/Scroll/Columns.add_child(column)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.custom_minimum_size.y = 57 + groups[i].size() * 32.0
		var heading := S.text(TITLES[i], 22, Color("#c4b69c"), true)
		U.fit(heading, column)
		heading.anchor_bottom = 0
		heading.offset_bottom = 53
		if i > 0:
			var bar := ColorRect.new()
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.color = Color("#77604ba8")
			U.fit(bar, column)
			bar.anchor_right = 0
			bar.offset_right = 2
			bar.offset_top = 54
			bar.offset_bottom = -13
		for n in range(groups[i].size()):
			var item: Array = groups[i][n]
			var r := Control.new()
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			U.fit(r, column)
			r.anchor_bottom = 0
			r.offset_top = 57 + n * 32.0
			r.offset_bottom = r.offset_top + 28.0
			var image := S.image("counter.value_label")
			image.stretch_mode = TextureRect.STRETCH_SCALE
			U.fit(image, r)
			image.offset_left = 11
			image.anchor_right = 0.75
			image.offset_right = -4
			var name_label := S.text(String(item[0]), 16, Color("#23180e"), true)
			U.fit(name_label, r)
			name_label.offset_left = 11
			name_label.anchor_right = 0.75
			name_label.offset_right = -4
			name_label.add_theme_constant_override("outline_size", 0)
			var value := S.text("×%s" % item[1], 16, INK, true)
			U.fit(value, r)
			value.anchor_left = 0.76
			value.offset_right = -3


func _arrange() -> void:
	var scroll := $Sheet/Scroll as ScrollContainer
	var grid := $Sheet/Scroll/Columns as GridContainer
	if scroll.size.x <= 0.0 or size.y <= 0.0:
		return
	var readable_width := 162.0 * clampf(size.y / 720.0, 1.0, 1.35)
	var available := scroll.size.x - scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var fit := floori(available / readable_width)
	grid.columns = 6 if fit >= 6 else (3 if fit >= 3 else maxi(1, fit))


func _sync_scroll_extent() -> void:
	var scroll := $Sheet/Scroll as ScrollContainer
	# 4.8 beta3 stores the content extent while measuring minimum size. The viewport
	# minimum itself can stay unchanged after reflow, so refresh the extent before sorting.
	scroll.get_minimum_size()
	scroll.queue_sort()
