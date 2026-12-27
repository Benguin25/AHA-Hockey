"""Draws every player's stats at random and writes them into data/teams/*.tres.

Run once: python tools/draw_stats.py. It leaves teams that already have stats alone,
unless you add --again. Order: see Skills in sim/skills.gd.
"""
import glob, random, sys

SKATERS, SKILLS = 9, 6
MIDDLE, LEAST, MOST = 75, 50, 97
# How far teams, roles and single skills spread.
TEAM, ROLE, ONE = 4.0, 5.0, 7.0
ATTACK, DEFEND = (1, 2, 3), (4, 5)
draw = random.SystemRandom().gauss


def number(middle):
    return max(LEAST, min(MOST, round(middle)))


def team():
    attack, defend = draw(0, TEAM), draw(0, TEAM)
    men = []
    for man in range(SKATERS):
        # Good going forward often means worse going back.
        role, talent = draw(0, ROLE), draw(0, 3)
        for skill in range(SKILLS):
            lean = attack + role if skill in ATTACK else defend - role if skill in DEFEND else 0
            men.append(MIDDLE + talent + lean + draw(0, ONE))
    good = draw(0, 6)
    return men, [MIDDLE + good + draw(0, 5) for _ in range(3)]


files = sorted(glob.glob("data/teams/*.tres"))
texts = {f: open(f, encoding="utf8").read() for f in files}
if "--again" not in sys.argv and any("skater_skills" in t for t in texts.values()):
    sys.exit("The teams have stats already. Add --again to draw new ones.")
drawn = {f: team() for f in files}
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
    lines = [l for l in texts[f].rstrip("\n").split("\n") if not l.startswith(("skater_skills", "goalie_skills"))]
    for name, values in (("skater_skills", men), ("goalie_skills", goalie)):
        lines.append("%s = PackedInt32Array(%s)" % (name, ", ".join(str(number(v)) for v in values)))
    open(f, "w", encoding="utf8", newline="\n").write("\n".join(lines) + "\n")
