class_name DeductionData
extends Resource

@export var id: String = ""
@export var required_evidence_ids: Array[String] = []
@export var title: String = ""
@export_multiline var theory_text: String = ""
@export_multiline var reasoning_summary: String = ""
@export var result_type: String = "canonical"
