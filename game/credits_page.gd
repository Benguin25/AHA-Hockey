class_name CreditsPage
extends Control
## Who made what is heard in the game. The songs' licences ask for this.

signal back_pressed

const TOP: float = 214.0
const ROW: float = 74.0
const DOWN: int = 8
const NOTES: String = "Songs by Kevin MacLeod: incompetech.com, licensed under Creative Commons By Attribution 4.0, creativecommons.org/licenses/by/4.0\nSongs by Josh Woodward: joshwoodward.com, licensed under Creative Commons Attribution, creativecommons.org/licenses/by/3.0/us, /by/3.0 and /by/4.0\nAll songs were made equally loud, and the arena plays only parts of some.\nSounds: recordings given away by people on freesound.org, and Kenney's Interface Sounds (kenney.nl). The rest is our own."


func build() -> void:
	UiKit.cover(self, Color8(11, 15, 23))
	UiKit.backdrop(self).texture = load(PictureBox.PICTURES + "crowd.jpg") as Texture2D
	UiKit.cover(self, Color(UiKit.NIGHT, 0.86))
	var stage: Control = UiKit.stage(self)
	UiKit.placed(stage, "Credits", 101, Rect2(67, 53, 600, 101), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
	var back: Button = UiKit.pill(stage, "Back", 43, Rect2(1713, 68, 140, 72), Color(0.12, 0.15, 0.20, 0.92), Color.WHITE)
	back.pressed.connect(func() -> void: back_pressed.emit())
	var songs: Array[Song] = SongBook.read().all()
	for i: int in songs.size():
		var at := Vector2(67 + (i / DOWN) * 910.0, TOP + (i % DOWN) * ROW)
		UiKit.placed(stage, songs[i].title, 42, Rect2(at, Vector2(420, 56)), Color.WHITE, UiKit.HEAVY, HORIZONTAL_ALIGNMENT_LEFT)
		UiKit.placed(stage, "%s, %s" % [songs[i].artist, songs[i].licence], 34, Rect2(at + Vector2(420, 0), Vector2(460, 56)), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	var notes: Label = UiKit.placed(stage, NOTES, 30, Rect2(67, 836, 1786, 200), UiKit.SOFT, UiKit.BOLD, HORIZONTAL_ALIGNMENT_LEFT)
	notes.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func steer(_way: Vector2i) -> void:
	pass


func accept() -> void:
	back_pressed.emit()
