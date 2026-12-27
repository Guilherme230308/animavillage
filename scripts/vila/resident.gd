class_name Resident
extends Walker
## Morador passeando: anda pelos passeios com destinos aleatórios.
## Não causa dano, não coleta itens e não bloqueia tiros (é só cenário vivo).
## Quando o jogador chega perto, mostra um balão com uma frase aleatória.

const PHRASES := [
	"Você viu um escorpião por aqui? Eu vi dois!",
	"Hoje o elevador está de bom humor, milagre!",
	"O síndico passou aqui agorinha...",
	"Alguém deixou moedas espalhadas de novo?",
	"A piscina está uma delícia hoje!",
	"Domingo tem churrasco na churrasqueira, viu?",
	"Cuidado com os ralos quando chover!",
	"Meu cachorro adora passear por aqui.",
	"Ouvi dizer que tem moeda escondida no Térreo.",
	"Que dia bonito para caminhar no condomínio!",
	"Você também está caçando escorpiões?",
	"A portaria ligou: chegou encomenda pra você!",
	"Não corre no passeio molhado, hein?",
	"O jardim está mais bonito a cada dia.",
	"Quem deixou a bola na garagem de novo?",
	"À noite a lanterna ajuda muito, viu?",
	"Trouxe o guarda-chuva? O céu está fechando...",
	"A academia do prédio vive cheia de manhã.",
	"Meu neto adora brincar aqui no Térreo.",
	"Você conhece a escada oeste? Leva pras ruas.",
	"Escorpião bom é escorpião molhado!",
	"A reunião do condomínio foi longa ontem...",
	"Se achar minha chave, me avisa!",
	"Hoje tem feira na rua de trás!",
]
const SPEAK_RADIUS := 110.0
const FAR_RADIUS := 160.0
const BUBBLE_SECONDS := 3.4
const COOLDOWN_SECONDS := 25.0
const MAX_BUBBLE_W := 150.0

var finder: PathFinder
var _path := PackedVector2Array()
var _path_i := 0
var _wait := 0.0
var _stuck := 0.0
var _bubble: SpeechBubble
var _bubble_left := 0.0
var _bubble_age := 0.0
var _cooldown := 0.0
var _was_near := false
var _last_phrase := -1
var _talk_pause := 0.0


func _ready() -> void:
	super._ready()
	_wait = randf_range(0.0, 2.0)
	_build_bubble()


func _build_bubble() -> void:
	_bubble = SpeechBubble.new()
	add_child(_bubble)


static func pick_phrase(last: int) -> int:
	if PHRASES.size() <= 1:
		return 0
	var idx := randi() % PHRASES.size()
	while idx == last:
		idx = randi() % PHRASES.size()
	return idx


func bubble_visible() -> bool:
	return _bubble != null and _bubble.visible


func bubble_text() -> String:
	return _bubble.text() if _bubble != null else ""


## Mostra o balão agora (quem chama decide proximidade/cooldown/limite na tela).
func speak() -> String:
	_last_phrase = pick_phrase(_last_phrase)
	var text: String = PHRASES[_last_phrase]
	_bubble.show_text(text, BUBBLE_SECONDS)
	_bubble_left = BUBBLE_SECONDS
	_bubble_age = 0.0
	_talk_pause = 1.4
	return text


## Timers do balão e do cooldown; devolve true se começou a falar neste passo.
func update_bubble(delta: float, player_pos: Vector2, can_speak: bool) -> bool:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _bubble_left > 0.0:
		_bubble_left -= delta
		_bubble_age += delta
		if _bubble_left <= 0.0:
			_bubble.hide_now()
			_cooldown = COOLDOWN_SECONDS
	var dist := position.distance_to(player_pos)
	if dist > FAR_RADIUS:
		_was_near = false
	if can_speak and not _was_near and _cooldown <= 0.0 and _bubble_left <= 0.0 and dist <= SPEAK_RADIUS:
		_was_near = true
		speak()
		return true
	if dist <= SPEAK_RADIUS:
		_was_near = true
	return false


func tick(delta: float) -> void:
	if walk_map == null or finder == null:
		return
	if _talk_pause > 0.0:
		_talk_pause -= delta
		step(Vector2.ZERO, false, delta)
		return
	if _wait > 0.0:
		_wait -= delta
		step(Vector2.ZERO, false, delta)
		return
	if _path_i >= _path.size():
		_pick_destination()
		if _path_i >= _path.size():
			_wait = randf_range(1.0, 3.0)
			step(Vector2.ZERO, false, delta)
			return
	var target := _path[_path_i]
	if position.distance_to(target) < 4.0:
		_path_i += 1
		if _path_i >= _path.size():
			_wait = randf_range(1.5, 4.0)
			step(Vector2.ZERO, false, delta)
			return
		target = _path[_path_i]
	# Passo mais lento que o do jogador: passeio, não corrida.
	var moved := step((target - position).normalized(), false, delta * 0.55)
	_stuck = _stuck + delta if moved.length() < 0.1 else 0.0
	if _stuck > 0.8:
		_stuck = 0.0
		_path = PackedVector2Array()
		_path_i = 0
		_wait = randf_range(0.5, 1.5)


func _pick_destination() -> void:
	_path = PackedVector2Array()
	_path_i = 0
	if not finder.is_ready():
		return
	for attempt in 24:
		var cand := position + Vector2(randf_range(-520.0, 520.0), randf_range(-520.0, 520.0))
		if cand.distance_to(position) < 90.0:
			continue
		if not walk_map.is_footprint_walkable(cand, FOOT_HALF):
			continue
		var path := finder.find(position, cand)
		if path.size() >= 2:
			_path = path
			_path_i = 1
			return
