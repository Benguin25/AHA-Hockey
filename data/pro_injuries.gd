class_name ProInjuries
extends RefCounted
## What the trainer finds when your pro is hurt: the name of it, and what he says about it.
## None of it is medicine.

const HIT: Array[Array] = [
	["Fractured frontal lobe", "The scan shows a brain, which surprised everyone, and a crack, which didn't."],
	["Dislocated eyebrow", "It's on the other side now. We're waiting for it to come back by itself."],
	["Bruised ego, grade three", "The ego is the size of a watermelon. We can't tape it."],
	["Sprained butt cheek", "The left one. He can sit, but only at an angle."],
	["Kneecap with no sense of humour", "He used to laugh when we tapped it. Now nothing."],
	["Upside-down spleen", "We don't know what it does the right way up either."],
	["Broken funny bone", "He says it isn't funny. That's how we know it's broken."],
	["Compressed neck", "He's four centimetres shorter. His mother has been told."],
	["Lost left lung", "It's in the building somewhere. If you find it, don't step on it."],
	["Tangled intestines", "It's a bowline. One of the equipment guys used to sail."],
	["Shattered pinky toe", "Forty-one pieces. He counted them, twice, out loud."],
	["Severe case of glass in the pants", "We got most of it out. The rest is his now."],
	["Separated shoulder", "The shoulders have been fighting for years. They need some time apart."],
	["Elbow facing the wrong way", "On the bright side, he can finally scratch his back."],
	["Whole-body wedgie", "It took two trainers and a crowbar."],
	["Ribs in the wrong order", "Seven, two, nine, four. We've written them down for next time."],
]

const KNOCKED_OUT: Array[Array] = [
	["Concussion", "Forgot his own phone number. Remembered everyone else's."],
	["Concussion", "Thinks he's the goalie. The goalie isn't happy about it."],
	["Concussion", "Asked who won the fight. We told him he did. Let's leave it there."],
	["Fist-shaped forehead", "You can read the other guy's ring on it. It says \"Best Dad\"."],
	["Relocated nose", "It's under his left eye now. He says he can smell around corners."],
	["Lights out", "He keeps answering a phone that isn't ringing."],
	["Jaw on backwards", "Soup only, and he has to face the other way."],
	["Seeing double", "He apologised to both of me."],
	["Missing Tuesday", "He remembers Monday and Wednesday just fine."],
]
