class_name LobbyView
extends Control
## Both teams of an online game side by side, with a slot for every skater:
## who is in it, and whether he is invited, joining, ready or playing.

const WIDE: float = 432.0
const GAP: float = 20.0
const HEAD: float = 78.0
const SLOT: float = 78.0
const STEP: float = 86.0
const GREEN := Color(0.27, 0.86, 0.42)
const RED := Color(0.95, 0.33, 0.27)
const TINTS: Dictionary[String, Color] = {
	"READY": GREEN, "PLAYING": UiKit.ICE, "NOT READY": UiKit.GOLD, "INVITED": UiKit.GOLD, "JOINING": UiKit.ICE,
	"LOADING": UiKit.ICE, "PAUSED": UiKit.GOLD, "AFTER GAME": UiKit.SOFT, "OPEN": UiKit.SOFT, "LEFT": RED, "AI": UiKit.SOFT}
## Something is still about to happen, so these breathe.
const WAITING: Array[String] = ["INVITED", "JOINING", "LOADING"]

var online: Online
var _shown: Array = []
var _breathing: Array[Control] = []
var _clock: float = 0.0


func _process(delta: float) -> void:
	if online == null or not is_visible_in_tree():
		return
	_clock += delta
	for dot: Control in _breathing:
		dot.modulate.a = 0.55 + 0.45 * sin(_clock * 4.0)
	refresh()


## Drawn again only when something in it changed.
func refresh() -> void:
	var setup: LobbySetup = online.setup()
	var now: Array = []
	if setup != null:
		now = [setup.words(), setup.team, setup.level, people()]
	if now == _shown:
		return
	_shown = now
	_breathing.clear()
	for child: Node in get_children():
		child.queue_free()
	if setup == null:
		return
	for team: int in 2:
		_draw_team(team, setup)
	var foot := Rect2(0, HEAD + 10 + setup.size() * STEP + 6, WIDE * 2 + GAP, 92)
	UiKit.plate(self, foot, UiKit.DARK, 0.0)
	UiKit.placed(self, setup.words(), 30, foot, UiKit.SOFT, UiKit.BOLD)


## The host first, then the friend: name, small print, status.
func people() -> Array[PackedStringArray]:
	var hosting: bool = online.host != null
	var me := PackedStringArray([online.link().name_here, "YOU" + (", HOST" if hosting else ""), online.status_here()])
	var ping: String = "  %d MS" % (roundi(online.link().ping() / 5.0) * 5) if online.connected() else ""
	var other := PackedStringArray([online.friend_name(), ("FRIEND" if hosting else "HOST") + ping, online.status_there()])
	if hosting and other[2] == "OPEN":
		other[0] = "OPEN SPOT"
		other[1] = "SEND YOUR INVITE"
	var both: Array[PackedStringArray] = [me, other]
	if not hosting:
		both.reverse()
	return both


func _draw_team(team: int, setup: LobbySetup) -> void:
	var x: float = team * (WIDE + GAP)
	var kit: TeamData = load(SkaterView.TEAMS[setup.team if team == 0 else 1 - setup.team]) as TeamData
	UiKit.plate(self, Rect2(x, 0, WIDE, HEAD), kit.brand_colour, 0.0)
	UiKit.picture(self, kit.crest, Rect2(x + 10, 5, 68, 68))
	UiKit.placed(self, kit.nickname.to_upper(), 50, Rect2(x + 92, 0, WIDE - 100, HEAD), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var humans: Array[PackedStringArray] = people()
	var coop: bool = setup.mode == Link.Mode.COOP
	for i: int in setup.size():
		var y: float = HEAD + 10 + i * STEP
		if team == 0 and i == 0:
			_draw_slot(x, y, humans[0], kit)
		elif (coop and team == 0 and i == 1) or (not coop and team == 1 and i == 0):
			_draw_slot(x, y, humans[1], kit)
		else:
			# Your own side always plays at Pro.
			var level: int = setup.level if coop and team == 1 else 1
			_draw_slot(x, y, PackedStringArray(["COMPUTER", GameSettings.LEVEL_NAMES[level].to_upper(), "AI"]), kit)


func _draw_slot(x: float, y: float, who: PackedStringArray, kit: TeamData) -> void:
	var human: bool = who[2] != "AI"
	var filled: bool = who[2] != "OPEN" and human
	UiKit.plate(self, Rect2(x, y, WIDE, SLOT), UiKit.RAISED if filled else Color(UiKit.DARK, 0.8), 0.0)
	UiKit.plate(self, Rect2(x, y, 8, SLOT), kit.brand_colour if filled else Color(1, 1, 1, 0.12), 0.0)
	UiKit.placed(self, who[0], 38, Rect2(x + 26, y + 4, 250, 44), Color.WHITE if filled else UiKit.SOFT, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	UiKit.placed(self, who[1], 24, Rect2(x + 26, y + 44, 250, 28), UiKit.SOFT, UiKit.LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	var tint: Color = TINTS[who[2]]
	var chip := Rect2(x + WIDE - 166, y + 19, 150, 40)
	UiKit.plate(self, chip, Color(tint, 0.18 if human else 0.07))
	UiKit.placed(self, who[2], 26, Rect2(chip.position + Vector2(24 if human else 0, 0), chip.size - Vector2(24 if human else 0, 0)), tint, UiKit.HEAVY)
	if human:
		var dot: Panel = UiKit.plate(self, Rect2(chip.position + Vector2(12, 13), Vector2(14, 14)), tint, 0.0)
		(dot.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(7)
		if who[2] in WAITING:
			_breathing.append(dot)
