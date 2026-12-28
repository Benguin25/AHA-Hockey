class_name RinkLook
extends Resource
## What a team's own rink looks like and how its goals sound. Looks only: the ice is the
## same size and the puck bounces the same everywhere.

## Where the team's pattern is painted on the ice, always pale, so the puck shows on it.
enum Paint {
	## Between the blue lines, everywhere.
	MIDDLE,
	## A band along each side of the red line.
	BELT,
	## Out from the centre circle like rays.
	RAYS,
	## The strips along the boards, from end to end.
	SIDES,
	## Behind the goal lines and in the corners.
	ENDS,
	## Slanted bands between the blue lines.
	SLANT,
	## Bigger and bigger rings round the centre circle.
	RINGS,
	## Half the middle in one colour, half in the other.
	HALVES,
}
## How the fans dress when they all wear the team's T-shirt.
enum Crowd {
	## Everybody in what he likes.
	OWN_CLOTHES,
	## All in the first colour.
	ONE_COLOUR,
	## Every other block.
	BLOCKS,
	## Stripes along the rows.
	ROWS,
	## Stripes up the stands.
	STRIPES,
	## Little squares.
	CHECKS,
}
enum Banner { SQUARE, POINTED, SWALLOWTAIL, ROUND, SHIELD }

## The joke as a pattern that repeats, white on black.
@export var pattern: Texture2D
## Metres one of them takes on the ice.
@export var pattern_size: float = 3.0
@export var paint: Paint
## The two paints on the ice, and how strong they are, 0 to 1.
@export var ice_one: Color
@export var ice_two: Color
@export var ice_strength: float = 0.25
## The ring round the crest in the middle, in full colour.
@export var ring: Color
@export var ring_pattern: Color
## The boards: the plastic, the plate along the foot and the ledge on top.
@export var boards: Color = Color(0.80, 0.81, 0.82)
@export var kick_plate: Color
@export var ledge: Color
## The team's own panels between the sponsors.
@export var panel: Color
@export var panel_pattern: Color
@export var seats: Color
@export var shirt_one: Color
@export var shirt_two: Color
@export var crowd: Crowd
## The walls and balconies.
@export var walls: Color
## The edges of the stairs.
@export var steps: Color
## The light in the stands, and how much of it.
@export var stand_light := Color(0.86, 0.92, 1.0)
@export var stand_glow: float = 0.55
## What the lamps over the ice lean to. Keep it close to white.
@export var lamps := Color.WHITE
@export var banner: Banner
@export var banner_one: Color
@export var banner_two: Color
## A file in assets/audio/horns.
@export_file("*.ogg") var horn: String
