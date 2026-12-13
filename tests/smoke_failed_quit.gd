# Run outside GUT: a regression can quit the entire test runner.
# godot --headless --path . --script tests/smoke_failed_quit.gd
extends SceneTree


func _initialize() -> void:
	_check_quit.call_deferred()


func _check_quit() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := scene.instantiate() as MainController
	main.save_file_path = "user://quit_smoke_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	# Occupy the temporary file path with a directory so writes reliably fail.
	if DirAccess.make_dir_recursive_absolute(main.save_file_path + ".tmp") != OK:
		printerr("Could not prepare the save failure fixture.")
		quit(2)
		return
	root.add_child(main)
	main._save_manager.data["warmth"] = 941
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	if auto_accept_quit:
		printerr("The OS close request must wait for the save result.")
		quit(1)
		return
	await process_frame
	var dialog := main.get_node_or_null("SaveFailedDialog") as ConfirmationDialog
	if dialog == null or not dialog.visible:
		printerr("A failed save must stop quit and offer a retry.")
		quit(1)
		return

	dialog.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await process_frame
	if dialog.visible or main._save_manager.data["warmth"] != 941:
		printerr("Dismissing the prompt should keep the current game.")
		quit(1)
		return
	main._tray_bridge.trigger_action(TrayBridge.TrayAction.QUIT)
	await process_frame
	if not dialog.visible or not dialog.get_ok_button().has_focus():
		printerr("A subsequent tray quit should offer the safe retry again.")
		quit(1)
		return
	quit()
