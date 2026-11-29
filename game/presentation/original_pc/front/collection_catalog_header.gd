extends RefCounted
## UiCltWarr:L670–893. Genuine visual references, no simulated account rank or balance.
const ART := "lobby/collection_catalog/"
const TOP := "lobby/collection/"
const BASE := "res://assets/local/original_pc/"


static func build(app: Control, parent: Control, open_rank: Callable, can_open: bool) -> Dictionary:
	var b: TextureRect = app._tex(parent,TOP+"warr_info_bg.png",Vector2(420,103.5),Vector2(840,207))
	b.name = "CollectionBanner"
	app._tex(b,ART+"warr_info_dec.png",Vector2(230,250),Vector2(85,228)).name = "CollectionBannerTassel"
	var rank: Button = app._hit(b,"CollectionRank","查看官阶条件",Vector2(74,71),Vector2(124,138),open_rank,"HugeButtom")
	var medallion: TextureRect = app._tex(rank,"",rank.size/2,Vector2(153,170))
	medallion.name = "StockRankReference"
	var icon := BASE+"mvp/offical_icon_1.png"
	medallion.texture = load(icon) if ResourceLoader.exists(icon,"Texture2D") else null
	rank.tooltip_text = "原版官阶说明；徽章为默认示例，不表示账号已取得官阶"
	var arrow: Button = app._image_button(b,"CollectionRankArrow","查看官阶条件",ART+"warr_arr_official.png",
		Vector2(366,32),Vector2(75,48),open_rank,"","HugeButtom")
	var power: Button = app._image_button(b,"CollectionPower","查看将力与官阶说明",ART+"jl_bar_bg.png",
		Vector2(593.5,23.5),Vector2(377,27),open_rank,"","HugeButtom")
	app._label(power,"将力：未同步",21,power.size/2,Vector2(342,27)).name = "CollectionPowerState"
	for button: Button in [rank,arrow,power]: button.disabled = not can_open
	app._label(b,"官阶未同步",19,Vector2(205,32),Vector2(108,32)).name = "CollectionRankState"
	var coin: TextureRect = app._tex(b,"lobby/collection_upgrade/store_big300_600012.png",Vector2(192,89),Vector2(90,90))
	coin.name = "CollectionCurrency"
	var amount: Label = app._label(b,"—",23,Vector2(192,132),Vector2(90,33))
	amount.name = "CollectionCurrencyUnlinked"
	return {"banner":b,"coin":coin,"amount":amount}


static func show_book(app: Control, parts: Dictionary, skin: bool) -> void:
	var coin := parts.coin as TextureRect
	var path: String = app.BASE+(ART+"store_big300_620038.png" if skin else "lobby/collection_upgrade/store_big300_600012.png")
	coin.texture = load(path) if ResourceLoader.exists(path,"Texture2D") else null
	var count := parts.amount as Label
	count.tooltip_text = ("雁翎" if skin else "将魂")+"余额未同步"
	count.mouse_filter = Control.MOUSE_FILTER_PASS
