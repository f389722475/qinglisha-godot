extends "res://tests/test_native_demo_front.gd"
## Actual hall to native CharacterSoundDlg, independent account and framebuffer.
const Collection := preload("res://presentation/original_pc/front/hall_collection_view.gd")


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out=arg.trim_prefix("--capture-dir=")
	if not ck(DisplayServer.get_name()=="Windows" and "--isolated-prefs" in OS.get_cmdline_user_args()
			and DirAccess.dir_exists_absolute(out),"Windows isolated client"): return
	create_timer(80.0).timeout.connect(func()->void:printerr("PC_HALL_VOICE_LIST timeout");quit(1))
	root.size=Vector2i(1334,750)
	app=(load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	if not await wait_for("welcome",10.0) or not await tap("EnterGame") or not await wait_for("login") or not await signin("native-collection-voice-078",PASS_A): return
	AudioServer.set_bus_mute(0,true)
	Prefs.live().choose_motion("off")
	var before: Dictionary=app.accounts.current.duplicate(true)
	if not await tap("Characters"): return
	var pane: Collection=app._overlay.get_node("CollectionPane")
	if not await collection_query("#1"):return
	if not await tap("SearchResult_1") or not ck(btn("CollectionVoicePreview").get_child(0).texture.get_size()==Vector2(51,49),
			"speaker is the stock detail entry, not general button text"): return
	if not await tap("CollectionVoicePreview"): return
	var dialog: Control=pane._voice_dialog
	if not ck(is_instance_valid(dialog),"speaker opens a real list"): return
	var take1 := btn("CollectionTake_31_1")
	var take2 := btn("CollectionTake_31_2")
	var death := btn("CollectionTake_dead_1")
	var words: RichTextLabel=dialog.find_child("CollectionLine_31_2",true,false)
	var death_words: RichTextLabel=dialog.find_child("CollectionLine_dead_1",true,false)
	if not ck(dialog._panel.size==Vector2(933,525) and not pane._voice.playing
			and take1.get_parent().global_position.x<take2.get_parent().global_position.x
			and take1.get_parent().global_position.y==take2.get_parent().global_position.y
			and words.text=="惟贤惟德，能服于人" and death_words.text=="这就是，桃园吗"
			and death.disabled and btn("CollectionTake_32_1")!=null,
			"default opens both skill groups and authentic unavailable death text, at stock two-column size, without autoplay"): return
	await _draw("01-original-liubei-voice-list.png")
	if not await tap("CollectionTake_31_1") or not ck(pane._voice.playing
			and pane._voice.stream.resource_path.ends_with("/SKILL_31_1_1.mp3"),"starts the first explicitly clicked installed take"): return
	if not await tap("CollectionTake_31_2") or not ck(pane._voice.playing
			and pane._voice.stream.resource_path.ends_with("/SKILL_31_1_2.mp3"),"second take is not random, replaces the first stream"): return
	root.size=Vector2i(1024,768)
	await frames(8)
	if not ck(dialog._panel.size==((pane._visible_area.size*0.7).floor())
			and pane._detail.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,
			"modal resizing is native proportional at 4:3 and blocks underlying modes and shelf"): return
	await _escape()
	if not ck(pane._voice_dialog==null and not pane._voice.playing and btn("CollectionVoicePreview").has_focus(),
			"Escape stops playback, preserves detail, and restores focus to speaker"): return
	if not await tap("Close"): return
	if not await collection_query("#2"):return
	if not await tap("SearchResult_2") or not await tap("CollectionMode_guozhan") or not await tap("CollectionVoicePreview"): return
	dialog=pane._voice_dialog
	var variant := btn("CollectionTake_685_1")
	var meta: Dictionary=variant.get_meta("native_clip")
	if not ck(meta.file=="SKILL_33_32016_1" and btn("CollectionTake_33_1")==null,
			"Country selects its own character ID and exact spell filename, not the identity list"): return
	await click_here(dialog._shade.get_global_transform_with_canvas()*Vector2(16,16))
	if not ck(pane._voice_dialog==null and pane._mode().character==32016,
			"outside click closes the modal without changing the selected country mode"): return
	if not await tap("Close") or not await tap("Close") or not await tap("Skins"):return
	pane=app._overlay.get_node("CollectionPane")
	if not await collection_query("#104"):return
	if not await tap("SearchResult_104") or not await tap("CollectionVoicePreview"): return
	dialog=pane._voice_dialog
	var none := btn("CollectionTake_31_1")
	var skin_line: RichTextLabel=dialog.find_child("CollectionLine_31_1",true,false)
	if not ck(none.disabled and none.get_meta("native_clip").file=="SKILL_104_rende_1"
			and skin_line.text=="仁德之君，则所向披靡也！" and not pane._voice.playing
			and none.get_child(0).texture.resource_path.ends_with("chr_spell_voice_2.png"),
			"skin text is not replaced with base just because the exact audio is unavailable"):return
	await _draw("02-skin-specific-text-4x3.png")
	if not await tap("Close") or not ck(pane._voice_dialog==null,"close button returns to skin card detail"):return
	if not await tap("Close") or not ck(pane._detail==null and pane._list.visible,"returns to skin book before new search"):return
	if not await collection_query("#90001"):return
	if not ck(btn("SearchResult_90001")!=null,"native skin id query resolves installed audio-preview entry"):return
	if not await tap("SearchResult_90001") or not await tap("CollectionVoicePreview"):return
	dialog=pane._voice_dialog
	var packed := btn("CollectionTake_1598_1")
	if not ck(not packed.disabled and packed.get_meta("native_clip").file=="SKILL_1598_yuli_1"
			and int(packed.get_meta("native_clip").store)==2,"mounted native extra clip is discoverable for the actual installed skin"):return
	if not await tap("CollectionTake_1598_1") or not ck(pane._voice.playing and pane._voice.stream is AudioStreamMP3
			and pane._voice.stream.data.size()>0 and dialog._poster.file=="SKILL_1598_yuli_1"
			and pane._voice.stream.data==dialog._bundle.read_file("skill/SKILL_1598_yuli_1.mp3"),
			"actual local sound archive loads and starts the exact requested MP3 bytes"):return
	root.size=Vector2i(1580,650)
	await frames(8)
	await _draw("03-packed-native-skin-wide.png")
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	wheel.factor=2.0
	wheel.position=dialog._scroll.get_global_transform_with_canvas()*(dialog._scroll.size/2)
	wheel.global_position=wheel.position
	root.push_input(wheel,true)
	var released:=wheel.duplicate() as InputEventMouseButton
	released.pressed=false
	root.push_input(released,true)
	await frames()
	if not ck(dialog._scroll.scroll_vertical>0,"pointer wheel exposes additional recorded rows in wide window"):return
	if not await tap("Close") or not ck(pane._voice_dialog==null and pane._selection=="90001"
			and not pane._voice.playing and btn("CollectionVoicePreview").has_focus(),
			"closing stops the archive clip, retains preview and restores speaker"):return
	if not ck(app.accounts.current==before,"preview never changes local profile, skin equipment or preferences"): return
	_write()
	print("PC_HALL_VOICE_LIST PASS ",proofs.size())
	quit()


func _escape() -> void:
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	await frames()
