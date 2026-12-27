class_name Song
extends Resource
## One song, and what its maker wants said about it. Every song in the game is listed
## in data/songs.tres.

@export_file("*.ogg") var file: String
@export var title: String
@export var artist: String
## Short name of the licence, as the credits show it.
@export var licence: String
## Seconds in where it hits hard, for the few seconds of a stoppage. Empty is the start.
@export var starts: PackedFloat32Array


func stream() -> AudioStream:
	return load(file) as AudioStream
