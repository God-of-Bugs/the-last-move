## BlackLedgerTerminal — Server Wing Black Ledger Objective Anchor
## Provides tangible interaction at BlackLedgerCoreMarker and ends the
## MVP with the END OF PROTOTYPE title card (audit §8.5, Patch 4).
extends Interactable

const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

var _inspected: bool = false
var _card_shown: bool = false
var _player: Node = null
var _narrative_ui: CanvasLayer = null


func _ready() -> void:
	super._ready()
	prompt_text = "Inspect Black Ledger Core"
	_resolve_references()


func _resolve_references() -> void:
	# This node lives under BlackLedgerCore, not under the scene root,
	# so resolve through the current scene (same pattern zero_first_contact
	# uses) instead of get_parent().
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene:
		_player = scene.get_node_or_null("Player")
		_narrative_ui = scene.get_node_or_null("UI/NarrativeMessage") as CanvasLayer
	if not _player:
		_player = get_tree().get_first_node_in_group("player")
	if not _narrative_ui:
		_narrative_ui = get_tree().root.find_child("NarrativeMessage", true, false) as CanvasLayer


func interact(by: Node) -> void:
	# The card fires exactly once: re-inspecting the core must not
	# replay the ending.
	if _inspected:
		return
	if by is Node3D and (by as Node3D).global_position.distance_to(global_position) > 3.2:
		return

	_inspected = true
	prompt_text = ""
	interacted.emit(by)

	# The interactor is the player (player.gd calls interact(self));
	# prefer it over the _ready() lookup for the control freeze.
	if by and by.has_method("set_player_control_enabled"):
		_player = by

	# Freeze the player while the ending plays, like the control-room
	# terminal does. Control returns in _on_prototype_card_finished().
	if _player and _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var dbox = get_tree().root.find_child("DialogueBox", true, false) if is_inside_tree() and get_tree().root else null
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"AARAV",
			"Black Ledger partition located — hardware encryption active. Decryption & extraction continue in Phase 2.",
			Color(0.35, 0.75, 0.95),
			4.2
		)

	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("BLACK LEDGER CORE LOCATED // DECRYPTION MODULE PENDING (PHASE 2)")

	# Let Aarav's line finish (4.2s) before the card takes the screen.
	# Timer pattern mirrors control_room_terminal.gd.
	var card_timer := get_tree().create_timer(4.5)
	card_timer.timeout.connect(_show_prototype_card)


func _show_prototype_card() -> void:
	if not is_inside_tree() or _card_shown:
		return
	_card_shown = true
	if _narrative_ui and _narrative_ui.has_method("display_prototype_complete"):
		_narrative_ui.display_prototype_complete(_on_prototype_card_finished)
	else:
		# NarrativeMessage missing (or Patch 1's card not applied):
		# still finish cleanly — objective + control restore — instead
		# of leaving the player frozen.
		_on_prototype_card_finished()


func _on_prototype_card_finished() -> void:
	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("PROTOTYPE COMPLETE // THANK YOU FOR PLAYING")
	# Patch 5: the card is no longer the end — show the end screen
	# (Restart Chapter 1 / Quit to Menu) instead of handing control
	# back immediately. Control stays frozen and the mouse stays
	# visible until the player picks R or Q on that screen.
	if _narrative_ui and _narrative_ui.has_method("display_prototype_end_options"):
		_narrative_ui.display_prototype_end_options()
		return
	# Fallback (older NarrativeMessage without the end screen):
	# restore control exactly as Patch 4 did.
	if _player and _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
