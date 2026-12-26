extends RefCounted

const MAX_HP := 4
const OBSERVE := {"id": "observe", "label": "Stai și observă", "description": "Așteaptă să se liniștească ursul."}
const GATHER := {"id": "gather", "label": "Adună sălățile", "description": "Ia sălățile cât încă doarme."}
const GUARD := {"id": "guard", "label": "Ține garda", "description": "Ferește-te de năvală și rămâi aproape de gard."}
const THROW_HIDE := {"id": "throw_hide", "label": "Aruncă pielea de urs", "description": "Abate-i atenția de la tine pentru o tură."}
const ESCAPE := {"id": "escape", "label": "Fugi cu sălățile", "description": "Treci de gard când ai drumul liber."}
const RETRY := {"id": "retry", "label": "Reia confruntarea", "description": "Reîncepe din clipa când ursul încă doarme."}

const PAGES := {
	"approach": {
		"art": "gradina",
		"phase": "Apropierea",
		"enemy_intent": "Ursul doarme, dar se foiește lângă rădăcini.",
		"hint": "Poți aștepta să se liniștească. Dacă te strecori acum, pierzi 1 punct de rezistență.",
		"actions": [OBSERVE, GATHER],
	},
	"gathering": {
		"art": "gradina",
		"phase": "Somn adânc",
		"enemy_intent": "Ursul s-a liniștit. Poți ajunge la sălăți.",
		"hint": "Ține pielea la îndemână. Ursul se poate trezi când te ridici.",
		"actions": [GATHER],
	},
	"charge": {
		"art": "urs-trezit",
		"phase": "Năvala ursului",
		"enemy_intent": "Ursul se repede. Năvala te poate costa 2 puncte de rezistență.",
		"hint": "Garda te ferește de lovitură și îți lasă timp să folosești pielea.",
		"actions": [GUARD, THROW_HIDE, ESCAPE],
	},
	"opening": {
		"art": "urs-gard",
		"phase": "O clipă de răgaz",
		"enemy_intent": "Ursul se întoarce spre tine și se pregătește să pornească din nou.",
		"hint": "Acum îi poți arunca pielea fără să pierzi rezistență.",
		"actions": [THROW_HIDE, ESCAPE],
	},
	"stagger": {
		"art": "urs-piele",
		"phase": "Distragere. O tură",
		"enemy_intent": "Ursul se oprește lângă piele. Drumul către gard e liber.",
		"hint": "Alege fuga înainte să se întoarcă.",
		"actions": [ESCAPE],
	},
	"failed": {
		"art": "urs-trezit",
		"phase": "Ai rămas fără suflu",
		"enemy_intent": "Ursul îți taie calea.",
		"hint": "La reluare începi de la marginea grădinii cu toată rezistența.",
		"actions": [RETRY],
	},
}

var _phase := "approach"
var _hp := MAX_HP
var _turn := 1
var _has_lettuce := false


func view() -> Dictionary:
	var page: Dictionary = PAGES.get(_phase, {})
	if page.is_empty():
		return {}
	var state := page.duplicate(true)
	state.merge({
		"phase_id": _phase,
		"title": "Ursul din Grădină",
		"hp": _hp,
		"max_hp": MAX_HP,
		"objective": "Treci de gard cu sălățile." if _has_lettuce else "Adună sălățile cât ursul doarme.",
		"awake": _has_lettuce,
		"failed": _phase == "failed",
		"stagger": 1 if _phase == "stagger" else 0,
		"turn": _turn,
	})
	return state


func play(index: int) -> Dictionary:
	var page: Dictionary = PAGES.get(_phase, {})
	var options: Array = page.get("actions", [])
	if index < 0 or index >= options.size():
		return {}

	var feedback: String
	var tone := "good"
	_turn += 1
	match options[index].id:
		"observe":
			_phase = "gathering"
			feedback = "Aștepți lângă gard. Ursul se așază mai adânc în culcuș."
		"gather":
			var hurried := _phase == "approach"
			_has_lettuce = true
			_phase = "charge"
			feedback = "Strângi sălățile. Când te ridici, ursul deschide ochii."
			if hurried:
				_damage(1)
				tone = "retry"
				feedback = "Treci în grabă prin mărăcini și pierzi 1 punct de rezistență. Iei sălățile, iar ursul se trezește."
		"guard":
			_phase = "opening"
			feedback = "Te lipești de gard și ursul trece pe lângă tine. Ai un răgaz cât se întoarce."
		"throw_hide":
			var under_charge := _phase == "charge"
			_phase = "stagger"
			feedback = "Pielea cade între straturi. Ursul coboară botul."
			if under_charge:
				_damage(2)
				tone = "retry"
				feedback = "Năvala te costă 2 puncte de rezistență. Pielea îi atrage atenția dacă mai ai suflu să fugi."
		"escape":
			if _phase == "stagger":
				_phase = "escaped"
				feedback = "Treci de gard cu sălățile cât ursul cercetează pielea."
			else:
				var cost := 2 if _phase == "charge" else 1
				_phase = "charge"
				_damage(cost)
				tone = "retry"
				feedback = "Ursul îți taie calea înainte să ajungi la gard. Pierzi %d puncte de rezistență." % cost
		"retry":
			_phase = "approach"
			_hp = MAX_HP
			_turn = 1
			_has_lettuce = false
			feedback = ""

	if _phase == "failed":
		feedback += " Ai rămas fără suflu. Poți relua confruntarea."
	return {"feedback": feedback, "tone": tone, "escaped": _phase == "escaped"}


func _damage(amount: int) -> void:
	_hp = maxi(_hp - amount, 0)
	if _hp == 0:
		_phase = "failed"


func to_save() -> Dictionary:
	return {"phase":_phase, "hp":_hp, "turn":_turn, "lettuce":_has_lettuce}


func from_save(data: Dictionary) -> bool:
	var phase: Variant = data.get("phase")
	var hp: Variant = data.get("hp")
	var turn: Variant = data.get("turn")
	var lettuce: Variant = data.get("lettuce")
	if not phase is String or not PAGES.has(phase) or not lettuce is bool:
		return false
	if not (hp is int or hp is float) or not (turn is int or turn is float):
		return false
	if hp < 0 or hp > MAX_HP or floorf(hp) != hp or turn < 1 or turn > 10000 or floorf(turn) != turn:
		return false
	if (phase == "failed") != (hp == 0) or (phase not in ["approach","gathering"]) != lettuce:
		return false
	_phase = phase
	_hp = int(hp)
	_turn = int(turn)
	_has_lettuce = lettuce
	return true
