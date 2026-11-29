extends Node
const Cat:=preload("res://application/lobby_catalog.gd")
var endpoint:=""
var session:=""
var ready_local:=false
var _http:HTTPRequest
var _queue:Array[String]=[]
var _waiting:=false
var status:="direct"
var _retry:=0
func start()->void:
	for arg:String in OS.get_cmdline_user_args():
		if not arg.begins_with("--local-front="):continue
		var v:=arg.trim_prefix("--local-front=").split("/")
		if v.size()==2 and v[0].is_valid_int() and int(v[0]) in range(1,65536) and v[1].length()==48 and v[1].is_valid_hex_number(false):
			endpoint="http://127.0.0.1:"+v[0];session=v[1]
		break
	if endpoint.is_empty():return
	status="connecting";_http=HTTPRequest.new()
	add_child(_http);_http.use_threads=true;_http.timeout=8;_http.body_size_limit=65536;_http.max_redirects=0;_http.request_completed.connect(_done)
	_waiting=true
	if _http.request(endpoint+"/v1/catalog")!=OK:_waiting=false
func record(value:String)->void:
	if endpoint.is_empty():return
	if _queue.size()<64:_queue.append(value)
	_pump()
func _done(result:int,code:int,_headers:PackedStringArray,body:PackedByteArray)->void:
	_waiting=false
	status="http %d / %d"%[result,code]
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		if ready_local and _retry<2:
			_retry+=1;get_tree().create_timer(0.2*_retry).timeout.connect(_pump);return
		endpoint="";session="";ready_local=false;_queue.clear();return
	_retry=0
	if not ready_local:
		var catalog=JSON.parse_string(body.get_string_from_utf8())
		if not catalog is Dictionary or catalog.get("service","")!="qinglisha-local-front" or int(catalog.get("avatars",-1))!=Cat.heads().size() or catalog.get("default_avatar")!=Cat.DEFAULT_HEAD:
			endpoint="";_queue.clear();return
		ready_local=true
		status="paired"
		_http.timeout=24
	elif not _queue.is_empty():
		_queue.pop_front()
	_pump.call_deferred()
func _pump()->void:
	if _waiting or not ready_local or _queue.is_empty():return
	_waiting=true;var value:=_queue[0]
	var err:=_http.request(endpoint+"/v1/ui-event",["X-Local-Session: "+session,"Content-Type: text/plain"],HTTPClient.METHOD_POST,value)
	if err==ERR_BUSY:
		_waiting=false;get_tree().create_timer(0.05).timeout.connect(_pump);return
	if err!=OK:
		_waiting=false;ready_local=false;endpoint="";_queue.clear()
