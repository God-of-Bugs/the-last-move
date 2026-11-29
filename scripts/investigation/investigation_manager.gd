extends Node

signal evidence_discovered(evidence: EvidenceData)
signal all_evidence_collected()
signal case_log_toggled(is_open: bool)
signal optional_evidence_discovered(evidence: EvidenceData)

static var instance = null

# Registry of all primary evidence definitions
var evidence_registry: Array[EvidenceData] = []
var _registry_by_id: Dictionary = {}

# Set of collected evidence
var collected_ids: Dictionary = {} # id (String) -> bool
var collected_order: Array[EvidenceData] = []

var is_complete: bool = false

# Optional evidence (GDD v0.2 §4 + §10): found, but never required for the
# 5-clue master theory. Feeds the Checkmate ending via DecisionTracker.
var optional_registry: Array[EvidenceData] = []
var _optional_by_id: Dictionary = {}
var optional_collected_ids: Dictionary = {} # id (String) -> bool
var optional_collected_order: Array[EvidenceData] = []


func _init() -> void:
	instance = self


func _ready() -> void:
	instance = self
	_init_registry()


func _init_registry() -> void:
	var paths := [
		"res://data/evidence/blackout_11_seconds.tres",
		"res://data/evidence/vault_alarm_missing.tres",
		"res://data/evidence/cleaner_pattern.tres",
		"res://data/evidence/cleaner_absent.tres",
		"res://data/evidence/dead_identity.tres"
	]
	for path in paths:
		if ResourceLoader.exists(path):
			var res = load(path) as EvidenceData
			if res:
				register_evidence(res)

	var optional_paths := [
		"res://data/evidence/archive_0714_reference.tres"
	]
	for path in optional_paths:
		if ResourceLoader.exists(path):
			var res = load(path) as EvidenceData
			if res:
				register_optional_evidence(res)


func register_optional_evidence(data: EvidenceData) -> void:
	if not data or data.id.is_empty():
		return
	if not _optional_by_id.has(data.id):
		optional_registry.append(data)
		_optional_by_id[data.id] = data


func register_evidence(data: EvidenceData) -> void:
	if not data or data.id.is_empty():
		return
	if not _registry_by_id.has(data.id):
		evidence_registry.append(data)
		_registry_by_id[data.id] = data


func discover_evidence(id: String) -> bool:
	if not _registry_by_id.has(id):
		if _optional_by_id.has(id):
			return _discover_optional(id)
		return false
	if collected_ids.has(id):
		return false # Already collected, prevent duplicate
	
	collected_ids[id] = true
	var data: EvidenceData = _registry_by_id[id]
	collected_order.append(data)
	evidence_discovered.emit(data)
	
	if collected_ids.size() == evidence_registry.size() and not is_complete:
		is_complete = true
		all_evidence_collected.emit()
		
	return true


func _discover_optional(id: String) -> bool:
	if optional_collected_ids.has(id):
		return false # Already collected, prevent duplicate
	optional_collected_ids[id] = true
	var data: EvidenceData = _optional_by_id[id]
	optional_collected_order.append(data)
	optional_evidence_discovered.emit(data)
	return true


func is_discovered(id: String) -> bool:
	return collected_ids.has(id)


func get_total_count() -> int:
	return evidence_registry.size()


func get_collected_count() -> int:
	return collected_ids.size()


func get_evidence_data(id: String) -> EvidenceData:
	return _registry_by_id.get(id, null)


func get_all_evidence() -> Array[EvidenceData]:
	return evidence_registry.duplicate()


func get_collected_evidence() -> Array[EvidenceData]:
	return collected_order.duplicate()


func is_investigation_complete() -> bool:
	return is_complete


func get_optional_total_count() -> int:
	return optional_registry.size()


func get_optional_collected_count() -> int:
	return optional_collected_ids.size()


func is_optional_discovered(id: String) -> bool:
	return optional_collected_ids.has(id)


func get_collected_optional_evidence() -> Array[EvidenceData]:
	return optional_collected_order.duplicate()


func reset_state() -> void:
	collected_ids.clear()
	collected_order.clear()
	is_complete = false
	optional_collected_ids.clear()
	optional_collected_order.clear()
