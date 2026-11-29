extends RefCounted
## The authored edit-animation keys from the installed PC GUI modules.
## Times are frame positions on the recorded 60 Hz source timeline, independent of monitor FPS.
const ENTER_DELAY := 0.23
const CALLBACK_HOLD := 1.0 / 30.0 # EditorAnimResolver L110
const EXIT_END := 16.0 / 60.0 + CALLBACK_HOLD
const CLASSIC_ENTER_END := 16.0 / 60.0
# Original recommendation art's alpha ends at frame 22, even though the local entry is absent.
const ANNIVERSARY_ENTER_END := 22.0 / 60.0
const CHROME_TRAVEL := 136.0 # LobbyScene L24, L1629–1630, L1651, L1665.
const CHROME_DURATION := 0.2
const LEFT_REVEAL := 0.3 # LobbyScene L1662–1664.
const CLASSIC_ARRIVAL_MOTION := 0.5 # LobbyMiddleView L304–305, L315–319.
const CLASSIC_ARRIVAL_END := CLASSIC_ARRIVAL_MOTION + 0.05
# The last authored key belongs to the server new-player promotion slot.
const ANN_ARRIVAL_END := 25.0 / 60.0 + CALLBACK_HOLD

# The initial arrival is its own edit animation, not the layout switch.
# UILobbyMiddleView2026 L998–1062. Same row format as ANN_ENTER below.
const ANN_ARRIVAL := {
	"RankMedal": [1,[0,8,16],[-175.0,-181.6822,-183.7],-183.7,0,14],
	"Landlord": [0,[4,12,17,22],[161.0,175.4821,178.909,179.3],179.3,4,22],
	"Ranked": [0,[4,12,17,22],[-139.0,-150.8462,-152.9881,-153.6],-153.6,4,17],
	"Classic": [0,[10,16,20,24],[-370.0,-380.9203,-387.8533,-389.0],-389.0,10,20],
	"Event": [0,[10,16,20,24],[406.0,412.1594,412.9167,413.3],413.3,10,20],
	"Legend": [-1,[],[],0.0,13,22],
}

# UILobbyMiddleView L737–800 (exit) and L802–867 (enter).
# Absolute Y in Cocos, converted relative to each control's neutral point.
const CLASSIC_EXIT_Y := {
	"Classic": [0.0, -58.37304, -74.02578, -75.93093, -76.0],
	"Ranked": [0.0, -58.37304, -74.02578, -75.80315, -76.0],
	"Event": [-120.0, -178.373, -194.0258, -195.8032, -196.0],
	"Legend": [-120.0, -178.373, -194.0258, -195.5764, -196.0],
	"Landlord": [124.0, 72.04688, 51.9045, 48.1366, 48.0],
}
const CLASSIC_ENTER_Y := {
	"Classic": [-76.0, -17.62696, -2.152051, -0.1072321, 0.0],
	"Ranked": [-76.0, -17.62696, -0.5959492, -0.1354431, 0.0],
	"Event": [-197.0, -132.0313, -120.8316, -120.3472, -120.0],
	"Legend": [-199.0, -132.3438, -120.4173, -120.0407, -120.0],
	"Landlord": [58.0, 113.6875, 123.6513, 123.9208, 124.0],
}

# UILobbyMiddleView2026 L847–912 (enter) and L913–976 (exit).
# Each row: 0 = Cocos X; 1 = Cocos Y; then frame keys, values, neutral coordinate, alpha range.
const ANN_ENTER := {
	"RankMedal": [1,[0,6,10,13,15],[-153.0,-180.5072,-183.2095,-183.6839,-183.7],-183.7,0,10],
	"Ranked": [0,[3,16],[-125.0,-153.6],-153.6,3,10],
	"Landlord": [0,[3,16],[158.0,179.3],179.3,3,10],
	"Classic": [0,[7,17],[-334.0,-389.0],-389.0,7,13],
	"Event": [0,[7,17],[379.0,413.3],413.3,7,13],
	"Legend": [-1,[],[],0.0,14,21],
}
const ANN_EXIT := {
	"RankMedal": [1,[8,16],[-183.7,-155.0],-183.7,8,16],
	"Ranked": [0,[6,15],[-153.6,-134.0],-153.6,6,12],
	"Landlord": [0,[6,15],[179.3,161.0],179.3,6,12],
	"Classic": [0,[4,13],[-389.0,-369.0],-389.0,4,11],
	"Event": [0,[4,13],[413.3,400.0],413.3,4,10],
	"Legend": [-1,[],[],0.0,0,7],
}


static func capture(layer: Control) -> void:
	for tile: Control in layer.get_children():
		tile.set_meta("switch_rest", tile.position)


static func reset(layer: Control) -> void:
	for tile: Control in layer.get_children():
		tile.position = tile.get_meta("switch_rest")
		tile.modulate.a = 1.0


static func enter_end(style: String) -> float:
	return (CLASSIC_ENTER_END if style == "classic" else ANNIVERSARY_ENTER_END) + CALLBACK_HOLD


static func arrival_end(style: String) -> float:
	return CLASSIC_ARRIVAL_END if style == "classic" else ANN_ARRIVAL_END


static func apply_arrival(layer: Control, style: String, secs: float, width: float) -> void:
	var t := clampf(secs / CLASSIC_ARRIVAL_MOTION, 0.0, 1.0)
	for tile: Control in layer.get_children():
		var rest: Vector2 = tile.get_meta("switch_rest")
		if style == "classic":
			# Cocos EaseExponentialOut(MoveBy): the tiles travel in parallel.
			tile.position = rest + Vector2(width * pow(2.0,-10.0*t) if t < 1.0 else 0.0,0)
			tile.modulate.a = 1.0
		else:
			_apply_ann(tile,rest,ANN_ARRIVAL[tile.name],secs*60.0,true)


static func apply(layer: Control, style: String, entering: bool, secs: float) -> void:
	var frame := secs * 60.0
	for tile: Control in layer.get_children():
		var rest: Vector2 = tile.get_meta("switch_rest")
		if style == "classic":
			var y: Array = CLASSIC_ENTER_Y[tile.name] if entering else CLASSIC_EXIT_Y[tile.name]
			var keys := [0,5,10,13,16] if entering else [0,6,9,12,16]
			var neutral: float = CLASSIC_ENTER_Y[tile.name][-1]
			tile.position = rest + Vector2(0, neutral - _sample(frame, keys, y))
			tile.modulate.a = _ramp(frame,0,10) if entering else 1.0-_ramp(frame,6,16)
		else:
			_apply_ann(tile,rest,ANN_ENTER[tile.name] if entering else ANN_EXIT[tile.name],frame,entering)


static func _apply_ann(tile: Control, rest: Vector2, row: Array, frame: float, entering: bool) -> void:
	var pos := rest
	if row[0] == 0: pos.x += _sample(frame,row[1],row[2]) - row[3]
	elif row[0] == 1: pos.y -= _sample(frame,row[1],row[2]) - row[3]
	tile.position = pos
	var ramp := _ramp(frame,row[4],row[5])
	tile.modulate.a = ramp if entering else 1.0-ramp


static func _ramp(frame: float, a: float, b: float) -> float:
	return clampf((frame-a)/(b-a),0.0,1.0)


static func _sample(frame: float, keys: Array, values: Array) -> float:
	if frame <= keys[0]: return values[0]
	for i in range(1, keys.size()):
		if frame <= keys[i]: return lerpf(values[i-1],values[i],_ramp(frame,keys[i-1],keys[i]))
	return values[-1]
