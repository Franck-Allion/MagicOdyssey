extends SceneTree
const OUT: String = "res://build/p010-r01/gpu/"
const SCREEN: PackedScene = preload("res://scenes/combat/combat_screen.tscn")
var checks: TestAsserts = TestAsserts.new()
var measurements: Array[Dictionary] = []

func _init() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	call_deferred("_run")

func _settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func _save(vp: SubViewport, filename: String) -> Image:
	await _settle()
	var image: Image = vp.get_texture().get_image()
	checks.assert_equal(image.save_png(OUT+filename+".png"),OK,filename)
	return image

func _click(vp: SubViewport, point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	vp.push_input(motion,true)
	await process_frame
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = true
	vp.push_input(event,true)
	event.pressed = false
	vp.push_input(event,true)
	await process_frame

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for dimensions: Vector2i in [Vector2i(1920,1080),Vector2i(1280,720)]:
		var suffix: String = "%dp" % dimensions.y
		var vp: SubViewport = SubViewport.new()
		vp.size = dimensions
		vp.size_2d_override = Vector2i(1920,1080)
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var screen: CombatScreen = SCREEN.instantiate() as CombatScreen
		vp.add_child(screen)
		var controller: InspectionController = screen.inspection
		for orb: LiquidResourceOrb in [screen.get_player_health_orb(),screen.get_player_mana_orb(),screen.get_opponent_health_orb(),screen.get_opponent_mana_orb()]:
			orb.set_animation_enabled(false)
		await _save(vp,"closed_default_"+suffix)
		var baseline_fan: CombatPreviewCards = screen.get_node("CombatLayout/PlayerHandZone/Fan") as CombatPreviewCards
		baseline_fan.display_count = 10
		baseline_fan.set_preview_scenario("mixed")
		await _save(vp,"closed_mixed_hand_"+suffix)
		InspectionDemo.populate(screen)
		await _save(vp,"closed_full_board_"+suffix)
		await _check_hand_tooltip_priority(vp, screen, baseline_fan)
		await _click(vp,Vector2(741,282))
		checks.assert_true(controller.panel.visible,"Token click opens inspector")
		checks.assert_equal(controller.selected_id,&"inspection_01","Slot instance maps to buffed creature")
		await _save(vp,"buffed_creature_"+suffix)
		var panel: InspectorPanel = controller.panel
		checks.assert_equal(panel.card_view.get_model().attack,4,"Printed Attack remains 4")
		checks.assert_equal(controller.provider.resolve(controller.selected_id).creature.attack.effective,8,"Resolved Attack is 8")
		checks.assert_true(Rect2(Vector2.ZERO,Vector2(1920,1080)).encloses(panel.get_global_rect()),"Inspector contained")
		var original: PackedByteArray = await _printed_pixels(panel.card_view, "printed_source_before_" + suffix)
		InspectionDemo.refresh(controller,screen)
		await _save(vp,"duration_feedback_"+suffix)
		checks.assert_equal(panel.duration_feedback_count,1,"Duration change pulse")
		checks.assert_equal(await _printed_pixels(panel.card_view, "printed_source_after_" + suffix),original,"Printed face GPU unchanged after live refresh")
		await create_timer(0.35).timeout
		_scroll_to(panel, "Armor")
		await _save(vp,"defense_and_equipment_"+suffix)
		_scroll_to(panel, "Creature equipment")
		await _save(vp,"equipment_audit_"+suffix)
		_scroll_to(panel, "Active effects")
		checks.assert_equal(controller.provider.resolve(controller.selected_id).creature.statuses.size(), 5, "Full status audit retains five effects")
		await _save(vp,"statuses_"+suffix)
		panel.scroll.scroll_vertical = 10000
		await _save(vp,"long_content_scrolled_"+suffix)
		checks.assert_true(panel.scroll.scroll_vertical > 0,"Long audit scrolls")
		var selected_before: BattlefieldSlot = screen.get_selected_slot()
		await _click(vp,Vector2(1000,418))
		checks.assert_equal(screen.get_selected_slot(),selected_before,"Inspector click blocks underlying slot")
		controller.close()
		await _settle()
		# The hand is unchanged and right-click exposes the same shared inspector.
		var fan: CombatPreviewCards = screen.get_node("CombatLayout/PlayerHandZone/Fan") as CombatPreviewCards
		for index: int in [1,2,5]:
			fan.set_inspected_card(index)
			var card: CardView = fan.get_child(index) as CardView
			var point: Vector2 = card.get_global_transform()*Vector2(543,400)
			await _click(vp,point,MOUSE_BUTTON_RIGHT)
			checks.assert_true(panel.visible,"Raised hand right-click opens inspector")
			checks.assert_equal(panel.card_view.get_model().title,card.get_model().title,"Hand subject preserved")
			var tag: String = ["spell","weapon","protection"][[1,2,5].find(index)]
			panel.scroll.scroll_vertical = 0
			await _save(vp,tag+"_inspector_"+suffix)
			checks.assert_true(controller.provider.resolve(controller.selected_id).creature == null,"Noncreature has no live stats")
			controller.close()
		fan.set_inspected_card(-1,0)
		controller.open(&"inspection_01")
		var attachment: InspectionSnapshot.Attachment = controller.provider.resolve(controller.selected_id).creature.attachments[0]
		controller.call("_inspect_attachment",attachment.source_id,attachment.card)
		checks.assert_true(panel.back_button.visible,"Nested attachment can return")
		await _save(vp,"attached_weapon_"+suffix)
		panel.back_button.pressed.emit()
		checks.assert_equal(controller.selected_id,&"inspection_01","Returns to original creature")
		attachment = controller.provider.resolve(controller.selected_id).creature.attachments[1]
		controller.call("_inspect_attachment",attachment.source_id,attachment.card)
		await _save(vp,"attached_protection_"+suffix)
		panel.back_button.pressed.emit()
		controller.provider.erase(&"inspection_01")
		checks.assert_false(panel.visible,"Provider removal clears stale inspector")
		controller.open(&"inspection_00")
		var first_slot: Vector3i = screen.get_slots()[0].get_slot_identity()
		screen.remove_creature_token(first_slot)
		await _settle()
		checks.assert_false(panel.visible,"Actual token removal closes inspector")
		for corner: Vector2 in [Vector2(8,8),Vector2(1912,8),Vector2(8,1072),Vector2(1912,1072)]:
			controller.set_process(false)
			controller.tooltip.present(InspectionDemo.creature(&"tooltip",true).tooltip_text(),corner,controller.size)
			await _save(vp,"tooltip_%d_%d_%s" % [int(corner.x),int(corner.y),suffix])
			checks.assert_true(Rect2(Vector2.ZERO,controller.size).encloses(controller.tooltip.get_rect()),"Tooltip corner containment")
			measurements.append({"resolution":suffix,"tooltip_position":controller.tooltip.position,"tooltip_size":controller.tooltip.size})
		controller.tooltip.hide()
		await _save(vp,"closed_after_"+suffix)
		vp.free()
	var file: FileAccess = FileAccess.open(OUT+"gpu.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":checks.passed_count,"failed":checks.failed_count,"measurements":measurements},"  ")+"\n")
	print("P010_GPU %d passed %d failed" % [checks.passed_count,checks.failed_count])
	quit(0 if checks.failed_count==0 else 1)

func _move(vp: SubViewport, point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	vp.push_input(motion, true)
	await _settle()

func _check_hand_tooltip_priority(vp: SubViewport, screen: CombatScreen, fan: CombatPreviewCards) -> void:
	var controller: InspectionController = screen.inspection
	var slot_point: Vector2 = Vector2(921,582)
	await _move(vp, Vector2(741,582))
	checks.assert_true(controller.tooltip.visible and not controller.hovered_id.is_empty(), "Uncovered Creature shows tactical tooltip")
	checks.assert_false(controller._tooltip_duration.is_empty(), "Creature hover tracks duration")
	await _move(vp, Vector2(904,880))
	checks.assert_equal(fan.get_hovered_index(), 4, "Pointer still raises a hand card")
	checks.assert_false(controller.tooltip.visible, "Hand hover hides tactical tooltip")
	checks.assert_equal(controller.hovered_id, &"", "Hand hover clears tooltip subject")
	checks.assert_equal(controller._tooltip_duration, "", "Hand hover clears tooltip duration")
	fan.set_inspected_card(4)
	await _move(vp, slot_point)
	checks.assert_equal(fan.pick_card_at_global(slot_point), 4, "Raised card covers the Creature test point")
	# A queued slot hover must not expose the Creature through the raised card.
	screen.slot_hovered.emit(BattlefieldSlot.Camp.PLAYER, 3, BattlefieldSlot.Row.ATTACK)
	await _settle()
	checks.assert_false(controller.tooltip.visible, "Raised card suppresses underlying Creature tooltip")
	var selected_before: BattlefieldSlot = screen.get_selected_slot()
	await _click(vp, slot_point)
	checks.assert_equal(screen.get_selected_slot(), selected_before, "Raised card blocks battlefield click")
	await _click(vp, slot_point, MOUSE_BUTTON_RIGHT)
	checks.assert_equal(controller.selected_id, &"hand_4", "Raised card retains right-click inspection")
	controller.close()
	await _move(vp, Vector2(960,500))
	fan.set_inspected_card(-1, 0)
	await _move(vp, slot_point)
	checks.assert_true(controller.tooltip.visible, "Creature tooltip returns when uncovered")
	checks.assert_equal(controller.hovered_id, &"inspection_14", "Uncovered Creature owns the tooltip")
	await _move(vp, Vector2(960,500))

func _scroll_to(panel: InspectorPanel, heading: String) -> void:
	for child: Node in panel.rows.get_children():
		if child is Label and (child as Label).text.begins_with(heading):
			panel.scroll.scroll_vertical = int((child as Label).position.y)
			return

func _printed_pixels(card: CardView, filename: String) -> PackedByteArray:
	# Capture the approved renderer in a separate native-source viewport.
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1086,1448)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view: CardView = CardView.new()
	vp.add_child(view)
	view.apply_model(card.get_model().snapshot())
	await _settle()
	var image: Image = vp.get_texture().get_image()
	checks.assert_equal(image.save_png(OUT + filename + ".png"), OK, filename)
	var data: PackedByteArray = image.get_data()
	vp.free()
	return data

