extends Node

signal evidence_discovered(evidence: EvidenceData)
signal all_evidence_collected()
signal case_log_toggled(is_open: bool)

static var instance = null

# Registry of all primary evidence definitions
var evidence_registry: Array[EvidenceData] = []
var _registry_by_id: Dictionary = {}

# Set of collected evidence
var collected_ids: Dictionary = {} # id (String) -> bool
var collected_order: Array[EvidenceData] = []

var is_complete: bool = false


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


func register_evidence(data: EvidenceData) -> void:
	if not data or data.id.is_empty():
		return
	if not _registry_by_id.has(data.id):
		evidence_registry.append(data)
		_registry_by_id[data.id] = data


func discover_evidence(id: String) -> bool:
	if not _registry_by_id.has(id):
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


func reset_state() -> void:
	collected_ids.clear()
	collected_order.clear()
	is_complete = false
