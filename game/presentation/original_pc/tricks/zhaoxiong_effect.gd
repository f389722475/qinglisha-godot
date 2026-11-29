extends Control
## Native 806/1327, GameAnimEffect:2891–2899. Five independent sheets, clipped meshes
## in authored draw order. Decompress only the current and next piece, not a 56 MB pose dump.
const Clip := preload("res://presentation/original_pc/tricks/group_trick_clip.gd")
const Group := preload("res://presentation/original_pc/tricks/group_trick_effect.gd")
const Loads := preload("res://presentation/visual_loads.gd")
const Prefs := preload("res://application/client_preferences.gd")
const BASE := "res://assets/local/original_pc/zhaoxiong_spine/"
const COUNT := 201
const BLOCK := 24
const LAST := 8
const SFX := "effect_simazhao_skill.mp3"

var _slots:Array[Group.Slot]=[]
var _pivot:=Node2D.new()
var _sound:=AudioStreamPlayer.new()
var _add:=CanvasItemMaterial.new()
var _pages:Array[Texture2D]=[]
var _bank:Dictionary={}
var _waiting:Dictionary={}
var _generation:=0
var _tail:=-1
var _revision:=-1
var _requested:=-1
var _clock:=0.0
var _active:=false
var _tick:=-1
var _sound_fired:=false

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	mouse_behavior_recursive=MOUSE_BEHAVIOR_DISABLED
	clip_contents=true;focus_mode=Control.FOCUS_NONE;texture_filter=TEXTURE_FILTER_LINEAR
	_add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	add_child(_pivot);add_child(_sound)
	resized.connect(_layout);_layout();stop()

func _layout()->void:
	_pivot.position=size*0.5
	_pivot.scale=Vector2.ONE*maxf(size.x/1334.0,0.01)

func observe(revision:int)->void:
	if revision<_revision:reset()
	_revision=revision
	if _requested>=0 and _requested!=revision and not _active:stop()

func reset()->void:
	stop();_tail=-1;_revision=-1

func stop()->void:
	_generation+=1;_active=false;_requested=-1;_tick=-1;_sound_fired=false
	_waiting.clear();_bank.clear();_pages.clear()
	_sound.stop();_sound.stream=null
	for s:Group.Slot in _slots:s.hide();s.page=null;s.pose={}
	_pivot.hide();set_process(false)

func offer(e:Dictionary)->void:
	var seq:=int(e.get("seq",-1))
	if e.get("kind")!="skill" or e.get("native_spell_id")!=1327 or e.get("native_clip")!="smz_zhaoxiong" or seq<=_tail:return
	stop();_tail=seq;_requested=_revision
	var paths:=PackedStringArray([BASE+SFX,BASE+"play_0.tres"])
	for i in 5:paths.append(BASE+"page_%d.png"%i)
	Loads.live().prepare(paths,_first.bind(_generation))

func _first(resources:Dictionary,g:int)->void:
	if g!=_generation or not is_inside_tree():return
	for i in 5:
		var sheet:=resources.get(BASE+"page_%d.png"%i) as Texture2D
		if sheet==null:stop();return
		_pages.append(sheet)
	if not _store(resources,0):stop();return
	_sound.stream=resources.get(BASE+SFX) as AudioStream
	_active=true;_clock=0.0;_pivot.show();_display(0);set_process(true);_prefetch(1)

func _store(resources:Dictionary,i:int)->bool:
	var clip:=resources.get(BASE+"play_%d.tres"%i) as Clip
	if clip==null or not clip.prepare(mini(BLOCK,COUNT-i*BLOCK),78,1600,false,false,5):return false
	_bank[i]=clip
	return true

func _prefetch(i:int)->void:
	if i>LAST or _waiting.has(i) or _bank.has(i):return
	_waiting[i]=true
	Loads.live().prepare(PackedStringArray([BASE+"play_%d.tres"%i]),_next.bind(_generation,i))

func _next(resources:Dictionary,g:int,i:int)->void:
	if g!=_generation or not is_inside_tree():return
	_waiting.erase(i)
	if not _store(resources,i):stop()

func _process(delta:float)->void:
	if not _active:return
	var level:=float(Prefs.live().audio_level("effects"))/100.0
	_sound.volume_linear=db_to_linear(-10)*level
	if level<=0 and _sound.playing:_sound.stop()
	var desired:=_clock+delta
	# Never let a late page request skip the entire clip or replay its authored sound.
	var tick:=mini(floori(desired*60),COUNT-1)
	if tick/BLOCK>_tick/BLOCK+1:tick=mini((_tick/BLOCK+1)*BLOCK,COUNT-1);desired=float(tick)/60
	var i:=int(tick/BLOCK)
	if not _bank.has(i):_prefetch(i);return
	_clock=desired
	if tick!=_tick:_display(tick)
	if _tick>=2 and not _sound_fired:
		_sound_fired=true
		if level>0 and _sound.stream!=null:_sound.play()
	if _clock>=float(COUNT)/60.0:stop()

func _display(tick:int)->void:
	_tick=tick
	var i:=int(tick/BLOCK)
	for key:int in _bank.keys():
		if key<i:_bank.erase(key)
	var clip:Clip=_bank[i]
	var runs:=clip.frame(tick%BLOCK)
	while _slots.size()<runs.size():
		var slot:=Group.Slot.new();_pivot.add_child(slot);_slots.append(slot)
	for j in _slots.size():
		var slot:=_slots[j];slot.visible=j<runs.size()
		if slot.visible:
			var r:Dictionary=runs[j]
			slot.pose=r;slot.page=_pages[int(r.page)];slot.material=_add if r.blend==1 else null;slot.queue_redraw()
		else:slot.pose={};slot.page=null
	if tick%BLOCK>=BLOCK/2:_prefetch(i+1)
