extends RefCounted
## Presentation boundary. Keep rule verbs / option IDs unchanged in the request, AI and replay.
const C:=preload("res://content/identity_catalog.gd")
const Lords:=preload("res://rules/pc_native_lord_rules.gd")
static func readable(s:String)->bool:
	if s.is_empty():return false
	# Latin prefixes like SP/OL in proper names are valid; wire verbs use lower-case ASCII.
	if s.contains("_"):return false
	for i in s.length():
		if s.unicode_at(i)>127:return true
	return false
static func render(existing:String,action:String,d:Dictionary,op:Dictionary,skill_name:Callable,identify:Callable)->String:
	var useful:=readable(existing) and (not existing.begins_with("发动") or readable(existing.trim_prefix("发动")))
	if useful and action not in [Lords.GIFT,Lords.FORM,Lords.REQUEST] and d.get("kind")!=Lords.RENDE:return existing
	var target:=int(op.get("target",-1));var who: String=identify.call(target) if target>=0 else ""
	var skill:=str(op.get("skill",""))
	var title:=str(skill_name.call(skill)) if not skill.is_empty() else ""
	if not readable(title):title=""
	match action:
		Lords.GIFT:return "仁德 · 交给手牌"
		Lords.FORM:
			var face:=C.card_name(str(op.get("effective","")),str(op.get("nature","")))
			return "仁德 · 对%s使用【%s】"%[who,face] if op.get("effective")=="sha" and target>=0 else "仁德 · 使用【%s】"%face
		Lords.REQUEST:
			var name:=str({"jijiang":"激将","hujia":"护驾","yj_qinwang":"勤王"}.get(skill,title))
			return ("发动"+name if not name.is_empty() else "请求协助")+(" · 对"+who if d.get("kind")=="play" and target>=0 else "")
	if d.get("kind")==Lords.RENDE:
		if action=="give":return "交给"+who
		if action=="select":return "选择手牌"
		if action=="pass":return "取消"
	if useful:return existing
	var supplied:=str(op.get("label",""))
	if readable(supplied):return supplied
	var plain:Dictionary={"select":"选择","give":"交给","draw":"摸牌","commit":"确定","discard":"弃置","use":"使用","respond":"打出","pass":"取消","invoke":"发动"}
	if action=="invoke" and title.is_empty():return "发动技能"
	if plain.has(action):return str(plain[action])+(" "+who if target>=0 else (" "+title if not title.is_empty() else ""))
	if not title.is_empty():return title+(" · "+who if target>=0 else "")
	return "选择"+who if target>=0 else "选择此项"
