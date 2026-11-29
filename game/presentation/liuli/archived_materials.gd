extends RefCounted
## Historical renderer only; not in the Qinglisha PC distribution.
const Assets:=preload("res://appearance/local_resources.gd")
const TABLETOP:="liuli/board/table.jpg"
static func card_face(card:String)->Texture2D:return Assets.get_local("liuli/card/"+card+".webp") as Texture2D
static func tabletop()->Texture2D:return Assets.get_local(TABLETOP) as Texture2D
