class_name CoopClient
extends Node
## Cliente do coop online: salas com código via Durable Object + WebSocket.
## Modelo host-autoritativo: o celular de quem criou a sala simula o mundo
## (escorpiões, moedas, vida, placar) e transmite snapshots; convidados
## enviam posição/tiros/coletas. Sem login; só nome e personagem exibidos.

signal room_created(code: String)
signal joined(welcome: Dictionary)
signal players_updated(players: Array, started: bool, phase: int)
signal game_started(phase: int)
signal message_received(msg: Dictionary)
signal error_message(message: String)
signal disconnected

const API_BASE := "https://animavillage-rooms.animavillage.workers.dev"
const WS_BASE := "wss://animavillage-rooms.animavillage.workers.dev"

var my_id := ""
var is_host := false
var room_code := ""
var players: Array = []
var started := false
var phase := 0

var _ws: WebSocketPeer
var _http: HTTPRequest
var _name := ""
var _character := ""
var _join_sent := false
var _intentional_close := false
var _reconnect_left := 0
var _reconnect_timer := 0.0
var _was_joined := false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_create_completed)


func create_room(player_name: String, character: String) -> void:
	_name = player_name
	_character = character
	var err := _http.request(API_BASE + "/rooms", PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST, "{}")
	if err != OK:
		error_message.emit("Não foi possível criar a sala. Verifique a internet e tente de novo.")


func join_room(code: String, player_name: String, character: String) -> void:
	_name = player_name
	_character = character
	room_code = code.strip_edges().to_upper()
	_intentional_close = false
	_reconnect_left = 5
	_connect()


func leave() -> void:
	_intentional_close = true
	_was_joined = false
	if _ws != null:
		_ws.close()
		_ws = null
	my_id = ""
	is_host = false
	players = []
	started = false


func start_game(phase_idx: int) -> void:
	send({"t": "start", "phase": phase_idx})


func send(msg: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))


func _connect() -> void:
	_join_sent = false
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url("%s/rooms/%s/ws" % [WS_BASE, room_code.uri_encode()])
	if err != OK:
		error_message.emit("Não foi possível entrar na sala %s." % room_code)


func _process(delta: float) -> void:
	if _reconnect_timer > 0.0:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0 and not _intentional_close:
			_connect()
	if _ws == null:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _join_sent:
				_join_sent = true
				var join := {"t": "join", "name": _name, "character": _character}
				if my_id != "":
					join["reconnect_id"] = my_id
				send(join)
			while _ws.get_available_packet_count() > 0:
				_handle_packet(_ws.get_packet().get_string_from_utf8())
		WebSocketPeer.STATE_CLOSED:
			var was_joined := _was_joined
			_ws = null
			if _intentional_close:
				return
			if was_joined and _reconnect_left > 0:
				_reconnect_left -= 1
				_reconnect_timer = 2.0
				error_message.emit("Conexão caiu — tentando reconectar à sala…")
			else:
				_was_joined = false
				disconnected.emit()
				error_message.emit("Você saiu da sala (conexão encerrada).")


func _handle_packet(text: String) -> void:
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return
	var msg: Dictionary = parsed
	match String(msg.get("t", "")):
		"welcome":
			my_id = String(msg.get("id", ""))
			is_host = bool(msg.get("host", false))
			room_code = String(msg.get("code", room_code))
			players = msg.get("players", [])
			started = bool(msg.get("started", false))
			phase = int(msg.get("phase", 0))
			_was_joined = true
			_reconnect_left = 5
			joined.emit(msg)
		"players":
			players = msg.get("players", [])
			started = bool(msg.get("started", started))
			phase = int(msg.get("phase", phase))
			for p: Dictionary in players:
				if String(p.get("id", "")) == my_id:
					is_host = bool(p.get("host", is_host))
			players_updated.emit(players, started, phase)
		"start":
			started = true
			phase = int(msg.get("phase", 0))
			game_started.emit(phase)
		"error":
			error_message.emit(String(msg.get("message", "Algo deu errado na sala.")))
		"pong":
			pass
		_:
			message_received.emit(msg)


func _on_create_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code not in [200, 201]:
		error_message.emit("Não foi possível criar a sala. Verifique a internet e tente de novo.")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary and String((parsed as Dictionary).get("code", "")) != "":
		var code := String((parsed as Dictionary)["code"])
		room_created.emit(code)
		join_room(code, _name, _character)
	else:
		error_message.emit("Não foi possível criar a sala. Tente de novo.")


## Código da sala no link (?sala=CODIGO), quando aberto pelo navegador.
static func room_code_from_url() -> String:
	if not OS.has_feature("web"):
		return ""
	var code := str(JavaScriptBridge.eval(
		"new URLSearchParams(window.location.search).get('sala') || ''"))
	return code.strip_edges().to_upper()
