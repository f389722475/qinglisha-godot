extends "res://tests/test_native_demo_front.gd"
## Native hall -> current rank conditions -> both installed rewards presentations.
const Rank := preload("res://presentation/original_pc/front/hall_rank_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"isolated Windows client"):return
	create_timer(75.0).timeout.connect(func()->void:printerr("PC_RANK_REWARDS timeout");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") 			or not await signin("local-rank-rewards",PASS_A):return
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_motion("off")
	var before: Dictionary=app.accounts.current.duplicate(true)
	if not await tap("OfficialRank"):return
	var page: Rank=app._overlay.get_node("HallRankPane")
	if not ck(page._rewards.levels.size()==22 and page._rewards.goods.size()==43,"installed tiers and definitions, not logical properties of this user"):return
	if not await tap("OfficialRankTier0") or not ck(btn("RankPrize")==null and btn("RankSalary")==null,
			"Soldier has no configured rewards, so no entry buttons"):return
	if not await tap("RankDetailClose") or not await tap("OfficialRankTier1"):return
	if not ck(btn("RankPrize")!=null and btn("RankSalary")==null,"a rank without weekly pay offers only promotion gift"):return
	if not await tap("RankPrize"):return
	var pane: Control=page._reward_view
	var recruit: TextureRect=pane.find_child("RankItem_prize_10_434601",true,false)
	if not ck(recruit.get_meta("item")=={"id":434601,"name":"招募令","count":1}
			and recruit.get_node("RankRewardCount").text=="×1" and recruit.get_node_or_null("NativeRewardIcon")==null
			and recruit.get_node("RankRewardNameFallback").text=="招募令",
			"one native recruitment reward and textual fallback where that item's icon is not installed"):return
	if not await tap("RankRewardClose") or not ck(btn("RankPrize").has_focus(),"returns to exact preview trigger"):return
	if not await tap("RankDetailClose") or not await tap("OfficialRankTier5") or not await tap("RankPrize"):return
	pane=page._reward_view
	var painted: TextureRect=pane.find_child("RankItem_prize_50_933401",true,false)
	var icon: TextureRect=painted.get_node("NativeRewardIcon")
	var pill: TextureRect=pane.find_child("RankItem_salary_50_9010001",true,false)
	if not ck(painted.get_meta("item").name=="钟繇" and icon.texture is AtlasTexture
			and pane._body.find_children("RankItem_prize_*","TextureRect",true,false).size()==6
			and pill.get_meta("item").count==10 and pane._panel.size.x==792,
			"six authentic tier rewards, matching installed character icon and width branch"):return
	if not await tap("RankPrizeGrade_51"):return
	var selected: TextureRect=pane.find_child("RankItem_salary_51_9010001",true,false)
	if not ck(pane._grade==1 and pane._heading.text=="先锋将军二等 · 官阶奖励" and selected.get_meta("item").count==13
			and pane.find_child("RankItem_salary_50_9010001",true,false)==null
			and pane.find_child("RankItem_prize_51_9990125",true,false).get_meta("item").count==100,
			"selecting second grade refreshes both reward rails without leaking the previous row"):return
	await _draw("01-rank-promotion-prizes.png")
	if not await tap("RankRewardClose") or not await tap("RankSalary"):return
	pane=page._reward_view
	var third: TextureRect=pane.find_child("RankItem_salary_50_9010001",true,false)
	var first: TextureRect=pane.find_child("RankItem_salary_52_9010001",true,false)
	if not ck(pane.name=="RankWeeklyPreview" and pane._panel.size.x==480 and first.position.y<third.position.y
			and first.get_meta("item").count==16 and third.get_meta("item").count==10,
			"independent weekly dialog lists only configured salaries in native descending sub-id order"):return
	root.size=Vector2i(1024,768)
	await frames(8)
	var under:=btn("RankDetailClose")
	await click_here(under.get_global_transform_with_canvas()*(under.size/2))
	if not ck(page._reward_view==pane and page._detail!=null and page._detail_panel.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,
			"weekly overlay blocks underlying criteria controls at 4:3"):return
	await _draw("02-rank-weekly-4x3.png")
	await _escape()
	if not ck(page._reward_view==null and page._detail!=null and btn("RankSalary").has_focus(),
			"first Escape restores weekly entry focus, not the lobby"):return
	await _escape()
	if not ck(page._detail==null and btn("OfficialRankTier5").has_focus(),"second Escape restores rank badge"):return
	root.size=Vector2i(1600,680)
	await frames(8)
	if not await tap("OfficialRankTier9") or not await tap("RankSalary"):return
	pane=page._reward_view
	var coin: TextureRect=pane.find_child("RankItem_salary_92_694001",true,false)
	if not ck(coin.get_meta("item").name=="银币" and coin.get_meta("item").count==2000
			and pane._panel.size.x==480 and pane._shade.size.x>1334,
			"regular top rank uses real named silver payout, and the shade follows ultrawide geometry"):return
	await _draw("03-rank-top-weekly-wide.png")
	if not await tap("RankRewardClose") or not await tap("RankDetailClose") or not await tap("RankBack"):return
	if not ck(btn("OfficialRank").has_focus() and app._overlay==null and before==app.accounts.current,
			"read-only throughout, with real focus restoration to the hall shortcut"):return
	_write()
	print("PC_RANK_REWARDS PASS ",proofs.size())
	quit()


func _escape() -> void:
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_ESCAPE
	root.push_input(key,true)
	await frames()
