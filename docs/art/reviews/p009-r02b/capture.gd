extends SceneTree

const OUT: String = "res://docs/art/reviews/p009-r02b/"
const SCREEN: PackedScene = preload("res://scenes/combat/combat_screen.tscn")
var checks: TestAsserts = TestAsserts.new()
var measurements: Array[Dictionary] = []

func _init() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	call_deferred("_run")

func _vp(dimensions: Vector2i) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.size = dimensions
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	return vp

func _image(vp: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

func _save(vp: SubViewport, filename: String) -> Image:
	var image: Image = await _image(vp)
	checks.assert_equal(image.save_png(OUT + filename + ".png"), OK, filename)
	return image

func _model(kind: CardPresentationModel.EquipmentKind, cost: int = 2, rarity: StringName = &"rare") -> CardPresentationModel:
	return CardPresentationModel.create_equipment("Runic Blade" if kind == CardPresentationModel.EquipmentKind.WEAPON else "Bastion Armor",
		cost, rarity, "Equipped creature gains +2 Attack." if kind == CardPresentationModel.EquipmentKind.WEAPON else "Equipped creature gains +2 Armor.",
		null, "", kind) as CardPresentationModel

func _run() -> void:
	var vp: SubViewport = _vp(Vector2i(1086, 1448))
	var card: CardView = CardView.new()
	vp.add_child(card)
	for kind: CardPresentationModel.EquipmentKind in [CardPresentationModel.EquipmentKind.WEAPON, CardPresentationModel.EquipmentKind.PROTECTION]:
		checks.assert_equal(card.apply_model(_model(kind)), OK, "Equipment applies")
		var accepted: CardContentOverlay.Content = card.content_overlay.accepted_content
		var oversized: CardContentOverlay.Content = CardContentOverlay.Content.new("Runic Blade", CardContentOverlay.Category.EQUIPMENT, "", "Long equipment rules. ".repeat(1000))
		checks.assert_equal(card.content_overlay.configure(oversized), ERR_PARAMETER_RANGE_ERROR, "Attached native rules overflow rejected")
		checks.assert_equal(card.content_overlay.accepted_content, accepted, "Rejected rules retain accepted display")
		card.frame_node.hide()
		card.aperture_node.hide()
		card.mana_overlay.hide()
		card.content_overlay.title_label.hide()
		card.content_overlay.rules_label.hide()
		await _save(vp, "glyph_" + _model(kind).equipment_label().to_lower())
	card.content_overlay.hide()
	card.frame_node.show()
	card.frame_node.material = null
	await _save(vp, "bare_frame")
	var mask: Texture2D = CardVisualVariant.EQUIPMENT_MASK
	checks.assert_equal(mask.get_image().save_png(OUT + "imported_mask.png"), OK, "Imported mask")
	for rarity: StringName in [&"common", &"uncommon", &"rare", &"epic", &"legendary"]:
		card.frame_node.material = RarityGemTreatment.create_material(rarity, true, mask)
		await _save(vp, "frame_" + String(rarity))
	vp.free()
	for dimensions: Vector2i in [Vector2i(1920,1080), Vector2i(1280,720)]:
		var suffix: String = "%dp" % dimensions.y
		vp = _vp(dimensions)
		var scale_factor: float = float(dimensions.y) / 1080.0
		for cost: int in [0,1,2,3,10]:
			card = CardView.new()
			vp.add_child(card)
			checks.assert_equal(card.apply_model(_model(CardPresentationModel.EquipmentKind.WEAPON, cost)), OK, "Mana applies")
			card.scale = Vector2.ONE * 540.0 / 1448.0 * scale_factor
			card.position = Vector2(700,250) * scale_factor
			await _save(vp, "mana_%d_%s" % [cost,suffix])
			card.free()
		for rarity: StringName in [&"common", &"uncommon", &"rare", &"epic", &"legendary"]:
			card = CardView.new()
			vp.add_child(card)
			card.apply_model(_model(CardPresentationModel.EquipmentKind.PROTECTION,3,rarity))
			card.scale = Vector2.ONE * 540.0 / 1448.0 * scale_factor
			card.position = Vector2(700,250) * scale_factor
			await _save(vp, "protection_%s_%s" % [rarity,suffix])
			card.free()
		vp.free()
		for scenario: String in ["equipment","mixed"]:
			vp = _vp(dimensions)
			vp.size_2d_override = Vector2i(1920,1080)
			vp.size_2d_override_stretch = true
			var screen: CombatScreen = SCREEN.instantiate() as CombatScreen
			vp.add_child(screen)
			for orb: LiquidResourceOrb in [screen.get_player_health_orb(),screen.get_player_mana_orb(),screen.get_opponent_health_orb(),screen.get_opponent_mana_orb()]:
				orb.set_animation_enabled(false)
			var fan: CombatPreviewCards = screen.get_node("CombatLayout/PlayerHandZone/Fan") as CombatPreviewCards
			fan.display_count = 10
			fan.set_preview_scenario(scenario)
			await _save(vp, scenario + "_hand_" + suffix)
			var indices: Array[int] = [2,5,8]
			if scenario == "equipment":
				indices.assign([0,1])
			for index: int in indices:
				fan.set_inspected_card(index)
				checks.assert_equal(fan.get_hover_state(), CombatPreviewCards.HoverState.INSPECTING, "Shared inspection")
				card = fan.get_child(index) as CardView
				var title: String = card.get_model().title
				await _save(vp, "%s_inspect_%d_%s" % [scenario,index,suffix])
				checks.assert_equal(card.z_index, 100, "Raised z order")
				var center: Vector2 = card.get_global_transform() * Vector2(543,500)
				checks.assert_equal(fan.pick_card_at_global(center), index, "Raised picking")
				measurements.append({"scenario":scenario,"resolution":suffix,"title":title,"kind":card.content_overlay.type_label.text,
					"category_font":card.content_overlay.active_type_size,"rules_font":card.content_overlay.rules_font_size})
			vp.free()
	var file: FileAccess = FileAccess.open(OUT + "gpu.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":checks.passed_count,"failed":checks.failed_count,"gpu":RenderingServer.get_video_adapter_name(),"measurements":measurements},"  "))
	print("EQUIPMENT_GPU %d passed %d failed" % [checks.passed_count,checks.failed_count])
	quit(0 if checks.failed_count==0 else 1)
