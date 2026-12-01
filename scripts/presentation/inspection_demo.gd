class_name InspectionDemo
extends RefCounted
## Explicit presentation fixtures, never a catalogue or combat simulation.
const ART: Texture2D = preload("res://assets/_source/lot1/cards/illustrations/mo_illustration_arcane_knight_test_v01.png")

static func attribute(name: String, printed: int, effective: int) -> InspectionSnapshot.Attribute:
	var value: InspectionSnapshot.Attribute = InspectionSnapshot.Attribute.new()
	value.name = name
	value.printed = printed
	value.effective = effective
	return value

static func modifier(name: String, source: StringName, before: int, after: int, clock: InspectionSnapshot.Clock) -> InspectionSnapshot.Modifier:
	var value: InspectionSnapshot.Modifier = InspectionSnapshot.Modifier.new()
	value.modifier_id = StringName(String(source) + "_modifier")
	value.attribute = name
	value.source_id = source
	value.source_name = String(source).replace("_", " ").capitalize()
	value.before = before
	value.after = after
	value.resolved_change = after-before
	value.duration.clock = clock
	return value

static func creature(instance_id: StringName, buffed: bool = false) -> InspectionSnapshot:
	var snapshot: InspectionSnapshot = InspectionSnapshot.new()
	snapshot.instance_id = instance_id
	snapshot.battlefield_subject = true
	snapshot.printed = CardPresentationModel.create_creature("Arcane Knight", 4, &"rare",4,5,"Human","Whenever this creature attacks, gain 1 Shield.",1,0,ART,"preview_arcane_knight") as CardPresentationModel
	var live: InspectionSnapshot.Creature = InspectionSnapshot.Creature.new()
	live.attack = attribute("Attack",4,8 if buffed else 4)
	live.maximum_health = attribute("Maximum Health",5,5)
	live.current_health = 3 if buffed else 5
	live.wounds = 2 if buffed else 0
	live.armor = attribute("Armor",1,3 if buffed else 1)
	live.shield = attribute("Shield",0,3 if buffed else 0)
	if buffed:
		live.attack.modifiers.append(modifier("Attack",&"runic_blade_01",4,6,InspectionSnapshot.Clock.EQUIPPED))
		live.attack.modifiers.append(modifier("Attack",&"martial_blessing_01",6,8,InspectionSnapshot.Clock.TURN_END))
		live.armor.modifiers.append(modifier("Armor",&"bastion_armor_01",1,3,InspectionSnapshot.Clock.EQUIPPED))
		live.shield.modifiers.append(modifier("Shield",&"arcane_barrier_01",0,3,InspectionSnapshot.Clock.PERMANENT))
		for kind: CardPresentationModel.EquipmentKind in [CardPresentationModel.EquipmentKind.WEAPON,CardPresentationModel.EquipmentKind.PROTECTION]:
			var attachment: InspectionSnapshot.Attachment = InspectionSnapshot.Attachment.new()
			attachment.kind = kind
			attachment.card = equipment(kind)
			attachment.source_id = &"runic_blade_01" if kind == CardPresentationModel.EquipmentKind.WEAPON else &"bastion_armor_01"
			live.attachments.append(attachment)
		for index: int in range(5):
			var status: InspectionSnapshot.Status = InspectionSnapshot.Status.new()
			status.status_id = StringName("synthetic_%d" % index)
			status.name = ["Martial Blessing","Arcane Barrier","Synthetic duration fixture","Synthetic persistent fixture","Synthetic long effect"][index]
			status.explanation = ["Attack +2.","Shield granted by Arcane Barrier.","Duration label stress sample.","Permanent status display sample.","Long inspection content. ".repeat(12)][index]
			status.source_id = StringName("preview_source_%d" % index)
			status.source_name = "Presentation fixture"
			if index == 0:
				status.source_id = &"martial_blessing_01"
				status.source_name = "Martial Blessing"
			elif index == 1:
				status.source_id = &"arcane_barrier_01"
				status.source_name = "Arcane Barrier"
			status.duration.clock = [InspectionSnapshot.Clock.TURN_END,InspectionSnapshot.Clock.PERMANENT,InspectionSnapshot.Clock.NEXT_PERSONAL_TURN,InspectionSnapshot.Clock.PERMANENT,InspectionSnapshot.Clock.CONSUMED][index]
			live.statuses.append(status)
	snapshot.creature = live
	snapshot.details.append(InspectionSnapshot.Detail.new("Preview data","Synthetic resolved creature state for inspection review. The original printed card is supplied independently."))
	return snapshot

static func equipment(kind: CardPresentationModel.EquipmentKind) -> CardPresentationModel:
	var weapon: bool = kind == CardPresentationModel.EquipmentKind.WEAPON
	return CardPresentationModel.create_equipment("Runic Blade" if weapon else "Bastion Armor",2 if weapon else 3,&"rare" if weapon else &"uncommon",
		"Equipped creature gains +2 Attack." if weapon else "Equipped creature gains +2 Armor.",ART,"equip_runic_blade" if weapon else "equip_bastion_armor",kind) as CardPresentationModel

static func card_snapshot(model: CardPresentationModel, instance_id: StringName) -> InspectionSnapshot:
	var snapshot: InspectionSnapshot = InspectionSnapshot.new()
	snapshot.instance_id = instance_id
	snapshot.printed = model.snapshot()
	if model.category == CardContentOverlay.Category.EQUIPMENT:
		snapshot.details.append(InspectionSnapshot.Detail.new("Bearer","Eligible creature with the matching Weapon or Protection slot. Dragons have no equipment slots. Replacing an item discards the previous item."))
		snapshot.details.append(InspectionSnapshot.Detail.new("Modifier", "+2 Attack" if model.equipment_kind == CardPresentationModel.EquipmentKind.WEAPON else "+2 Armor"))
		snapshot.details.append(InspectionSnapshot.Detail.new("Persistence","Lasts until unequipped."))
	elif model.category == CardContentOverlay.Category.SPELL:
		var target: String = "1 Enemy Creature"
		var effect: String = "Deal 4 damage."
		match model.card_id:
			"spell_fireball":
				pass
			"spell_heal":
				target = "1 Allied Creature"
				effect = "Restore 3 Health, capped at maximum Health."
			"spell_barrier":
				target = "1 Allied Creature"
				effect = "Grant 3 Shield. Permanent reserve, depleted when consumed."
			"spell_blessing":
				target = "1 Allied Creature"
				effect = "+2 Attack. Expires at the end of the current turn."
			_:
				return snapshot
		snapshot.details.append(InspectionSnapshot.Detail.new("Target",target))
		snapshot.details.append(InspectionSnapshot.Detail.new("Effect",effect))
	return snapshot

static func populate(screen: CombatScreen, scenario: String = "full") -> void:
	screen.clear_creature_tokens()
	var controller: InspectionController = screen.inspection
	var slots: Array[BattlefieldSlot] = screen.get_slots()
	for index: int in range(slots.size()):
		var snapshot: InspectionSnapshot = creature(StringName("inspection_%02d" % index),index % 2 == 1 or index == 6)
		var token: CreatureTokenViewModel = CreatureTokenViewModel.new()
		token.instance_id = snapshot.instance_id
		token.portrait = ART
		token.effective_attack = snapshot.creature.attack.effective
		token.current_health = snapshot.creature.current_health
		token.maximum_health = snapshot.creature.maximum_health.effective
		token.armor = snapshot.creature.armor.effective
		token.shield = snapshot.creature.shield.effective
		token.weapon_attached = not snapshot.creature.attachments.is_empty()
		token.protection_attached = not snapshot.creature.attachments.is_empty()
		for status: InspectionSnapshot.Status in snapshot.creature.statuses:
			var token_status: CreatureStatusViewModel = CreatureStatusViewModel.new()
			token_status.status_id = status.status_id
			token_status.diagnostic_label = "S"
			token.statuses.append(token_status)
		screen.add_creature_token(slots[index].get_slot_identity(),token)
		controller.bind_slot(slots[index].get_slot_identity(),snapshot)
	var fan: CombatPreviewCards = screen.get_node("CombatLayout/PlayerHandZone/Fan") as CombatPreviewCards
	fan.display_count = 10
	fan.set_preview_scenario("mixed")
	var models: Array = fan.call("_get_scenario_models")
	for model: CardPresentationModel in models:
		if not model.card_id.is_empty():
			controller.provider.register_card(card_snapshot(model,StringName(model.card_id)))
	controller.panel.preview_updates_enabled = true
	controller.panel.scroll.get_v_scroll_bar().value_changed.connect(func(value: float) -> void: print("INSPECTOR_SCROLL ", int(value)))
	controller.panel.scroll.get_v_scroll_bar().value_changed.connect(func(_value: float) -> void:
		await controller.get_tree().process_frame
		await RenderingServer.frame_post_draw
		for source: StringName in controller.panel.attachment_buttons:
			var button: Button = controller.panel.attachment_buttons[source]
			var point: Vector2 = button.get_global_rect().get_center()
			if controller.panel.scroll.get_global_rect().has_point(point):
				print("INSPECTOR_ATTACHMENT ", source, " ", int(point.x), " ", int(point.y))
	)
	controller.panel.refresh_button.pressed.connect(func() -> void: refresh(controller, screen))
	if scenario == "buffed":
		controller.open(&"inspection_01")
	elif scenario == "creature":
		controller.open(&"inspection_00")

static func refresh(controller: InspectionController, screen: CombatScreen) -> void:
	var snapshot: InspectionSnapshot = controller.provider.resolve(controller.selected_id)
	if snapshot == null or snapshot.creature == null:
		return
	snapshot.revision += 1
	snapshot.creature.current_health = 4 if snapshot.creature.current_health == 3 else 3
	snapshot.creature.wounds = snapshot.creature.maximum_health.effective-snapshot.creature.current_health
	for stat: InspectionSnapshot.Attribute in [snapshot.creature.attack, snapshot.creature.armor, snapshot.creature.shield]:
		var synthetic_id: StringName = StringName("synthetic_refresh_" + stat.name)
		if not stat.modifiers.is_empty() and stat.modifiers[-1].source_id == synthetic_id:
			stat.effective = stat.modifiers[-1].before
			stat.modifiers.pop_back()
		else:
			stat.modifiers.append(modifier(stat.name, synthetic_id, stat.effective, stat.effective + 1, InspectionSnapshot.Clock.PERMANENT))
			stat.effective += 1
	if not snapshot.creature.statuses.is_empty():
		var duration: InspectionSnapshot.Duration = snapshot.creature.statuses[0].duration
		duration.clock = InspectionSnapshot.Clock.NEXT_PERSONAL_TURN if duration.clock == InspectionSnapshot.Clock.TURN_END else InspectionSnapshot.Clock.TURN_END
		for entry: InspectionSnapshot.Modifier in snapshot.creature.attack.modifiers:
			if entry.source_id == snapshot.creature.statuses[0].source_id:
				entry.duration.clock = duration.clock
	controller.provider.publish(snapshot)
	for slot: BattlefieldSlot in screen.get_slots():
		var token: CreatureToken = screen.get_creature_token(slot.get_slot_identity())
		if token != null and token.get_view_model().instance_id == snapshot.instance_id:
			var live: CreatureTokenViewModel = token.get_view_model()
			live.current_health = snapshot.creature.current_health
			live.effective_attack = snapshot.creature.attack.effective
			live.armor = snapshot.creature.armor.effective
			live.shield = snapshot.creature.shield.effective
			token.apply_view_model(live)

