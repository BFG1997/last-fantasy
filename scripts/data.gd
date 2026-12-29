class_name RLData
extends RefCounted
## Static game data: constants, classes, weapon archetypes, enemies and dungeons.

const VIEW_W := 1280.0
const VIEW_H := 720.0
const ROOM_W := 1248.0
const ROOM_H := 640.0
const WALL := 48.0
const ROOM_CX := 640.0
const ROOM_CY := 384.0

const DIRS := [
	{"id": "up", "v": Vector2(0, -1)},
	{"id": "down", "v": Vector2(0, 1)},
	{"id": "left", "v": Vector2(-1, 0)},
	{"id": "right", "v": Vector2(1, 0)},
]

const RARITIES := [
	{"name": "Обычное", "color": "#cfcfcf", "mult": 1.0},
	{"name": "Редкое", "color": "#4fa8ff", "mult": 1.25},
	{"name": "Особое", "color": "#c07dff", "mult": 1.55},
	{"name": "Легендарное", "color": "#ffab2e", "mult": 1.95},
	{"name": "Мифическое", "color": "#ff4d6d", "mult": 2.5},
]

const MOD_DESC := {
	"pierce": "Пробивает врагов насквозь",
	"bounce": "Отскакивает от стен",
	"homing": "Самонаведение на врагов",
	"burn": "Поджигает врагов",
	"freeze": "Замедляет врагов",
	"chain": "Молния перескакивает на соседних врагов",
	"lifesteal": "Возвращает 1 ОЗ при попадании",
	"double": "+1 снаряд или удар",
	"big": "Увеличенный размер и радиус",
	"explosive": "Взрывается при попадании",
}

const TYPE_DESC := {
	"melee": "Ближний бой, широкий взмах",
	"thrust": "Ближний бой, выпад вперёд",
	"proj": "Снаряды",
	"burst": "Очередь снарядов",
	"nova": "Кольцо снарядов вокруг героя",
	"chain": "Цепная молния",
	"lob": "Бросок по площади",
	"beam": "Непрерывный луч",
	"orbit": "Вращающиеся клинки",
}

# Intrinsic weapon properties: pierce/burn/freeze are base flags, "kind" selects the projectile look,
# "shock" = shockwave on hit, "pull" = drags enemies to the hero, "shatter"/"shards" = fragments on hit,
# "accel" = projectile speeds up, "side" = paired projectiles, "random" = random spread, "pool" = poison pool.
const ARCH := {
	"sword": {"type": "melee", "dmg": 15, "cd": 0.42, "range": 82, "arc": 2.0, "color": "#dfe6f0"},
	"spear": {"type": "thrust", "dmg": 21, "cd": 0.6, "length": 130, "width": 28, "color": "#dfe6f0"},
	"whip": {"type": "thrust", "dmg": 11, "cd": 0.32, "length": 155, "width": 18, "color": "#ff7a3d"},
	"staff": {"type": "proj", "dmg": 13, "cd": 0.5, "speed": 520, "count": 1, "spread": 0, "pierce": 0, "pr": 6, "life": 1.6, "color": "#7cc4ff", "kind": "orb"},
	"crossbow": {"type": "proj", "dmg": 17, "cd": 0.68, "speed": 840, "count": 1, "spread": 0, "pierce": 1, "pr": 5, "life": 1.2, "color": "#ffe9a8", "kind": "bolt"},
	"shotgun": {"type": "proj", "dmg": 8, "cd": 0.95, "speed": 520, "count": 5, "spread": 0.72, "pierce": 0, "pr": 5, "life": 0.42, "color": "#ffb347", "kind": "pellet"},
	"daggers": {"type": "burst", "dmg": 9, "cd": 0.8, "speed": 640, "burst": 3, "pr": 5, "life": 1.0, "color": "#d9dcef", "kind": "dagger"},
	"boomerang": {"type": "proj", "dmg": 16, "cd": 0.95, "speed": 440, "count": 1, "spread": 0, "pierce": 0, "pr": 12, "life": 4, "color": "#d8b070", "kind": "boomerang", "boom_time": 0.55},
	"orbit": {"type": "orbit", "dmg": 9, "cd": 1.2, "blades": 3, "radius": 74, "color": "#cfe3ff"},
	"nova": {"type": "nova", "dmg": 10, "cd": 1.15, "count": 14, "speed": 400, "pr": 7, "life": 0.62, "color": "#ff8a3d", "kind": "fire"},
	"lightning": {"type": "chain", "dmg": 24, "cd": 0.8, "range": 280, "jumps": 3, "color": "#ffe95c"},
	"bomb": {"type": "lob", "dmg": 34, "cd": 1.05, "radius": 88, "range": 330, "color": "#9aa3ad"},
	"beam": {"type": "beam", "dmg": 7, "cd": 0.09, "length": 540, "width": 9, "color": "#ff6ad5"},
	# --- new weapon types ---
	"axe": {"type": "melee", "dmg": 27, "cd": 0.75, "range": 92, "arc": 2.4, "color": "#e8d9c0", "kb": 2.0},
	"scythe": {"type": "melee", "dmg": 14, "cd": 0.8, "range": 92, "arc": 6.2832, "color": "#d6f0e8", "spin": true},
	"hammer": {"type": "melee", "dmg": 22, "cd": 0.7, "range": 84, "arc": 1.9, "color": "#ffd9a0", "shock": true},
	"hook": {"type": "thrust", "dmg": 14, "cd": 0.9, "length": 205, "width": 22, "color": "#9ad0ff", "pull": true},
	"chakram": {"type": "proj", "dmg": 21, "cd": 0.9, "speed": 300, "count": 1, "spread": 0, "pierce": 999, "pr": 14, "life": 1.7, "color": "#ffd27a", "kind": "chakram"},
	"frost": {"type": "proj", "dmg": 12, "cd": 0.5, "speed": 430, "count": 1, "spread": 0, "pierce": 0, "pr": 7, "life": 1.5, "color": "#9fe8ff", "kind": "ice", "freeze": true, "shatter": true},
	"flamer": {"type": "proj", "dmg": 4, "cd": 0.07, "speed": 330, "count": 2, "spread": 0.5, "pierce": 0, "pr": 6, "life": 0.38, "color": "#ff9a3d", "kind": "flame", "burn": true, "random": true},
	"flask": {"type": "lob", "dmg": 12, "cd": 1.1, "radius": 70, "range": 330, "color": "#9adf6a", "pool": true},
	"stars": {"type": "burst", "dmg": 9, "cd": 0.55, "speed": 720, "burst": 2, "pr": 5, "life": 1.0, "color": "#e8e8f8", "kind": "star"},
	"orbs": {"type": "proj", "dmg": 19, "cd": 0.85, "speed": 240, "count": 2, "spread": 0, "pierce": 1, "pr": 9, "life": 2.0, "color": "#c89bff", "kind": "arcane", "accel": true, "side": true},
	"shards": {"type": "proj", "dmg": 11, "cd": 0.55, "speed": 460, "count": 1, "spread": 0, "pierce": 0, "pr": 6, "life": 1.4, "color": "#bff5ff", "kind": "shard", "shards": true},
}

const NAMES := {
	"sword": ["Ржавый меч", "Стальной клинок", "Клинок стража", "Меч рассвета", "Погибель королей"],
	"spear": ["Охотничье копьё", "Копьё ветерана", "Шип дракона", "Копьё бури", "Копьё вечности"],
	"whip": ["Кожаный хлыст", "Хлыст укротителя", "Хлыст тёмной луны", "Пламенный хлыст", "Хлыст повелителя бездны"],
	"staff": ["Ученический посох", "Посох из ясени", "Посох лунного света", "Посох архимага", "Посох начала времён"],
	"crossbow": ["Лёгкий арбалет", "Арбалет охотника", "Арбалет снегохода", "Арбалет палача", "Арбалет бога войны"],
	"shotgun": ["Старое ружьё", "Двустволка разбойника", "Ружьё канонира", "Громовое ружьё", "Ружьё судного дня"],
	"daggers": ["Метательные кинжалы", "Кинжалы тени", "Кинжалы ассасина", "Кинжалы сотни смертей", "Кинжалы пустоты"],
	"boomerang": ["Деревянный бумеранг", "Бумеранг степей", "Бумеранг бури", "Кровавый серп луны", "Бумеранг мирового древа"],
	"orbit": ["Пара ножей", "Кружащие клинки", "Танец клинков", "Клинки бурь", "Корона клинков"],
	"nova": ["Искры", "Огненное кольцо", "Кольцо пепла", "Солнечная вспышка", "Вспышка сверхновой"],
	"lightning": ["Искровой жезл", "Жезл грозы", "Скипетр бури", "Молот грома", "Гнев небес"],
	"bomb": ["Самодельная бомба", "Пороховая бомба", "Бомба поджигателя", "Адская бомба", "Бомба судного дня"],
	"beam": ["Светящий жезл", "Лазерный жезл", "Луч зари", "Солнечный луч", "Луч творения"],
	"axe": ["Тесак лесоруба", "Боевой топор", "Топор стража", "Секира титана", "Секира мироздания"],
	"scythe": ["Серп жнеца", "Коса палача", "Коса лунного жнеца", "Коса смерти", "Коса забвения"],
	"hammer": ["Кузнечный молот", "Боевой молот", "Рунный молот", "Молот землетрясения", "Молот созидания"],
	"hook": ["Ржавый крюк", "Гарпун рыбака", "Крюк охотника", "Гарпун морского царя", "Крюк бездны"],
	"chakram": ["Бронзовый чакрам", "Чакрам ветра", "Чакрам тени", "Чакрам смерти", "Чакрам тысячелетия"],
	"frost": ["Ледяной жезл", "Посох инея", "Посох мороза", "Посох зимы", "Сердце зимы"],
	"flamer": ["Самодельный огнемёт", "Огнемёт поджигателя", "Пламя дракона", "Адское пламя", "Дыхание бога огня"],
	"flask": ["Колба с ядом", "Колба алхимика", "Колба чумного доктора", "Колба разложения", "Экстракт бездны"],
	"stars": ["Метательные звёзды", "Звёзды тени", "Звёзды ниндзя", "Звёзды падающего неба", "Звёзды сверхновой"],
	"orbs": ["Сферы ученика", "Парящие сферы", "Сферы тайн", "Сферы звездочёта", "Сферы мироздания"],
	"shards": ["Осколочный жезл", "Кристальный жезл", "Жезл осколков", "Скипетр кристаллов", "Корона кристаллов"],
}

# Modifier list per rarity (index = rarity).
const MODS := {
	"sword": [[], ["big"], ["burn"], ["burn", "big"], ["burn", "big", "chain"]],
	"spear": [[], ["big"], ["freeze"], ["freeze", "big"], ["freeze", "chain", "big"]],
	"whip": [[], ["burn"], ["lifesteal"], ["burn", "lifesteal"], ["burn", "lifesteal", "big"]],
	"staff": [[], ["pierce"], ["homing"], ["homing", "burn"], ["homing", "burn", "explosive"]],
	"crossbow": [[], ["bounce"], ["freeze"], ["freeze", "big"], ["freeze", "chain", "double"]],
	"shotgun": [[], ["burn"], ["double"], ["burn", "double"], ["burn", "double", "big"]],
	"daggers": [[], ["homing"], ["burn"], ["homing", "burn"], ["homing", "burn", "double"]],
	"boomerang": [[], ["bounce"], ["freeze"], ["big", "freeze"], ["big", "freeze", "chain"]],
	"orbit": [[], ["burn"], ["double"], ["burn", "double"], ["burn", "double", "lifesteal"]],
	"nova": [[], ["burn"], ["freeze"], ["burn", "freeze"], ["burn", "freeze", "double"]],
	"lightning": [[], ["burn"], ["big"], ["burn", "big"], ["burn", "big", "freeze"]],
	"bomb": [[], ["burn"], ["big"], ["burn", "big"], ["burn", "big", "double"]],
	"beam": [[], ["burn"], ["chain"], ["burn", "chain"], ["burn", "chain", "freeze"]],
	"axe": [[], ["big"], ["burn"], ["big", "burn"], ["big", "burn", "chain"]],
	"scythe": [[], ["lifesteal"], ["freeze"], ["lifesteal", "freeze"], ["lifesteal", "freeze", "big"]],
	"hammer": [[], ["big"], ["freeze"], ["big", "freeze"], ["big", "freeze", "chain"]],
	"hook": [[], ["big"], ["burn"], ["big", "burn"], ["big", "burn", "chain"]],
	"chakram": [[], ["bounce"], ["homing"], ["homing", "burn"], ["homing", "burn", "big"]],
	"frost": [[], ["pierce"], ["homing"], ["homing", "big"], ["homing", "big", "double"]],
	"flamer": [[], ["double"], ["big"], ["double", "big"], ["double", "big", "homing"]],
	"flask": [[], ["big"], ["double"], ["big", "double"], ["big", "double", "burn"]],
	"stars": [[], ["homing"], ["burn"], ["homing", "burn"], ["homing", "burn", "double"]],
	"orbs": [[], ["pierce"], ["homing"], ["pierce", "homing"], ["pierce", "homing", "chain"]],
	"shards": [[], ["pierce"], ["freeze"], ["freeze", "big"], ["freeze", "big", "double"]],
}

const CLASSES := {
	"knight": {"name": "Рыцарь", "color": "#6fa8dc", "hp": 130, "speed": 215, "armor": 0.25, "start_weapon": ["sword", 0], "cd_mult": 1.0,
		"ability": "Рывок щита", "ability_cd": 3.2, "tag": "Несокрушимый страж",
		"desc": "Крепкий воин в тяжёлой броне. Выдерживает удары, которые свалили бы любого другого.",
		"passive": "Стальная кожа — получаемый урон снижен на 25%.",
		"ability_desc": "Рывок щита — неуязвимый рывок, сбивающий врагов с ног."},
	"mage": {"name": "Маг", "color": "#b57bff", "hp": 90, "speed": 225, "armor": 0.0, "start_weapon": ["staff", 0], "cd_mult": 0.85,
		"ability": "Морозная нова", "ability_cd": 5.0, "tag": "Повелитель стихий",
		"desc": "Хрупкий, но смертоносный. Атакует быстрее остальных и замораживает всё вокруг себя.",
		"passive": "Быстрые чары — скорость атаки увеличена на 15%.",
		"ability_desc": "Морозная нова — замораживает врагов и уничтожает вражеские снаряды."},
	"demon": {"name": "Демон", "color": "#ff5a4a", "hp": 100, "speed": 250, "armor": 0.0, "start_weapon": ["whip", 0], "cd_mult": 1.0,
		"ability": "Адский рывок", "ability_cd": 4.0, "tag": "Порождение бездны",
		"desc": "Быстрый и голодный. Каждое убийство лечит его, а адский рывок сжигает всё на пути.",
		"passive": "Жажда крови — +3 здоровья за каждое убийство.",
		"ability_desc": "Адский рывок — рывок сквозь врагов, оставляющий огненный след."},
}

# kind = behaviour family: slime, bat, skeleton, ghost, cultist, golem, crystal, boss_*
const ENEMIES := {
	"slime": {"hp": 30, "r": 16, "dmg": 8, "color": "#5fd35f", "speed": 0, "kind": "slime"},
	"bat": {"hp": 16, "r": 11, "dmg": 6, "color": "#9b7ae0", "speed": 175, "fly": true, "kind": "bat"},
	"skeleton": {"hp": 28, "r": 14, "dmg": 9, "color": "#e6dfcd", "speed": 90, "kind": "skeleton"},
	"ghost": {"hp": 22, "r": 14, "dmg": 7, "color": "#a8e4ff", "speed": 85, "fly": true, "ghost": true, "kind": "ghost"},
	"cultist": {"hp": 38, "r": 14, "dmg": 9, "color": "#c45ad6", "speed": 70, "kind": "cultist"},
	"golem": {"hp": 100, "r": 24, "dmg": 15, "color": "#a98d6c", "speed": 55, "kind": "golem"},
	"iceslime": {"hp": 36, "r": 16, "dmg": 8, "color": "#8fe0ff", "speed": 0, "kind": "slime", "slow": true},
	"wisp": {"hp": 18, "r": 11, "dmg": 7, "color": "#d8f6ff", "speed": 160, "fly": true, "kind": "wisp", "slow": true},
	"shaman": {"hp": 44, "r": 14, "dmg": 9, "color": "#6fc7ff", "speed": 70, "kind": "cultist", "slow": true},
	"yeti": {"hp": 110, "r": 24, "dmg": 14, "color": "#e9f2fa", "speed": 60, "kind": "golem", "slow": true},
	"crystal": {"hp": 60, "r": 18, "dmg": 9, "color": "#7fe3ff", "speed": 0, "kind": "crystal"},
	"boss_king": {"hp": 950, "r": 42, "dmg": 18, "color": "#efe8d6", "speed": 75, "kind": "boss"},
	"boss_queen": {"hp": 1350, "r": 40, "dmg": 18, "color": "#dff4ff", "speed": 90, "kind": "boss", "slow": true},
}

const DUNGEONS := [
	{
		"name": "Забытые катакомбы", "boss": "Костяной король", "boss_verb": "повержен", "boss_type": "boss_king",
		"floor1": "#1e1b29", "floor2": "#211e2d", "wall": "#2b2735", "passage": "#16131f",
		"tint": ["#6eaeff", 0.06], "treasure_tint": ["#ffc85a", 0.08], "boss_tint": ["#ff3c3c", 0.10],
		"torch": "#ff8a2a", "torch_core": "#ffd54a", "torch_glow": ["#ffaa3c", 0.32], "torch_wood": "#5a3a1a",
		"boss_projectile": "#ff6b5e", "accent": "#d9a441",
		"pools": {
			"1": ["slime", "slime", "bat", "bat", "skeleton"],
			"2": ["slime", "slime", "bat", "bat", "skeleton", "skeleton", "ghost"],
			"3": ["skeleton", "ghost", "cultist", "golem", "ghost", "skeleton", "bat"],
			"4": ["golem", "cultist", "golem", "ghost", "skeleton", "cultist"],
		},
		"guards": ["slime", "bat", "skeleton"], "summons": ["skeleton", "bat", "slime"],
		"rooms": 10,
	},
	{
		"name": "Кристальные гроты", "boss": "Ледяная королева", "boss_verb": "повержена", "boss_type": "boss_queen",
		"floor1": "#19233a", "floor2": "#1c2840", "wall": "#243a56", "passage": "#0f1726",
		"tint": ["#5fe0ff", 0.06], "treasure_tint": ["#ffc85a", 0.08], "boss_tint": ["#5fe0ff", 0.12],
		"torch": "#5fe0ff", "torch_core": "#e8fbff", "torch_glow": ["#6fe6ff", 0.3], "torch_wood": "#3b5a7a",
		"boss_projectile": "#9fe8ff", "accent": "#5fe0ff",
		"pools": {
			"1": ["iceslime", "iceslime", "wisp", "wisp", "shaman"],
			"2": ["iceslime", "wisp", "wisp", "shaman", "shaman", "crystal"],
			"3": ["wisp", "shaman", "yeti", "crystal", "crystal", "iceslime"],
			"4": ["yeti", "crystal", "shaman", "yeti", "wisp", "crystal"],
		},
		"guards": ["iceslime", "wisp", "shaman"], "summons": ["wisp", "iceslime", "shaman"],
		"rooms": 11,
	},
]

static func dungeon(idx: int) -> Dictionary:
	return DUNGEONS[clampi(idx, 0, DUNGEONS.size() - 1)]

static func pool_for(didx: int, depth: int) -> Array:
	return dungeon(didx).pools[str(clampi(depth, 1, 4))]

static var _uid := 0

static func make_weapon(arch: String, rarity: int) -> Dictionary:
	RLData._uid += 1
	var a: Dictionary = ARCH[arch]
	var r: Dictionary = RARITIES[rarity]
	var mods: Array = MODS[arch][rarity]
	var big := 1.3 if "big" in mods else 1.0
	var w := {"uid": RLData._uid, "arch": arch, "type": a.type, "rarity": rarity, "name": NAMES[arch][rarity], "mods": mods,
		"color": a.color, "dmg": roundi(a.dmg * r.mult), "cd": a.cd * (1.0 - 0.04 * rarity)}
	for k in ["range", "arc", "length", "width", "speed", "count", "spread", "pierce", "pr", "life", "burst", "boom_time", "blades", "radius", "jumps", "kind",
		"kb", "spin", "shock", "pull", "freeze", "burn", "shatter", "shards", "accel", "side", "random", "pool"]:
		if a.has(k):
			w[k] = a[k]
	if w.has("range"):
		w.range *= big
	if w.has("arc"):
		w.arc = minf(6.3, w.arc * big)
	if w.has("length"):
		w.length *= big
	if w.has("width"):
		w.width *= big
	if w.has("radius"):
		w.radius *= big
	if w.has("pr"):
		w.pr *= big
	if "double" in mods:
		if w.has("count"):
			w.count += 6 if w.type == "nova" else (2 if w.count > 2 else 1)
		if w.has("burst"):
			w.burst += 2
		if w.has("blades"):
			w.blades += 1
	if "pierce" in mods:
		w.pierce = int(w.get("pierce", 0)) + 2
	if "bounce" in mods:
		w.bounce = 3
	if w.type == "chain" and "big" in mods:
		w.jumps += 2
		w.range *= 1.25
	if "big" in mods and (w.type == "proj" or w.type == "burst"):
		w.life *= 1.2
	if w.type == "lob" and "double" in mods:
		w.double = true
	if w.type == "melee" or w.type == "thrust":
		w.pierce = 0
	return w

static func weapon_stat_lines(w: Dictionary) -> Array:
	var lines: Array = ["Урон: %d" % int(w.dmg), "Атак в секунду: %.1f" % (1.0 / w.cd)]
	if w.has("count"):
		lines.append("Снарядов: %d" % int(w.count))
	if w.has("burst"):
		lines.append("Снарядов: %d" % int(w.burst))
	if w.has("blades"):
		lines.append("Клинков: %d" % int(w.blades))
	if w.type == "lob":
		lines.append("Радиус взрыва: %d" % int(w.radius))
	if w.get("shock", false):
		lines.append("Удар создаёт ударную волну")
	if w.get("pull", false):
		lines.append("Притягивает врагов к герою")
	if w.get("pool", false):
		lines.append("Оставляет лужу яда")
	if w.get("shatter", false) or w.get("shards", false):
		lines.append("Разлетается осколками при попадании")
	if w.get("accel", false):
		lines.append("Снаряды разгоняются в полёте")
	if w.get("spin", false):
		lines.append("Круговой удар по всем сторонам")
	if w.get("burn", false) and not "burn" in w.mods:
		lines.append("Поджигает врагов")
	if w.get("freeze", false) and not "freeze" in w.mods:
		lines.append("Замедляет врагов")
	lines.append(String(TYPE_DESC.get(w.type, "")))
	return lines

static func roll_rarity(kind: String, boost: int = 0) -> int:
	if kind == "boss":
		return _weighted([0.0, 0.0, 45.0, 40.0, 15.0])
	var w := [46.0, 30.0, 15.0, 7.0, 2.0]
	for i in boost:
		w[0] -= 5.0
		w[1] += 2.0
		w[2] += 1.5
		w[3] += 1.0
		w[4] += 0.5
	return _weighted(w)

static func _weighted(w: Array) -> int:
	var s := 0.0
	for x in w:
		s += x
	var r := randf() * s
	for i in w.size():
		r -= w[i]
		if r <= 0.0:
			return i
	return w.size() - 1
