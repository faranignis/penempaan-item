extends Node
# Autoload "GS": semua data dan aturan ekonomi game.

signal changed
signal customers_changed
signal message(text: String)
signal exhausted

const SAVE_PATH := "user://save.json"

const RECIPES := {
	"Belati": {"type": "belati", "mats": {"besi": 2}, "value": 35, "level": 1},
	"Pedang Besi": {"type": "pedang", "mats": {"besi": 3, "kayu": 1}, "value": 60, "level": 1},
	"Kapak Perang": {"type": "kapak", "mats": {"besi": 4, "kayu": 2}, "value": 95, "level": 2},
	"Perisai Baja": {"type": "perisai", "mats": {"besi": 5, "kulit": 2}, "value": 130, "level": 3},
	"Tombak Perak": {"type": "tombak", "mats": {"besi": 3, "perak": 2, "kayu": 2}, "value": 220, "level": 4},
}
const MAT_NAMES := {"besi": "Besi", "kayu": "Kayu", "kulit": "Kulit", "perak": "Perak"}
const ARTIFACT_NAMES := ["Palu Api Kuno", "Cincin Raja Besi", "Inti Naga Padam", "Sarung Tangan Dewa Tempa", "Mahkota Bara"]
const NPC_NAMES := ["Bram", "Sari", "Dewa", "Laras", "Joko", "Mira", "Raden", "Tika"]
const WEAPON_TYPES := ["pedang", "belati", "kapak", "tombak"]
const MAT_PRICE := {"besi": 12, "kayu": 6, "kulit": 10, "perak": 40}

var gold := 150
var day := 1
var hour := 8.0
var level := 1
var xp := 0
var nickname := "Pandai Besi"
var mats := {"besi": 6, "kayu": 3, "kulit": 0, "perak": 0}
var items: Array = []
var customers: Array = []
var _next_id := 1


func _ready() -> void:
	randomize()
	if not load_game():
		new_customers()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func _new_id() -> int:
	_next_id += 1
	return _next_id


# ---------- Waktu ----------
func advance(h: float) -> void:
	hour += h
	changed.emit()
	if hour >= 22.0:
		exhausted.emit()


func sleep_day() -> void:
	day += 1
	hour = 8.0
	new_customers()
	save_game()
	changed.emit()


# ---------- Bahan & XP ----------
func xp_needed() -> int:
	return level * 60


func add_xp(n: int) -> void:
	xp += n
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		message.emit("Level naik! Pandai Besi Lv %d" % level)
		for rn in RECIPES:
			if int(RECIPES[rn]["level"]) == level:
				message.emit("Resep baru terbuka: %s" % rn)
	changed.emit()


func buy_mat(k: String, n: int) -> String:
	var cost: int = int(MAT_PRICE[k]) * n
	if gold < cost:
		return "Emas tidak cukup."
	gold -= cost
	mats[k] = int(mats.get(k, 0)) + n
	changed.emit()
	return "Beli %d %s: -%d emas" % [n, MAT_NAMES[k], cost]


func mats_text(m: Dictionary) -> String:
	var parts: Array = []
	for k in m:
		if int(m[k]) > 0:
			parts.append("%s %d" % [MAT_NAMES.get(k, k), int(m[k])])
	if parts.is_empty():
		return "-"
	return ", ".join(parts)


func use_mat(k: String, n: int) -> bool:
	if int(mats.get(k, 0)) < n:
		return false
	mats[k] = int(mats[k]) - n
	changed.emit()
	return true


func can_craft(rname: String) -> bool:
	var r: Dictionary = RECIPES[rname]
	if level < int(r["level"]):
		return false
	var need: Dictionary = r["mats"]
	for k in need:
		if int(mats.get(k, 0)) < int(need[k]):
			return false
	return true


func pay_mats(rname: String) -> void:
	var need: Dictionary = RECIPES[rname]["mats"]
	for k in need:
		mats[k] = int(mats[k]) - int(need[k])
	changed.emit()


# ---------- Item ----------
func craft(rname: String, quality: int, blessed: bool) -> Dictionary:
	var r: Dictionary = RECIPES[rname]
	var it := {
		"id": _new_id(), "name": rname, "type": r["type"], "quality": quality,
		"dur": 100, "max_dur": 100, "base": r["value"], "blessed": blessed, "artifact": false,
	}
	items.append(it)
	add_xp(10 + quality / 5 + int(r["level"]) * 3)
	return it


func item_value(it: Dictionary) -> int:
	var v := float(it["base"]) * (0.5 + float(it["quality"]) / 100.0)
	v *= 0.35 + 0.65 * float(it["dur"]) / float(it["max_dur"])
	if it["blessed"]:
		v *= 1.6
	return int(v)


func sell_price(it: Dictionary) -> int:
	return int(item_value(it) * 0.8)


func item_index(id: int) -> int:
	for i in items.size():
		if int(items[i]["id"]) == id:
			return i
	return -1


func sell_item(id: int) -> String:
	var i := item_index(id)
	if i == -1:
		return ""
	var it: Dictionary = items[i]
	var p := sell_price(it)
	gold += p
	items.remove_at(i)
	changed.emit()
	return "Terjual: %s +%d emas" % [it["name"], p]


func repair_item(id: int, avg: float) -> String:
	var i := item_index(id)
	if i == -1:
		return ""
	var it: Dictionary = items[i]
	var add := int(40.0 + avg * 0.6)
	it["dur"] = mini(int(it["max_dur"]), int(it["dur"]) + add)
	add_xp(6 + int(avg / 10.0))
	return "%s diperbaiki (durabilitas %d/%d)" % [it["name"], it["dur"], it["max_dur"]]


# ---------- Artefak ----------
func add_artifact() -> Dictionary:
	var it := {
		"id": _new_id(), "name": "Artefak: " + str(ARTIFACT_NAMES.pick_random()), "type": "artefak",
		"quality": randi_range(40, 95), "dur": 10, "max_dur": 100, "base": 250, "blessed": false, "artifact": true,
	}
	items.append(it)
	return it


func count_artifacts_intact() -> int:
	var n := 0
	for it in items:
		if it["artifact"] and int(it["dur"]) >= 50:
			n += 1
	return n


func take_artifact() -> bool:
	var best := -1
	for i in items.size():
		var it: Dictionary = items[i]
		if it["artifact"] and int(it["dur"]) >= 50:
			if best == -1 or int(it["quality"]) > int(items[best]["quality"]):
				best = i
	if best == -1:
		return false
	items.remove_at(best)
	changed.emit()
	return true


# ---------- Senjata & berburu ----------
func best_weapon() -> Variant:
	var best = null
	for it in items:
		if it["artifact"]:
			continue
		if WEAPON_TYPES.has(it["type"]) and int(it["dur"]) > 0:
			if best == null or int(it["quality"]) > int(best["quality"]):
				best = it
	return best


func weapon_damage() -> int:
	var w = best_weapon()
	var d := 6 + level
	if w != null:
		d += 6 + int(float(w["quality"]) * 0.25)
	return d


func use_weapon() -> void:
	var w = best_weapon()
	if w != null:
		w["dur"] = maxi(0, int(w["dur"]) - 3)
		if int(w["dur"]) == 0:
			message.emit("%s rusak! Perbaiki di landasan." % w["name"])
		changed.emit()


func give_loot(mob_name: String, got: Dictionary, artifact: bool) -> void:
	for k in got:
		mats[k] = int(mats.get(k, 0)) + int(got[k])
	var txt := "%s tumbang: %s" % [mob_name, mats_text(got)]
	if artifact:
		var a := add_artifact()
		txt += "  ★ %s (rusak, perbaiki dulu!)" % a["name"]
	message.emit(txt)
	changed.emit()


# ---------- Pelanggan ----------
func new_customers() -> void:
	customers.clear()
	var n := 3
	if level >= 3:
		n = 4
	var names: Array = []
	for rn in RECIPES:
		if level >= int(RECIPES[rn]["level"]):
			names.append(rn)
	for i in n:
		var rn: String = names.pick_random()
		var r: Dictionary = RECIPES[rn]
		var c := {"id": _new_id(), "npc": NPC_NAMES.pick_random()}
		if randf() < 0.55:
			c["kind"] = "buy"
			c["want_type"] = r["type"]
			c["want_name"] = rn
			c["min_q"] = randi_range(20, mini(90, 55 + level * 3))
			c["offer"] = int(float(r["value"]) * (0.7 + float(c["min_q"]) / 100.0) * 1.25)
		else:
			c["kind"] = "repair"
			c["item"] = {
				"id": _new_id(), "name": rn, "type": r["type"], "quality": randi_range(20, 70),
				"dur": randi_range(5, 40), "max_dur": 100, "base": r["value"], "blessed": false, "artifact": false,
			}
			c["fee"] = int(float(r["value"]) * 0.5)
		customers.append(c)
	customers_changed.emit()


func customer_index(cid: int) -> int:
	for i in customers.size():
		if int(customers[i]["id"]) == cid:
			return i
	return -1


func find_item_for(c: Dictionary) -> int:
	var best := -1
	for i in items.size():
		var it: Dictionary = items[i]
		if it["artifact"] or it["type"] != c["want_type"]:
			continue
		if int(it["quality"]) < int(c["min_q"]) or int(it["dur"]) < 30:
			continue
		if best == -1 or int(it["quality"]) < int(items[best]["quality"]):
			best = i
	return best


func serve_buy(cid: int) -> String:
	var ci := customer_index(cid)
	if ci == -1:
		return ""
	var c: Dictionary = customers[ci]
	var idx := find_item_for(c)
	if idx == -1:
		return "Tidak ada barang yang cocok."
	var it: Dictionary = items[idx]
	gold += int(c["offer"])
	add_xp(12 + int(it["quality"]) / 10)
	items.remove_at(idx)
	customers.remove_at(ci)
	customers_changed.emit()
	changed.emit()
	return "%s membeli %s: +%d emas" % [c["npc"], it["name"], c["offer"]]


func finish_repair(cid: int, avg: float) -> String:
	var ci := customer_index(cid)
	if ci == -1:
		return ""
	var c: Dictionary = customers[ci]
	var pay := int(float(c["fee"]) * (0.6 + avg / 100.0 * 0.6))
	gold += pay
	add_xp(8 + int(avg / 10.0))
	customers.remove_at(ci)
	customers_changed.emit()
	changed.emit()
	return "%s puas dengan servismu: +%d emas" % [c["npc"], pay]


# ---------- Simpan / muat ----------
func save_game() -> void:
	var data := {"gold": gold, "day": day, "hour": hour, "level": level, "xp": xp, "nickname": nickname, "mats": mats, "items": items, "next_id": _next_id}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	gold = int(parsed.get("gold", 150))
	day = int(parsed.get("day", 1))
	hour = float(parsed.get("hour", 8.0))
	level = int(parsed.get("level", 1))
	xp = int(parsed.get("xp", 0))
	nickname = str(parsed.get("nickname", "Pandai Besi"))
	_next_id = int(parsed.get("next_id", 1000))
	mats = {"besi": 0, "kayu": 0, "kulit": 0, "perak": 0}
	var pm: Dictionary = parsed.get("mats", {})
	for k in pm:
		mats[k] = int(pm[k])
	items = []
	for it in parsed.get("items", []):
		it["id"] = int(it["id"])
		it["quality"] = int(it["quality"])
		it["dur"] = int(it["dur"])
		it["max_dur"] = int(it["max_dur"])
		it["base"] = int(it["base"])
		items.append(it)
	new_customers()
	return true
