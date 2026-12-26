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
	for key in ["heroes", "gear", "equipped", "read_mail", "claimed_mail", "daily", "exploration", "evolution", "once", "patrol_bonus"]:
		if not _state.get(key) is Dictionary:
			_state[key] = {}
	for id in Catalog.HEROES:
		if Catalog.HEROES[id].get("starter", false) and hero_level(id) == 0:
			_state.heroes[id] = 1
	for id: String in Catalog.GEAR:
		# Older saves tracked only ownership. Migrate each owned item to one base copy.
		var saved_stock: Variant = _state.gear.get(id, false)
		var stock := {}
		if saved_stock is Dictionary:
			for tier in range(1, Catalog.GEAR_TIERS.size() + 1):
				var count: Variant = saved_stock.get(tier, 0)
				if count is int and count > 0:
					stock[tier] = count
		elif saved_stock is bool and saved_stock:
			stock[1] = 1
		if stock.is_empty() and Catalog.GEAR[id].get("starter", false):
			stock[1] = 1
		if stock.is_empty():
			_state.gear.erase(id)
		else:
			_state.gear[id] = stock
	if saved.is_empty():
		_state.equipped.hand = "field_wand"
	if not owns_hero(selected_hero()):
		for id in Catalog.HEROES:
			if owns_hero(id):
				_state["selected"] = id
				break
	_state["essence"] = maxi(0, int(_state.get("essence", 0)))
	if int(_state.get("patrol_at", 0)) <= 0:
		_state["patrol_at"] = _now()
	if not _state.has("legacy_clears"):
		_state.legacy_clears = []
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
	return Catalog.GEAR.has(id) and _state.gear.has(id)


func gear_count(id: String, tier: int) -> int:
	if not owns_gear(id):
		return 0
	return int(_state.gear[id].get(tier, 0))


func gear_tier(id: String) -> int:
	for tier in range(Catalog.GEAR_TIERS.size(), 0, -1):
		if gear_count(id, tier) > 0:
			return tier
	return 0


func can_fuse_gear(id: String, tier: int) -> bool:
	return tier >= 1 and tier < Catalog.GEAR_TIERS.size() and gear_count(id, tier) >= Catalog.GEAR_FUSION_COPIES


func fuse_gear(id: String, tier: int) -> bool:
	if not can_fuse_gear(id, tier):
		return false
	var next := _next_state()
	var stock: Dictionary = next.gear[id]
	stock[tier] -= Catalog.GEAR_FUSION_COPIES
	if stock[tier] == 0:
		stock.erase(tier)
	stock[tier + 1] = int(stock.get(tier + 1, 0)) + 1
	return _commit(next)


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
	bonus.opening_charge = 0
	for key: String in Catalog.EVOLUTION:
		if has_evolution(key):
			var node: Dictionary = Catalog.EVOLUTION[key]
			bonus[node.stat] += int(node.amount)
	for slot in Catalog.SLOTS:
		var gear_id := equipped_gear(slot)
		if not gear_id.is_empty():
			var stats := Catalog.gear_stats(gear_id, gear_tier(gear_id))
			bonus.hp += int(stats.hp)
			bonus.attack += int(stats.attack)
	return bonus


func has_evolution(id: String) -> bool:
	return bool(_state.evolution.get(id, false))


func unlock_evolution(id: String) -> bool:
	if not Catalog.EVOLUTION.has(id) or has_evolution(id):
		return false
	var node: Dictionary = Catalog.EVOLUTION[id]
	if not str(node.parent).is_empty() and not has_evolution(node.parent):
		return false
	if int(_gold_balance.call()) < int(node.gold):
		return false
	var next := _next_state()
	next.evolution[id] = true
	return _commit(next, -int(node.gold))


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
	var next := _next_state()
	var purchases: Dictionary = next.daily.purchases
	purchases[id] = int(purchases.get(id, 0)) + 1
	return _commit_purchase(next, offer)


func shop_period_key(section: String) -> String:
	if section == "daily":
		return day_key()
	if section != "weekly":
		return ""
	# Use the local calendar date as a UTC midnight for DST-independent date arithmetic.
	var midnight := Time.get_unix_time_from_datetime_string(day_key() + "T00:00:00")
	var weekday := int(Time.get_datetime_dict_from_unix_time(midnight).weekday)
	var monday := midnight - posmod(weekday - Time.WEEKDAY_MONDAY, 7) * 86400
	return Time.get_date_string_from_unix_time(monday)


func shop_deal_remaining(id: String) -> int:
	if not Catalog.SHOP_DEALS.has(id):
		return 0
	var deal: Dictionary = Catalog.SHOP_DEALS[id]
	var limit := int(deal.limit)
	if limit == 0:
		return -1
	var period: Dictionary = _state.daily if deal.section == "daily" else _state.get("weekly_shop", {})
	if period.get("date", "") != shop_period_key(deal.section):
		return limit
	var purchases: Dictionary = period.get("purchases", {})
	return maxi(0, limit - int(purchases.get(id, 0)))


func can_buy_deal(id: String) -> bool:
	if shop_deal_remaining(id) == 0:
		return false
	var deal: Dictionary = Catalog.SHOP_DEALS[id]
	return _can_afford(deal.cost) and _valid_reward(deal.reward)


func buy_deal(id: String) -> bool:
	if not can_buy_deal(id):
		return false
	var deal: Dictionary = Catalog.SHOP_DEALS[id]
	var next := _next_state()
	if int(deal.limit) > 0:
		var period: Dictionary = next.daily
		if deal.section == "weekly":
			var monday := shop_period_key("weekly")
			period = next.get("weekly_shop", {})
			if period.get("date", "") != monday:
				period = {"date": monday, "purchases": {}}
				next.weekly_shop = period
		var purchases: Dictionary = period.purchases
		purchases[id] = int(purchases.get(id, 0)) + 1
	return _commit_purchase(next, deal)


func _commit_purchase(next: Dictionary, offer: Dictionary) -> bool:
	var cost: Dictionary = offer.cost
	next.essence -= int(cost.get("essence", 0))
	_record_event(next, "purchase")
	var gold := _add_reward(next, offer.reward) - int(cost.get("gold", 0))
	return _commit(next, gold)


func can_open_chest(id: String, count: int) -> bool:
	if not Catalog.CHESTS.has(id):
		return false
	var prices: Dictionary = Catalog.CHESTS[id].prices
	return prices.has(count) and _can_afford({"gold": prices[count]})


func open_chest(id: String, count: int) -> Array[Dictionary]:
	var drops: Array[Dictionary] = []
	if not can_open_chest(id, count):
		return drops
	var chest: Dictionary = Catalog.CHESTS[id]
	var next := _next_state()
	for i in range(count):
		var gear_id: String = chest.pool.pick_random()
		# Check the pending stock so duplicates within a 10-pull also grant essence.
		var duplicate: bool = next.gear.has(gear_id)
		var bonus_essence := int(chest.duplicate_essence) if duplicate else 0
		_add_reward(next, {"gear": gear_id, "essence": bonus_essence})
		drops.append({"gear": gear_id, "tier": 1, "duplicate": duplicate, "essence": bonus_essence})
	_record_event(next, "purchase")
	if not _commit(next, -int(chest.prices[count])):
		drops.clear()
	return drops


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
	next.patrol_bonus = {"gold": int(reward.gold), "essence": int(reward.essence)}
	_record_event(next, "patrol")
	return _commit(next, int(reward.gold))


func record_battle(won: bool, gold: int, stage := "", wave := 0, turns := 0, combo := 0) -> bool:
	var next := _next_state()
	next.finished_runs = finished_runs() + 1
	if not stage.is_empty():
		var record: Dictionary = next.exploration.get(stage, {})
		record.wave = maxi(int(record.get("wave", 0)), wave)
		record.won = won or bool(record.get("won", false))
		if won and turns > 0:
			var previous := int(record.get("best_turns", 0))
			record.best_turns = turns if previous <= 0 else mini(turns, previous)
			record.best_combo = maxi(combo, int(record.get("best_combo", 0)))
		next.exploration[stage] = record
	_record_event(next, "battles")
	if won:
		_record_event(next, "wins")
	return _commit(next, maxi(gold, 0) if won else 0)


func finished_runs() -> int:
	return int(_state.get("finished_runs", 0))


func available_goals(total: int) -> Array[String]:
	var goals: Array[String] = []
	if total > 2:
		goals.append("first")
	if total > 1:
		goals.append("last")
	if total > 0:
		goals.append("clear")
	return goals


func goal_state(stage: String, total: int, id: String) -> String:
	var record: Dictionary = _state.exploration.get(stage, {})
	if record.get(id + "_claimed", false):
		return "claimed"
	var best := int(record.get("wave", 0))
	if stage in _state.legacy_clears or record.get("won", false):
		return "ready"
	if (id == "last" and best >= total) or (id == "first" and best >= 2):
		return "ready"
	return "locked"


func claim_goal(stage: String, total: int, id: String) -> bool:
	return _claim_goals(stage, total, [id])


func claim_all_ready(stage: String, total: int) -> bool:
	var pending: Array[String] = []
	for id in available_goals(total):
		if goal_state(stage, total, id) == "ready":
			pending.append(id)
	return _claim_goals(stage, total, pending)


func _claim_goals(stage: String, total: int, ids: Array[String]) -> bool:
	if stage.is_empty() or ids.is_empty():
		return false
	var next := _next_state()
	var record: Dictionary = next.exploration.get(stage, {})
	var gold := 0
	# Recheck the persisted flags and the pending transaction, then save the
	# inventory, exploration flags and currency together exactly once.
	for id in ids:
		if id not in available_goals(total) or record.get(id + "_claimed", false) or goal_state(stage, total, id) != "ready":
			return false
		record[id + "_claimed"] = true
		gold += _add_reward(next, Catalog.EXPLORE[id].reward)
	next.exploration[stage] = record
	return _commit(next, gold)


func claimed_once(id: String) -> bool:
	return bool(_state.once.get(id, false))


func claim_once(id: String) -> bool:
	if claimed_once(id):
		return false
	var reward: Dictionary
	match id:
		"novice":
			if finished_runs() < 3:
				return false
			reward = Catalog.NOVICE_REWARD
		"test_pack":
			if not preload("res://scripts/level_catalog.gd").developer_tools_enabled():
				return false
			reward = Catalog.STARTER_PACK
		_:
			return false
	var next := _next_state()
	next.once[id] = true
	var gold := _add_reward(next, reward)
	return _commit(next, gold)


func pending_patrol_bonus() -> Dictionary:
	return _state.patrol_bonus.duplicate()


func claim_test_patrol_bonus() -> bool:
	if not preload("res://scripts/level_catalog.gd").developer_tools_enabled() or _state.patrol_bonus.is_empty():
		return false
	var next := _next_state()
	var gold := _add_reward(next, next.patrol_bonus)
	next.patrol_bonus = {}
	return _commit(next, gold)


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
		var stock: Dictionary = next.gear.get(reward.gear, {})
		stock[1] = int(stock.get(1, 0)) + 1
		next.gear[reward.gear] = stock
	if reward.has("hero"):
		next.heroes[reward.hero] = maxi(1, int(next.heroes.get(reward.hero, 0)))
	return int(reward.get("gold", 0))


func _commit(next: Dictionary, gold_delta := 0) -> bool:
	return bool(_save_transaction.call(next, gold_delta))
