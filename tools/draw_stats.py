"""Draws every player's stats at random and writes them into data/teams/*.tres.

Run once: python tools/draw_stats.py. It leaves teams that already have stats alone,
unless you add --again. Order: see Skills in sim/skills.gd.
"""
import glob, random, sys

SKATERS, SKILLS = 9, 6
MIDDLE, LEAST, MOST = 75, 42, 99
# How good the eight teams are, from the best to the worst. Which is which is drawn too.
STRENGTH = [13, 9, 5.5, 2, -2, -5.5, -9, -13]
# How far a team's two ends, its goalie, roles and single skills stray from that.
LEAN, KEEPER, ROLE, ONE = 3.0, 4.0, 3.5, 5.5
ATTACK, DEFEND = (1, 2, 3), (4, 5)
draw = random.SystemRandom().gauss


def number(middle):
    return max(LEAST, min(MOST, round(middle)))


def team(strength):
    lean = draw(0, LEAN)
    attack, defend = lean, -lean
    men = []
    for man in range(SKATERS):
        # Good going forward often means worse going back.
        role, talent = draw(0, ROLE), strength + draw(0, 3)
        for skill in range(SKILLS):
            side = attack + role if skill in ATTACK else defend - role if skill in DEFEND else 0
            men.append(MIDDLE + talent + side + draw(0, ONE))
    good = strength * 0.9 + draw(0, KEEPER)
    return men, [MIDDLE + good + draw(0, 4) for _ in range(3)]


files = sorted(glob.glob("data/teams/*.tres"))
texts = {f: open(f, encoding="utf8").read() for f in files}
if "--again" not in sys.argv and any("skater_skills" in t for t in texts.values()):
    sys.exit("The teams have stats already. Add --again to draw new ones.")
assert len(files) == len(STRENGTH), "give every team a strength"
random.SystemRandom().shuffle(STRENGTH)
drawn = {f: team(s) for f, s in zip(files, STRENGTH)}
# The league as a whole stays average, or every game would play differently.
for part in (0, 1):
    width = SKILLS if part == 0 else 3
    for skill in range(width):
        all_of_it = [v for d in drawn.values() for v in d[part][skill::width]]
        off = sum(all_of_it) / len(all_of_it) - MIDDLE
        for d in drawn.values():
            for i in range(skill, len(d[part]), width):
                d[part][i] -= off
for f, (men, goalie) in drawn.items():
    # The first men start and nobody changes lines, so the best come first. The very best is
    # third: created players take the first two places.
    each = sorted((men[i:i + SKILLS] for i in range(0, len(men), SKILLS)), key=sum, reverse=True)
    men = [v for man in (each[1], each[2], each[0], *each[3:]) for v in man]
    lines = [l for l in texts[f].rstrip("\n").split("\n") if not l.startswith(("skater_skills", "goalie_skills"))]
    for name, values in (("skater_skills", men), ("goalie_skills", goalie)):
        lines.append("%s = PackedInt32Array(%s)" % (name, ", ".join(str(number(v)) for v in values)))
    open(f, "w", encoding="utf8", newline="\n").write("\n".join(lines) + "\n")
