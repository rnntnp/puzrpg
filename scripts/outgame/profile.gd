extends RefCounted

signal changed

const Catalog = preload("res://scripts/outgame/catalog.gd")

var _state: Dictionary = {}
var _gold_balance: Callable
var _save_transaction: Callable


func initialize(saved: Dictionary, gold_balance: Callable, save_transaction: Callable) -> void:
	_gold_balance = gold_balance
	_save_transaction = save_transaction
	_state = saved.duplicate(true)
	for key in ["heroes", "gear", "equipped", "read_mail", "claimed_mail", "daily"]:
		if not _state.get(key) is Dictionary:
			_state[key] = {}
	for id in Catalog.HEROES:
		if Catalog.HEROES[id].get("starter", false) and hero_level(id) == 0:
			_state.heroes[id] = 1
	for id in Catalog.GEAR:
		if Catalog.GEAR[id].get("starter", false):
			_state.gear[id] = true
	if not owns_hero(selected_hero()):
		for id in Catalog.HEROES:
			if owns_hero(id):
				_state["selected"] = id
				break
	_state["essence"] = maxi(0, int(_state.get("essence", 0)))
	if int(_state.get("patrol_at", 0)) <= 0:
		_state["patrol_at"] = _now()
	_roll_day(_state)


func snapshot() -> Dictionary:
	return _state.duplicate(true)


# The session installs a transaction only after both the wallet and the profile are on disk.
func install_snapshot(next: Dictionary) -> void:
	_state = next


func selected_hero() -> String:
	return str(_state.get("selected", ""))


func hero_level(id: String) -> int:
	if not Catalog.HEROES.has(id):
		return 0
	return clampi(int(_state.heroes.get(id, 0)), 0, Catalog.MAX_HERO_LEVEL)


func owns_hero(id: String) -> bool:
	return hero_level(id) > 0


func owns_gear(id: String) -> bool:
	return Catalog.GEAR.has(id) and _state.gear.get(id, false)


func equipped_gear(slot: String) -> String:
	var id := str(_state.equipped.get(slot, ""))
	if owns_gear(id) and str(Catalog.GEAR[id].slot) == slot:
		return id
	return ""


func essence() -> int:
	return int(_state.essence)


func hero_bonus(id: String, at_level: int) -> Dictionary:
	if at_level <= 0 or not Catalog.HEROES.has(id):
		return {"hp": 0, "attack": 0}
	var hero: Dictionary = Catalog.HEROES[id]
	var levels_gained := mini(at_level, Catalog.MAX_HERO_LEVEL) - 1
	return {
		"hp": int(hero.get("hp", 0)) + levels_gained * int(hero.get("hp_per_level", 0)),
		"attack": int(hero.get("attack", 0)) + levels_gained * int(hero.get("attack_per_level", 0))
	}


func loadout_bonus() -> Dictionary:
	var id := selected_hero()
	var bonus := hero_bonus(id, hero_level(id))
	for slot in Catalog.SLOTS:
		var gear_id := equipped_gear(slot)
		if not gear_id.is_empty():
			var item: Dictionary = Catalog.GEAR[gear_id]
			bonus.hp += int(item.get("hp", 0))
			bonus.attack += int(item.get("attack", 0))
	return bonus


func select_hero(id: String) -> bool:
	if not owns_hero(id):
		return false
	if selected_hero() == id:
		return true
	var next := _next_state()
	next.selected = id
	return _commit(next)


func upgrade_cost(id: String) -> Dictionary:
	var level := hero_level(id)
	if level == 0 or level >= Catalog.MAX_HERO_LEVEL:
		return {}
	return Catalog.upgrade_cost(level)


func can_upgrade(id: String) -> bool:
	var cost := upgrade_cost(id)
	return not cost.is_empty() and _can_afford(cost)


func upgrade_hero(id: String) -> bool:
	if not can_upgrade(id):
		return false
	var cost := upgrade_cost(id)
	var next := _next_state()
	next.heroes[id] = hero_level(id) + 1
	next.essence -= int(cost.get("essence", 0))
	_record_event(next, "upgrade")
	return _commit(next, -int(cost.get("gold", 0)))


func equip_gear(id: String) -> bool:
	if not owns_gear(id):
		return false
	var slot := str(Catalog.GEAR[id].slot)
	if not Catalog.SLOTS.has(slot):
		return false
	if equipped_gear(slot) == id:
		return true
	var next := _next_state()
	next.equipped[slot] = id
	return _commit(next)


func unequip_gear(slot: String) -> bool:
	if not Catalog.SLOTS.has(slot):
		return false
	if equipped_gear(slot).is_empty():
		return true
	var next := _next_state()
	next.equipped.erase(slot)
	return _commit(next)


func offer_remaining(id: String) -> int:
	if not Catalog.OFFERS.has(id):
		return 0
	var offer: Dictionary = Catalog.OFFERS[id]
	var reward: Dictionary = offer.reward
	if owns_hero(str(reward.get("hero", ""))) or owns_gear(str(reward.get("gear", ""))):
		return 0
	var limit := int(offer.get("daily_limit", 0))
	if limit <= 0:
		return -1
	var purchases: Dictionary = _today().get("purchases", {})
	return maxi(0, limit - int(purchases.get(id, 0)))


func can_purchase(id: String) -> bool:
	if offer_remaining(id) == 0:
		return false
	var offer: Dictionary = Catalog.OFFERS[id]
	return _can_afford(offer.cost) and _valid_reward(offer.reward)


func purchase(id: String) -> bool:
	if not can_purchase(id):
		return false
	var offer: Dictionary = Catalog.OFFERS[id]
	var cost: Dictionary = offer.cost
	var reward: Dictionary = offer.reward
	var next := _next_state()
	var purchases: Dictionary = next.daily.purchases
	purchases[id] = int(purchases.get(id, 0)) + 1
	next.essence -= int(cost.get("essence", 0))
	_record_event(next, "purchase")
	var gold := _add_reward(next, reward) - int(cost.get("gold", 0))
	return _commit(next, gold)


func mail_read(id: String) -> bool:
	return bool(_state.read_mail.get(id, false)) or mail_claimed(id)


func mail_claimed(id: String) -> bool:
	return bool(_state.claimed_mail.get(id, false))


func read_mail(id: String) -> bool:
	if not Catalog.MAIL.has(id):
		return false
	if mail_read(id):
		return true
	var next := _next_state()
	next.read_mail[id] = true
	return _commit(next)


func claim_mail(id: String) -> bool:
	if not Catalog.MAIL.has(id) or mail_claimed(id):
		return false
	var reward: Dictionary = Catalog.MAIL[id].reward
	if not _valid_reward(reward):
		return false
	var next := _next_state()
	next.read_mail[id] = true
	next.claimed_mail[id] = true
	var gold := _add_reward(next, reward)
	return _commit(next, gold)


func day_key() -> String:
	var local_date := Time.get_date_string_from_system(false)
	# Keep today's claims when a device clock moves backwards.
	var last_date := str(_state.daily.get("date", ""))
	return last_date if last_date > local_date else local_date


func mission_progress(id: String) -> int:
	if not Catalog.MISSIONS.has(id):
		return 0
	var mission: Dictionary = Catalog.MISSIONS[id]
	var events: Dictionary = _today().get("events", {})
	return clampi(int(events.get(mission.event, 0)), 0, int(mission.target))


func mission_claimed(id: String) -> bool:
	var claims: Dictionary = _today().get("claims", {})
	return bool(claims.get(id, false))


func claim_mission(id: String) -> bool:
	if not Catalog.MISSIONS.has(id) or mission_claimed(id):
		return false
	var mission: Dictionary = Catalog.MISSIONS[id]
	if mission_progress(id) < int(mission.target) or not _valid_reward(mission.reward):
		return false
	var next := _next_state()
	next.daily.claims[id] = true
	var gold := _add_reward(next, mission.reward)
	return _commit(next, gold)


func patrol_reward() -> Dictionary:
	return _patrol_at(_now())


func claim_patrol() -> bool:
	var now := _now()
	var reward := _patrol_at(now)
	if int(reward.ticks) == 0:
		return false
	var next := _next_state()
	if reward.ticks == reward.max_ticks:
		next.patrol_at = now
	else:
		# Carry an incomplete interval into the next patrol.
		next.patrol_at = int(_state.patrol_at) + int(reward.ticks) * Catalog.PATROL_INTERVAL_SECONDS
	next.essence += int(reward.essence)
	_record_event(next, "patrol")
	return _commit(next, int(reward.gold))


func record_battle(won: bool, gold: int) -> bool:
	var next := _next_state()
	_record_event(next, "battles")
	if won:
		_record_event(next, "wins")
	return _commit(next, maxi(gold, 0) if won else 0)


func _patrol_at(now: int) -> Dictionary:
	var elapsed := maxi(0, now - int(_state.patrol_at))
	var interval: int = Catalog.PATROL_INTERVAL_SECONDS
	@warning_ignore("integer_division")
	var ticks := mini(elapsed / interval, Catalog.PATROL_MAX_TICKS)
	return {
		"gold": ticks * Catalog.PATROL_GOLD_PER_TICK,
		"essence": ticks * Catalog.PATROL_ESSENCE_PER_TICK,
		"ticks": ticks,
		"max_ticks": Catalog.PATROL_MAX_TICKS,
		"seconds_to_next": 0 if ticks == Catalog.PATROL_MAX_TICKS else interval - elapsed % interval,
		"interval_seconds": interval
	}


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _today() -> Dictionary:
	if _state.daily.get("date", "") == day_key():
		return _state.daily
	return {}


func _roll_day(next: Dictionary) -> void:
	if next.daily.get("date", "") != day_key():
		next.daily = {"date": day_key()}
	for key in ["purchases", "events", "claims"]:
		if not next.daily.get(key) is Dictionary:
			next.daily[key] = {}


func _next_state() -> Dictionary:
	var next := snapshot()
	_roll_day(next)
	return next


func _record_event(next: Dictionary, event: String) -> void:
	var events: Dictionary = next.daily.events
	events[event] = int(events.get(event, 0)) + 1


func _can_afford(cost: Dictionary) -> bool:
	var gold := int(cost.get("gold", 0))
	var required_essence := int(cost.get("essence", 0))
	return gold >= 0 and required_essence >= 0 and int(_gold_balance.call()) >= gold and essence() >= required_essence


func _valid_reward(reward: Dictionary) -> bool:
	return (
		int(reward.get("gold", 0)) >= 0 and int(reward.get("essence", 0)) >= 0
		and (not reward.has("gear") or Catalog.GEAR.has(reward.gear))
		and (not reward.has("hero") or Catalog.HEROES.has(reward.hero))
	)


# Item grants, balances and the original claim marker go into one save.
func _add_reward(next: Dictionary, reward: Dictionary) -> int:
	next.essence += int(reward.get("essence", 0))
	if reward.has("gear"):
		next.gear[reward.gear] = true
	if reward.has("hero"):
		next.heroes[reward.hero] = maxi(1, int(next.heroes.get(reward.hero, 0)))
	return int(reward.get("gold", 0))


func _commit(next: Dictionary, gold_delta := 0) -> bool:
	return bool(_save_transaction.call(next, gold_delta))
