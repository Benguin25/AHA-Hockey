class_name CreatedPlayer
extends RefCounted
## A player somebody made: name, number, look and what he is good at. He takes the
## first place on whichever team his maker plays for.

## All six skills together. An average player on a team has 450.
const POINTS: int = 480
const START: int = 75
const STEP: int = 1
const TOP_NUMBER: int = 99

var name: String = "PLAYER"
var number: int = 10
var left: bool = false
## Which of PlayerRig.TONES.
var face: int = 0
## All he may have. Only a pro with a career gets more.
var budget: int = POINTS
## As Skills.Skater numbers them.
var skills := PackedInt32Array([START, START, START, START, START, START])


func points_left() -> int:
	var spent: int = 0
	for value: int in skills:
		spent += value
	return budget - spent


## One skill up or down, as far as the points and the limits allow.
func turn_skill(which: int, by: int) -> void:
	skills[which] = clampi(skills[which] + mini(by, points_left()), Skills.LEAST, Skills.MOST)


func is_good() -> bool:
	return name == GameSettings.clean_name(name) and number >= 1 and number <= TOP_NUMBER and face >= 0 and face < PlayerRig.TONES.size() \
		and Skills.good(skills, Skills.NAMES.size()) and points_left() >= 0


func same(other: CreatedPlayer) -> bool:
	return other != null and _bytes() == other._bytes()


func write(p: Packet) -> void:
	p.put_text(name)
	for value: int in [number, int(left), face]:
		p.put_u8(value)
	for value: int in skills:
		p.put_u8(value)


## Null if he makes no sense, or is better than anybody may be.
static func read(p: Packet) -> CreatedPlayer:
	var made := CreatedPlayer.new()
	made.name = p.get_text()
	made.number = p.get_u8()
	made.left = p.get_u8() == 1
	made.face = p.get_u8()
	for i: int in made.skills.size():
		made.skills[i] = p.get_u8()
	return made if not p.bad and made.is_good() else null


func to_save() -> Dictionary:
	return {"name": name, "number": number, "left": left, "face": face, "skills": skills}


## A file somebody changed by hand gets no better treatment than a message.
static func from_save(kept: Dictionary) -> CreatedPlayer:
	var made := CreatedPlayer.new()
	made.name = str(kept.get("name", ""))
	made.number = int(kept.get("number", 0))
	made.left = bool(kept.get("left", false))
	made.face = int(kept.get("face", -1))
	var values: Variant = kept.get("skills")
	if values is not PackedInt32Array:
		return null
	made.skills = (values as PackedInt32Array).duplicate()
	return made if made.is_good() else null


func _bytes() -> PackedByteArray:
	var p := Packet.new()
	write(p)
	return p.bytes
