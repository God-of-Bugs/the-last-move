## DecisionTracker — Law / Truth tendency + ending unlocks (GDD v0.2 §10, PROPOSED)
## Pure logic, no scene dependencies. NOT yet wired as an autoload.
## To wire it (Mayank's call, one line in project.godot [autoload]):
##   DecisionTracker="*res://scripts/narrative/decision_tracker.gd"
## Then record choices from interrogation / deduction / finale code.
## Endings are unlocked, never selected from a menu: an ending that was
## never earned simply does not exist as Aarav's move at the rooftop.
extends Node

signal ending_unlocked(ending_id: String)
signal tendency_changed(law_score: int, truth_score: int)

## "High" optional-evidence completion (GDD v0.2 §10): at least this fraction
## of all registered optional evidence must be found for CHECKMATE.
const OPTIONAL_EVIDENCE_THRESHOLD: float = 0.75

const ENDING_LAW: String = "law"
const ENDING_TRUTH: String = "truth"
const ENDING_CHECKMATE: String = "checkmate"

var law_score: int = 0
var truth_score: int = 0
var optional_evidence_found: int = 0
var optional_evidence_total: int = 0
var ledger_preserved: bool = false
var hidden_copies_made: bool = false
var ghost_lead_safe: bool = false

var _unlocked: Dictionary = {}


func record_law_choice() -> void:
	law_score += 1
	tendency_changed.emit(law_score, truth_score)
	_refresh_unlocks()


func record_truth_choice() -> void:
	truth_score += 1
	tendency_changed.emit(law_score, truth_score)
	_refresh_unlocks()


func set_optional_evidence_counts(found: int, total: int) -> void:
	optional_evidence_found = found
	optional_evidence_total = total
	_refresh_unlocks()


func note_optional_evidence_found() -> void:
	optional_evidence_found += 1
	_refresh_unlocks()


func set_ledger_preserved(value: bool) -> void:
	ledger_preserved = value
	_refresh_unlocks()


func set_hidden_copies_made(value: bool) -> void:
	hidden_copies_made = value
	_refresh_unlocks()


func set_ghost_lead_safe(value: bool) -> void:
	ghost_lead_safe = value
	_refresh_unlocks()


func optional_completion() -> float:
	if optional_evidence_total <= 0:
		return 0.0
	return float(optional_evidence_found) / float(optional_evidence_total)


func is_ending_available(ending_id: String) -> bool:
	match ending_id:
		ENDING_LAW:
			# LAW is always available if Aarav follows procedure at the finale.
			return true
		ENDING_TRUTH:
			# TRUTH needs the Ledger / upload key preserved through Ch. 7-8.
			return ledger_preserved
		ENDING_CHECKMATE:
			# CHECKMATE needs high optional-evidence completion AND hidden
			# copies in Ch. 7 AND Ghost's 0714 lead kept safe.
			return (
				optional_completion() >= OPTIONAL_EVIDENCE_THRESHOLD
				and hidden_copies_made
				and ghost_lead_safe
			)
	return false


func ending_options() -> Array[String]:
	var options: Array[String] = []
	for ending_id in [ENDING_LAW, ENDING_TRUTH, ENDING_CHECKMATE]:
		if is_ending_available(ending_id):
			options.append(ending_id)
	return options


func get_summary() -> Dictionary:
	return {
		"law_score": law_score,
		"truth_score": truth_score,
		"optional_evidence": "%d / %d" % [optional_evidence_found, optional_evidence_total],
		"optional_completion": optional_completion(),
		"ledger_preserved": ledger_preserved,
		"hidden_copies_made": hidden_copies_made,
		"ghost_lead_safe": ghost_lead_safe,
		"available_endings": ending_options(),
	}


func reset_state() -> void:
	law_score = 0
	truth_score = 0
	optional_evidence_found = 0
	optional_evidence_total = 0
	ledger_preserved = false
	hidden_copies_made = false
	ghost_lead_safe = false
	_unlocked.clear()


func _refresh_unlocks() -> void:
	for ending_id in [ENDING_LAW, ENDING_TRUTH, ENDING_CHECKMATE]:
		if is_ending_available(ending_id) and not _unlocked.has(ending_id):
			_unlocked[ending_id] = true
			ending_unlocked.emit(ending_id)
