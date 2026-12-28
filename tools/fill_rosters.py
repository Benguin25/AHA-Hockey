"""Fills every team up to a full roster: 12 forwards, 6 defenders and 2 goalies.

    python tools/fill_rosters.py

The first nine skaters and the goalie come from tools/rate_league.py. The other nine and
the backup are in tools/rosters.txt, each a joke on a real player of the 2025-26 season,
with that season's numbers: games, goals, assists, plus/minus and penalty minutes, or games
and save percentage for a goalie. Real names are never written anywhere.

Nobody counts hits, takeaways or skating speed there, so checking and stealing are read
from penalties, plus/minus and the job, and speed is close to the middle. Run it again
after rate_league.py. The order of the skills is in sim/skills.gd.
tools/rate_careers.py has the last word on ratings: run it after this one.
"""
import math, os, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CORE, WIDE, LEAST, MOST = 9, 6, 42, 99
# Few games prove little: this many average games are mixed into everybody's.
GAMES = 15
# What an average man who plays every night does in a game, and how far apart they are:
# forwards, then defenders.
NORMAL = {"F": dict(goals=(0.24, 0.11), assists=(0.36, 0.17), minutes=(0.42, 0.30)),
          "D": dict(goals=(0.09, 0.06), assists=(0.33, 0.17), minutes=(0.45, 0.28))}
ONE = 8.0
# Where forwards and defenders start, by skill.
BASE = {"F": (76, 79, 75, 76, 71, 74), "D": (73, 67, 75, 72, 83, 77)}
# Those who sit first are a step slower than those who never do.
SLOWER = 3


def ints(values):
    return "PackedInt32Array(%s)" % ", ".join(map(str, values))


def read(text, key):
    return re.search(r"^%s = \w+\((.*)\)$" % key, text, re.M).group(1)


def numbers(text, key):
    inside = read(text, key)
    return [int(v) for v in inside.split(",")] if inside.strip() else []


def write(text, values):
    lines = [l for l in text.rstrip("\n").split("\n") if not re.match("(%s) = " % "|".join(values), l)]
    return "\n".join(lines + ["%s = %s" % v for v in values.items()]) + "\n"


def rate(job, games, goals, assists, plus, minutes):
    def far(count, key):
        middle, wide = NORMAL[job][key]
        return max(-2.0, min(2.5, ((count + middle * GAMES) / (games + GAMES) - middle) / wide))
    shot, passes, rough = far(goals, "goals"), far(assists, "assists"), far(minutes, "minutes")
    good = max(-1.5, min(1.5, plus / (games + GAMES) / 0.25))
    points = 0.5 * shot + 0.5 * passes
    way = (0.25 * points - 0.15 * rough, shot, passes, points, 0.8 * rough, 0.6 * good)
    made = [b + ONE * w for b, w in zip(BASE[job], way)]
    made[0] -= SLOWER
    return [max(LEAST, min(MOST, round(v))) for v in made]


def rate_goalie(games, saves):
    # 0.900 is an average goalie, and seven thousandths make one step.
    good = 75 + 5.5 * (saves - 0.900) / 0.007 * games / (games + 20.0)
    return [round(max(LEAST, min(MOST, v))) for v in (good, good - 1, good - 2)]


def main():
    # old_backs says who of the first nine defend.
    teams, old_backs, team = {}, {}, None
    with open(os.path.join(ROOT, "tools", "rosters.txt"), encoding="utf8") as f:
        for line in f.read().split("\n"):
            if line.startswith("#"):
                continue
            if "|" in line:
                teams[team].append(line.split("|"))
            elif ":" in line:
                team, defenders = line.split(":")
                teams[team], old_backs[team] = [], defenders.split()
    sums, count = [0] * WIDE, 0
    for team, men in sorted(teams.items()):
        path = os.path.join(ROOT, "data", "teams", team + ".tres")
        with open(path, encoding="utf8") as f:
            text = f.read()
        names = re.findall(r'"([^"]*)"', read(text, "player_names"))
        worn, skills = numbers(text, "player_numbers"), numbers(text, "skater_skills")[:CORE * WIDE]
        lefties = [i for i in numbers(text, "lefties") if i < CORE]
        # The goalie stands right behind the skaters.
        at = len(names) - 1 if len(names) == CORE + 1 else len(names) - 2
        goalie, his = names[at], worn[at]
        names, worn = names[:CORE], worn[:CORE]
        backs = [names.index(n) for n in old_backs[team]]
        fresh = [m for m in men if m[2] != "G"]
        backup = [m for m in men if m[2] == "G"]
        jobs = [m[2] for m in fresh]
        if (jobs.count("F"), jobs.count("D"), len(backup)) != (12 - CORE + len(backs), 6 - len(backs), 1):
            raise SystemExit(f"{team}: needs {12 - CORE + len(backs)} forwards, {6 - len(backs)} defenders and a goalie")
        taken = set(worn) | {his}
        for name, number, job, hand, *rest in fresh + backup:
            number = int(number)
            while number in taken:
                number = number % 98 + 1
            taken.add(number)
            if job == "G":
                extra = (name, number, rate_goalie(int(rest[0]), float(rest[1])))
                continue
            if hand == "L":
                lefties.append(len(names))
            if job == "D":
                backs.append(len(names))
            names.append(name)
            worn.append(number)
            one = rate(job, *map(int, rest))
            # The three who start in 3 on 3 stay the best on the team.
            limit = min(sum(skills[i * WIDE:(i + 1) * WIDE]) for i in range(3))
            while sum(one) > limit:
                one = [v - 1 for v in one]
            skills += one
            sums, count = [a + b for a, b in zip(sums, one)], count + 1
        names += [goalie, extra[0]]
        worn += [his, extra[1]]
        with open(path, "w", encoding="utf8", newline="\n") as f:
            f.write(write(text, dict(
                player_names="PackedStringArray(%s)" % ", ".join('"%s"' % n for n in names), player_numbers=ints(worn),
                lefties=ints(lefties), backs=ints(backs), skater_skills=ints(skills), backup_skills=ints(extra[2]))))
    print("%d men, on average %s" % (count, [round(s / count) for s in sums]))


if __name__ == "__main__":
    main()
