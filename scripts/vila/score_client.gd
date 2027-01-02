class_name ScoreClient
extends Node
## Placar online (Worker animavillage-scores no Cloudflare) + compartilhar recorde.
## Tudo assíncrono e tolerante a falha: sem rede, o jogo segue com o placar local.

signal scores_loaded(rows: Array)
signal scores_failed(message: String)
signal score_submitted(ok: bool, rank: int)

const API_BASE := "https://animavillage-scores.animavillage.workers.dev"
const GAME_URL := "https://animavillage.softwareforge.com.br"

var _get_request: HTTPRequest
var _post_request: HTTPRequest


func _ready() -> void:
	_get_request = HTTPRequest.new()
	_get_request.timeout = 10.0
	add_child(_get_request)
	_get_request.request_completed.connect(_on_get_completed)
	_post_request = HTTPRequest.new()
	_post_request.timeout = 10.0
	add_child(_post_request)
	_post_request.request_completed.connect(_on_post_completed)


func fetch_scores(limit: int = 50) -> void:
	var err := _get_request.request("%s/scores?limit=%d" % [API_BASE, clampi(limit, 1, 50)])
	if err != OK:
		scores_failed.emit("Não foi possível buscar o placar online.")


func submit_score(payload: Dictionary) -> void:
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _post_request.request(API_BASE + "/scores", headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		score_submitted.emit(false, -1)


func _on_get_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		scores_failed.emit("Placar online indisponível agora.")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary or not (parsed as Dictionary).get("scores") is Array:
		scores_failed.emit("Placar online indisponível agora.")
		return
	scores_loaded.emit((parsed as Dictionary)["scores"])


func _on_post_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code not in [200, 201]:
		score_submitted.emit(false, -1)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	var rank := -1
	if parsed is Dictionary and (parsed as Dictionary).get("rank") is float:
		rank = int((parsed as Dictionary)["rank"])
	score_submitted.emit(true, rank)


static func share_text(score: int, level: int, character_name: String) -> String:
	return "Fiz %d pontos no Anima Village (nível %d, jogando com %s)! Junte as moedas, resgate os gatos, entregue as encomendas e fuja dos escorpiões: %s" % [
		score, level, character_name, GAME_URL]


## Compartilha o recorde: navigator.share no navegador, senão copia o texto
## e abre o WhatsApp com a mensagem pronta. Devolve o que foi feito (para o toast).
static func share_record(score: int, level: int, character_name: String) -> String:
	var text := share_text(score, level, character_name)
	if OS.has_feature("web"):
		var js := """
			(function() {
				var text = %s;
				if (navigator.share) {
					navigator.share({title: 'Anima Village', text: text, url: %s}).catch(function(){});
					return 'share';
				}
				if (navigator.clipboard && navigator.clipboard.writeText) {
					navigator.clipboard.writeText(text).catch(function(){});
				}
				window.open('https://wa.me/?text=' + encodeURIComponent(text), '_blank');
				return 'whatsapp';
			})()
		""" % [JSON.stringify(text), JSON.stringify(GAME_URL)]
		var outcome := str(JavaScriptBridge.eval(js))
		if outcome == "share":
			return "Abrindo o compartilhamento…"
		return "Recorde copiado e WhatsApp aberto!"
	DisplayServer.clipboard_set(text)
	OS.shell_open("https://wa.me/?text=" + text.uri_encode())
	return "Recorde copiado e WhatsApp aberto!"
