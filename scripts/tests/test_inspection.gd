class_name TestInspection
extends RefCounted

func run_suite(asserts: TestAsserts, _failure_mode: bool = false) -> void:
	asserts.set_current_test("inspection_snapshot_contract")
	var provider: InspectionDataProvider = InspectionDataProvider.new()
	var a: InspectionSnapshot = InspectionDemo.creature(&"copy_a", true)
	var b: InspectionSnapshot = InspectionDemo.creature(&"copy_b", false)
	asserts.assert_true(a.is_valid(), "Buffed fixture validates resolved checkpoints")
	asserts.assert_true(provider.publish(a), "Publish independent snapshot")
	asserts.assert_true(provider.publish(b), "Duplicate definition separate instance")
	a.printed.attack = 99
	a.creature.attack.effective = 99
	asserts.assert_equal(provider.resolve(&"copy_a").printed.attack, 4, "Copy-in protects original printed data")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.attack.effective, 8, "Copy-in protects resolved values")
	var exposed: InspectionSnapshot = provider.resolve(&"copy_a")
	exposed.creature.statuses[0].name = "Changed"
	exposed.printed.title = "Changed"
	asserts.assert_equal(provider.resolve(&"copy_a").printed.title, "Arcane Knight", "Copy-out protects printed identity")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.statuses[0].name, "Martial Blessing", "Deep copy protects effects")
	asserts.assert_equal(provider.resolve(&"copy_b").creature.attack.effective, 4, "Distinct copies have separate resolved stats")
	exposed = provider.resolve(&"copy_a")
	asserts.assert_equal(exposed.printed.max_health, 5, "Printed maximum")
	asserts.assert_equal(exposed.creature.current_health, 3, "Live current Health")
	asserts.assert_equal(exposed.creature.wounds, 2, "Authoritative wounds")
	asserts.assert_equal(exposed.creature.armor.effective, 3, "Armor distinct")
	asserts.assert_equal(exposed.creature.shield.effective, 3, "Shield distinct")
	asserts.assert_equal(exposed.creature.attachments.size(), 2, "Both equipment slots occupied")
	asserts.assert_equal(exposed.creature.statuses.size(), 5, "Inspection exceeds three compact effects")
	asserts.assert_equal(exposed.creature.attack.modifiers[0].source_id, &"runic_blade_01", "Exact source instance")
	asserts.assert_equal(exposed.creature.attack.modifiers[1].duration.label(), "Expires at the end of the current turn.", "Normative clock label")
	asserts.assert_false(provider.publish(exposed), "Stale revision rejected")
	exposed.revision += 1
	exposed.creature.attack.modifiers[1].before = 9
	asserts.assert_false(provider.publish(exposed), "Inconsistent checkpoint chain rejected")
	exposed = provider.resolve(&"copy_a")
	exposed.revision += 1
	exposed.creature.current_health = 4
	exposed.creature.wounds = 1
	exposed.creature.statuses[0].duration.clock = InspectionSnapshot.Clock.NEXT_PERSONAL_TURN
	asserts.assert_true(provider.publish(exposed), "New authoritative snapshot refresh accepted")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.current_health, 4, "Health refresh visible")
	asserts.assert_equal(provider.resolve(&"copy_a").printed.attack, 4, "Refresh never overwrites printed Attack")
	exposed = provider.resolve(&"copy_a")
	exposed.revision += 1
	exposed.creature.attack.modifiers.append(InspectionDemo.modifier("Attack",&"synthetic_refresh",8,9,InspectionSnapshot.Clock.PERMANENT))
	exposed.creature.attack.effective = 9
	exposed.creature.maximum_health.modifiers.append(InspectionDemo.modifier("Maximum Health",&"synthetic_health",5,7,InspectionSnapshot.Clock.PERMANENT))
	exposed.creature.maximum_health.effective = 7
	exposed.creature.wounds = 3
	exposed.creature.armor.modifiers[0].after = 4
	exposed.creature.armor.modifiers[0].resolved_change = 3
	exposed.creature.armor.effective = 4
	exposed.creature.shield.modifiers[0].after = 2
	exposed.creature.shield.modifiers[0].resolved_change = 2
	exposed.creature.shield.effective = 2
	asserts.assert_true(provider.publish(exposed), "Attack, maximum Health, Armor and Shield refresh accepted")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.attack.effective,9,"Attack refresh")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.maximum_health.effective,7,"Maximum Health refresh")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.armor.effective,4,"Armor refresh")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.shield.effective,2,"Shield refresh")
	exposed = provider.resolve(&"copy_a")
	exposed.revision += 1
	var added: InspectionSnapshot.Status = exposed.creature.statuses[0].copy()
	added.status_id = &"added_status"
	added.duration.remaining_text = "Expires at the start of your next personal turn."
	exposed.creature.statuses.append(added)
	asserts.assert_true(provider.publish(exposed), "New status and authoritative duration accepted")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.statuses.size(),6,"Added status retained")
	exposed = provider.resolve(&"copy_a")
	exposed.revision += 1
	exposed.creature.statuses.remove_at(0)
	exposed.creature.attachments[0].card = null
	asserts.assert_true(provider.publish(exposed), "Status removal and equipment empty slot accepted")
	asserts.assert_equal(provider.resolve(&"copy_a").creature.statuses.size(), 5, "Remaining statuses preserved")
	asserts.assert_true(provider.resolve(&"copy_a").creature.attachments[0].card == null, "Explicit empty Weapon")
	for kind: CardPresentationModel.EquipmentKind in [CardPresentationModel.EquipmentKind.WEAPON, CardPresentationModel.EquipmentKind.PROTECTION]:
		var model: CardPresentationModel = InspectionDemo.equipment(kind)
		var item: InspectionSnapshot = InspectionDemo.card_snapshot(model,&"item")
		asserts.assert_true(item.is_valid(), "Equipment shared contract")
		asserts.assert_true(item.creature == null, "Equipment has no live creature fields")
		asserts.assert_true(provider.register_card(item), "Typed card detail registration")
		asserts.assert_equal(provider.card_snapshot(model,&"hand").details[0].heading,"Bearer","Registered contextual detail reuse")
	var spell: CardPresentationModel = CardPresentationModel.create_spell("Fireball",3,&"rare","Deal 4 damage.",null,"spell_fireball") as CardPresentationModel
	var spell_snapshot: InspectionSnapshot = InspectionDemo.card_snapshot(spell,&"fireball")
	asserts.assert_true(spell_snapshot.is_valid() and spell_snapshot.creature == null, "Spell has no creature fields")
	asserts.assert_equal(spell_snapshot.details[0].text,"1 Enemy Creature","Normative Spell target")
	var panel: InspectorPanel = InspectorPanel.new()
	asserts.assert_false(panel.visible, "Inspector initially closed")
	asserts.assert_true(panel.present(provider.resolve(&"copy_a")), "Shared inspector opens creature")
	asserts.assert_true(panel.card_view is CardView, "Original face uses approved CardView")
	asserts.assert_equal(panel.card_view.get_model().attack, 4, "Inspector face retains printed Attack")
	asserts.assert_true(panel.present(spell_snapshot), "Same panel accepts Spell")
	asserts.assert_equal(panel.card_view.content_overlay.type_label.text,"Spell","Spell category retained")
	var invalid: InspectionSnapshot = InspectionSnapshot.new()
	asserts.assert_false(panel.present(invalid), "Invalid panel update rejected")
	asserts.assert_equal(panel.card_view.get_model().title,"Fireball","Invalid update preserves displayed card")
	var unrenderable: InspectionSnapshot = spell_snapshot.copy()
	unrenderable.printed.title = "X".repeat(1000)
	asserts.assert_false(panel.present(unrenderable), "Unrenderable printed content rejected transactionally")
	asserts.assert_equal(panel.card_view.get_model().title,"Fireball","Rejected printed content preserves original face")
	panel.free()
	provider.erase(&"copy_a")
	asserts.assert_true(provider.resolve(&"copy_a") == null,"Subject removal invalidates lookup")
	for pointer: Vector2 in [Vector2.ZERO,Vector2(1920,0),Vector2(0,1080),Vector2(1920,1080)]:
		var position: Vector2 = TacticalTooltip.safe_position(pointer,Vector2(400,250),Vector2(1920,1080))
		asserts.assert_true(Rect2(Vector2.ZERO,Vector2(1920,1080)).encloses(Rect2(position,Vector2(400,250))),"Tooltip screen safe")

