extends RefCounted
## Local native art IDs; never resolve an avatar or theme as a path from player text.
const ART := "res://assets/local/original_pc/front/lobby/"
const DEFAULT_HEAD := "310"
const DEFAULT_THEME := "186"
const CHOICES := {
	"hall_theme":{"186":"持剑 · 186","185":"金戈 · 185"},
	"welcome_theme":{"follow":"跟随大厅","186":"主题 186","185":"主题 185","stock":"经典开屏"},
	"hall_layout":{"anniversary":"横排大厅","classic":"经典分区"}
}
static var _heads := {}
static var _ordered:Array[String]=[]
static func heads()->Dictionary:
	if _heads.is_empty() and FileAccess.file_exists(ART+"ui/heads.json"):
		var doc=JSON.parse_string(FileAccess.get_file_as_string(ART+"ui/heads.json"))
		if doc is Dictionary:_heads=doc
	return _heads
static func ids()->Array[String]:
	if _ordered.is_empty():
		_ordered.assign(heads().keys());_ordered.sort_custom(func(a:String,b:String)->bool:return int(a)<int(b))
	return _ordered
static func face(id:String)->AtlasTexture:
	var data:Array=heads().get(id,[])
	if data.size()!=3:return null
	var path:=ART+"ui/heads-%d.png"%int(data[0])
	if not ResourceLoader.exists(path):return null
	var tex:=AtlasTexture.new();tex.atlas=load(path);tex.region=Rect2(int(data[1]),int(data[2]),88,88);tex.filter_clip=true
	return tex
