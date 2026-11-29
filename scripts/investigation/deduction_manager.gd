extends Node

const DeductionData = preload("res://scripts/investigation/deduction_data.gd")

signal deduction_solved(deduction: DeductionData)
signal all_deductions_solved()
signal master_theory_confirmed(title: String, summary: String)
signal master_deduction_completed()
signal board_toggled(is_open: bool)
signal wrong_theory_accepted(pair: Array, cost_id: String, cost_text: String)

static var instance = null

const MASTER_THEORY_TITLE: String = "THE ROBBERY WAS PREPARED FROM INSIDE THE RESERVE"
const MASTER_THEORY_SUMMARY: String = "1. The 11-second blackout was an engineered window, not an electrical failure.\n2. The vault alarm sensors were bypassed without triggering.\n3. A long-term routine was rehearsed nightly at exactly 2:17 AM.\n4. The perpetrator operated inside the Reserve using a deceased person's identity.\n5. The established routine was broken specifically on the night of the breach."

# Wrong-theory consequences (GDD v0.2 §5). Keys are sorted evidence ids
# joined with "|". A matched pair is still a tentative theory — it is
# accepted and played out, but it now costs something in the world.
# Gameplay effect hooks (e.g. guard_manager) connect to
# wrong_theory_accepted; see data/design/evidence_board_rules.md.
const WRONG_THEORY_COSTS: Dictionary = {
	"cleaner_absent|vault_alarm_missing": {
		"cost_id": "guard_detained",
		"cost_text": "Rana detains the night guard on Aarav's theory. The service level loses its one friendly warning — stealth gets harder, not failed.",
	},
}

# Registry of canonical deductions
var deductions_registry: Array[DeductionData] = []
var _deductions_by_id: Dictionary = {}

# Solved deduction state
var solved_deductions: Dictionary = {} # id (String) -> bool
var solved_connections: Array = [] # Array of sorted pairs [id_a, id_b]
var tentative_connections: Array = [] # Array of sorted pairs [id_a, id_b]

var master_theory_unlocked: bool = false
var master_theory_complete: bool = false
var master_signal_fired: bool = false


func _init() -> void:
	instance = self


func _ready() -> void:
	instance = self
	_init_registry()


func _init_registry() -> void:
	deductions_registry.clear()
	_deductions_by_id.clear()
	
	var paths: Array[String] = [
		"res://data/deductions/the_blackout_was_deliberate.tres",
		"res://data/deductions/the_217_pattern_was_preparation.tres",
		"res://data/deductions/the_cleaner_was_a_false_identity.tres"
	]
	
	for path in paths:
		if ResourceLoader.exists(path):
			var res = load(path) as DeductionData
			if res and not res.id.is_empty():
				deductions_registry.append(res)
				_deductions_by_id[res.id] = res


func _make_pair_key(id1: String, id2: String) -> Array[String]:
	var arr: Array[String] = [id1, id2]
	arr.sort()
	return arr


func is_pair_equal(pair1: Array, pair2: Array) -> bool:
	if pair1.size() != 2 or pair2.size() != 2:
		return false
	var p1: Array = [pair1[0], pair1[1]]
	var p2: Array = [pair2[0], pair2[1]]
	p1.sort()
	p2.sort()
	return p1[0] == p2[0] and p1[1] == p2[1]


func is_connection_solved(id1: String, id2: String) -> bool:
	var pair: Array[String] = _make_pair_key(id1, id2)
	for p in solved_connections:
		if is_pair_equal(p, pair):
			return true
	return false


func evaluate_connection(id1: String, id2: String) -> Dictionary:
	if id1 == id2 or id1.is_empty() or id2.is_empty():
		return {
			"status": "invalid",
			"message": "Cannot connect a clue to itself."
		}

	var pair: Array[String] = _make_pair_key(id1, id2)

	# 1. Check if already solved
	if is_connection_solved(id1, id2):
		return {
			"status": "already_solved",
			"message": "This investigative link is already established."
		}

	# 2. Check canonical deductions
	for deduction in deductions_registry:
		var req: Array = deduction.required_evidence_ids
		if req.size() == 2 and is_pair_equal(req, pair):
			solved_deductions[deduction.id] = true
			solved_connections.append(pair)
			deduction_solved.emit(deduction)
			
			if solved_deductions.size() >= deductions_registry.size() and not master_theory_unlocked:
				master_theory_unlocked = true
				all_deductions_solved.emit()

			return {
				"status": "canonical_solved",
				"deduction": deduction,
				"title": deduction.title,
				"message": deduction.theory_text
			}

	# 3. Non-canonical / tentative connection (never say WRONG or INCORRECT)
	var reasoning: String = _generate_tentative_reasoning(id1, id2)
	var already_tentative: bool = false
	for p in tentative_connections:
		if is_pair_equal(p, pair):
			already_tentative = true
			break
	if not already_tentative:
		tentative_connections.append(pair)

	var cost: Dictionary = _lookup_wrong_theory_cost(pair)
	if not cost.is_empty():
		wrong_theory_accepted.emit(pair, str(cost.get("cost_id", "")), str(cost.get("cost_text", "")))
		return {
			"status": "tentative",
			"message": reasoning,
			"cost_id": str(cost.get("cost_id", "")),
			"cost_text": str(cost.get("cost_text", "")),
		}

	return {
		"status": "tentative",
		"message": reasoning
	}


func _generate_tentative_reasoning(id1: String, id2: String) -> String:
	var pair: Array[String] = _make_pair_key(id1, id2)
	var a: String = pair[0]
	var b: String = pair[1]

	# Context-specific reasoning interpretations
	if a == "blackout_11_seconds" and b == "cleaner_pattern":
		return "Both events converge at 2:17 AM, but the correlation alone doesn't prove who engineered the outage."
	elif a == "blackout_11_seconds" and b == "cleaner_absent":
		return "The timing aligns with the robbery window, but without knowing the cleaner's routine, this remains circumstantial."
	elif a == "blackout_11_seconds" and b == "dead_identity":
		return "A false identity inside the facility is alarming, but it doesn't explain the electrical shutdown directly."
	elif a == "cleaner_absent" and b == "dead_identity":
		return "The absence and the dead credentials point to the same phantom operative, but I need to examine their operational pattern first."
	elif a == "cleaner_absent" and b == "vault_alarm_missing":
		return "The silent alarm and the missing cleaner both suggest foul play, but they occurred in different security sectors."
	elif a == "cleaner_pattern" and b == "vault_alarm_missing":
		return "Corridor B and the Vault wing are separate security zones. I need a closer link to understand how the patrol relates to the alarm."
	elif a == "dead_identity" and b == "vault_alarm_missing":
		return "Having dead credentials doesn't automatically grant vault bypass privileges without technical manipulation."

	return "There's an intriguing connection here, but I don't have enough corroborating evidence to form a concrete theory."


func _lookup_wrong_theory_cost(pair: Array) -> Dictionary:
	var key: String = "|".join(pair)
	if WRONG_THEORY_COSTS.has(key):
		return WRONG_THEORY_COSTS[key]
	return {}


func get_wrong_theory_costs() -> Dictionary:
	return WRONG_THEORY_COSTS.duplicate()


func can_form_master_theory() -> bool:
	return master_theory_unlocked and not master_theory_complete


func form_master_theory() -> bool:
	if not master_theory_unlocked:
		return false
	if master_theory_complete:
		return false

	master_theory_complete = true
	master_theory_confirmed.emit(MASTER_THEORY_TITLE, MASTER_THEORY_SUMMARY)

	if not master_signal_fired:
		master_signal_fired = true
		master_deduction_completed.emit()

	return true


func get_solved_count() -> int:
	return solved_deductions.size()


func get_total_deductions_count() -> int:
	return deductions_registry.size()


func is_deduction_solved(id: String) -> bool:
	return solved_deductions.has(id)


func get_all_deductions() -> Array[DeductionData]:
	return deductions_registry.duplicate()


func get_solved_deductions() -> Array[DeductionData]:
	var result: Array[DeductionData] = []
	for d in deductions_registry:
		if solved_deductions.has(d.id):
			result.append(d)
	return result


func is_master_theory_complete() -> bool:
	return master_theory_complete


func reset_state() -> void:
	solved_deductions.clear()
	solved_connections.clear()
	tentative_connections.clear()
	master_theory_unlocked = false
	master_theory_complete = false
	master_signal_fired = false
