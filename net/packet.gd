class_name Packet
extends RefCounted
## Writes and reads the small numbers sent between two games. Reading never
## trusts the sender: anything cut short or not a real number marks it as bad.

const POS_STEPS: float = 800.0
const VEL_STEPS: float = 500.0
const ANGLE_STEPS: float = 32767.0 / PI

var bytes := PackedByteArray()
var bad: bool = false
var _at: int = 0


static func from(data: PackedByteArray) -> Packet:
	var p := Packet.new()
	p.bytes = data
	return p


func at_end() -> bool:
	return _at >= bytes.size()


func put_u8(value: int) -> void:
	bytes.append(value & 0xff)


func put_i8(value: int) -> void:
	bytes.append(value & 0xff)


func put_u16(value: int) -> void:
	var at: int = _grow(2)
	bytes.encode_u16(at, value & 0xffff)


func put_u32(value: int) -> void:
	var at: int = _grow(4)
	bytes.encode_u32(at, value)


func put_half(value: float) -> void:
	var at: int = _grow(2)
	bytes.encode_half(at, value)


func put_float(value: float) -> void:
	var at: int = _grow(4)
	bytes.encode_float(at, value)


func put_pos(value: float) -> void:
	_put_steps(value * POS_STEPS)


func put_vel(value: float) -> void:
	_put_steps(value * VEL_STEPS)


func put_angle(value: float) -> void:
	_put_steps(wrapf(value, -PI, PI) * ANGLE_STEPS)


func put_flat(value: Vector2) -> void:
	put_pos(value.x)
	put_pos(value.y)


## Letter by letter, because broken UTF-8 from outside makes Godot complain out loud.
func put_text(words: String) -> void:
	var letters := PackedInt32Array()
	for letter: String in words:
		if _is_letter(letter.unicode_at(0)) and letters.size() < 255:
			letters.append(letter.unicode_at(0))
	put_u8(letters.size())
	for code: int in letters:
		put_u16(code)


## Half of a character is none.
static func _is_letter(code: int) -> bool:
	return code > 0 and code < 0xffff and (code < 0xd800 or code > 0xdfff)

func get_u8() -> int:
	return bytes.decode_u8(_step(1)) if _has(1) else 0


func get_i8() -> int:
	return bytes.decode_s8(_step(1)) if _has(1) else 0


func get_u16() -> int:
	return bytes.decode_u16(_step(2)) if _has(2) else 0


func get_u32() -> int:
	return bytes.decode_u32(_step(4)) if _has(4) else 0


func get_half() -> float:
	return _real(bytes.decode_half(_step(2))) if _has(2) else 0.0


func get_float() -> float:
	return _real(bytes.decode_float(_step(4))) if _has(4) else 0.0


func get_pos() -> float:
	return _get_steps() / POS_STEPS


func get_vel() -> float:
	return _get_steps() / VEL_STEPS


func get_angle() -> float:
	return _get_steps() / ANGLE_STEPS


func get_flat() -> Vector2:
	var x: float = get_pos()
	return Vector2(x, get_pos())


## So many bytes as they are.
func get_rest(count: int) -> PackedByteArray:
	if not _has(count):
		return PackedByteArray()
	var from_here: int = _step(count)
	return bytes.slice(from_here, from_here + count)


func get_text() -> String:
	var count: int = get_u8()
	if not _has(count * 2):
		return ""
	var words: String = ""
	for i: int in count:
		var code: int = get_u16()
		if _is_letter(code):
			words += char(code)
	return words

func _put_steps(value: float) -> void:
	var at: int = _grow(2)
	bytes.encode_s16(at, clampi(roundi(value), -32767, 32767))


func _get_steps() -> float:
	return float(bytes.decode_s16(_step(2))) if _has(2) else 0.0


func _grow(size: int) -> int:
	var at: int = bytes.size()
	bytes.resize(at + size)
	return at


func _has(size: int) -> bool:
	if _at + size > bytes.size():
		bad = true
	return not bad


func _step(size: int) -> int:
	_at += size
	return _at - size


func _real(value: float) -> float:
	if not is_finite(value):
		bad = true
		return 0.0
	return value
