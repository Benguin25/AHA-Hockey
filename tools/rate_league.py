"""Rates every player and goalie from a real season and writes them into data/teams/*.tres.

    python tools/rate_league.py [--season 20252026] [--games 1312]

Every joke team stands in for a real one (`stands_for` in tools/league.json) and every joke
player for a real player, by his number at the NHL (`names`). Real names are never written
anywhere. The statistics come from the NHL's public web pages and are kept in .tools/nhl,
which git ignores.

The NHL's pages refuse scripts now, and tools/rate_careers.py has the last word on ratings:
run that after this one. Order of the skills: see sim/skills.gd.
"""
import argparse, collections, json, math, os, re, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CACHE = os.path.join(ROOT, ".tools", "nhl")
WEB = "https://api-web.nhle.com/v1/"
MIDDLE, LEAST, MOST = 75, 42, 99
# How many points one standard deviation is worth: a man among men, his team's goals for
# and against among teams, and a goalie among goalies.
ONE, TEAM, KEEPER = 8.0, 2.5, 5.5
# Few games prove little: this many average games (or shots) are mixed into everybody's.
GAMES, SHOTS = 15, 600
SKILLS = ("speed", "shooting", "passing", "hands", "checking", "stealing")
COUNTED = ("goals", "assists", "hits", "blockedShots", "takeaways", "sog", "plusMinus", "shotsAgainst", "saves", "goalsAgainst")


def get(path):
    file = os.path.join(CACHE, path.replace("/", "_") + ".json")
    if not os.path.exists(file):
        for attempt in range(5):
            try:
                with urllib.request.urlopen(WEB + path, timeout=40) as page:
                    text = page.read()
                break
            except OSError:
                time.sleep(3 * (attempt + 1))
        else:
            raise SystemExit("could not get " + path)
        json.loads(text)
        with open(file, "wb") as f:
            f.write(text)
        time.sleep(0.1)
    with open(file, encoding="utf8") as f:
        return json.load(f)


def everything(paths):
    with ThreadPoolExecutor(4) as pool:
        return list(pool.map(get, paths))


def minutes(clock):
    m, s = clock.split(":")
    return int(m) + int(s) / 60


def add_up(games):
    """Every player's season, and the club he finished it with."""
    men = {}
    for g in sorted(games, key=lambda g: (g["gameDate"], g["id"])):
        for side in ("awayTeam", "homeTeam"):
            for group in ("forwards", "defense", "goalies"):
                for p in g["playerByGameStats"][side][group]:
                    played = minutes(p.get("toi", "0:00"))
                    if played <= 0:
                        continue
                    m = men.setdefault(p["playerId"], collections.Counter())
                    m["games"] += 1
                    m["minutes"] += played
                    m[group] += 1
                    for k in COUNTED:
                        m[k] += int(p.get(k, 0))
                    m["number"], m["club"] = p["sweaterNumber"], g[side]["abbrev"]
    for m in men.values():
        m["job"] = max(("forwards", "defense", "goalies"), key=lambda k: m[k])
    return men


def worth(m):
    ice = 0.009 if m["job"] == "defense" else 0.004
    return m["goals"] * 1.25 + m["assists"] + m["blockedShots"] * 0.06 + m["takeaways"] * 0.15 + m["hits"] * 0.03 + m["minutes"] * ice


def pick(men, club):
    """Six forwards, three defenders and the goalie who played most."""
    own = [i for i, m in men.items() if m["club"] == club]
    best = lambda job, count: sorted((i for i in own if men[i]["job"] == job), key=lambda i: -worth(men[i]))[:count]
    return best("forwards", 6), best("defense", 3), max((i for i in own if men[i]["job"] == "goalies"), key=lambda i: men[i]["games"])


def spread(values):
    """How many standard deviations each one is from the middle."""
    mean = sum(values) / len(values)
    wide = math.sqrt(sum((v - mean) ** 2 for v in values) / len(values)) or 1.0
    return [(v - mean) / wide for v in values]


def blend(*parts):
    return spread([sum(w * v for (w, _), v in zip(parts, row)) for row in zip(*(p for _, p in parts))])


def rates(men, ids, key, per="minutes", grain=60.0, few=GAMES):
    """Per hour on the ice (or per game), pulled towards the middle for those who played little."""
    middle = sum(men[i][key] for i in ids) / sum(men[i][per] for i in ids)
    more = few * sum(men[i][per] for i in ids) / sum(men[i]["games"] for i in ids) if per != "shotsAgainst" else SHOTS
    return [grain * (men[i][key] + middle * more) / (men[i][per] + more) for i in ids]


def settle(values):
    """Whole numbers in range whose average is MIDDLE, or every game would play differently."""
    shift = 0.0
    for _ in range(20):
        out = [max(LEAST, min(MOST, round(v + shift))) for v in values]
        shift += MIDDLE - sum(out) / len(out)
    return out


def edge(page, *keys):
    for k in keys:
        page = (page or {}).get(k)
    return page


def rate_skaters(men, ids, pages, attack, defend):
    for m in (men[i] for i in ids):
        m["points"] = m["goals"] + m["assists"]
    r = lambda key: spread(rates(men, ids, key))

    def measured(*keys):
        known = [edge(p, *keys) for p in pages]
        there = [v for v in known if v]
        return spread([v or sum(there) / len(there) for v in known])

    for i, p in zip(ids, pages):
        men[i]["bursts"] = edge(p, "skatingSpeed", "burstsOver20", "value") or 0
    ice = spread([men[i]["minutes"] / men[i]["games"] for i in ids])
    plus = spread(rates(men, ids, "plusMinus", "games", 1.0))
    z = dict(speed=blend((0.6, measured("skatingSpeed", "speedMax", "imperial")), (0.4, r("bursts"))),
             shooting=blend((0.6, r("goals")), (0.25, r("sog")), (0.15, measured("topShotSpeed", "imperial"))),
             passing=r("assists"),
             hands=blend((0.7, r("points")), (0.3, r("takeaways"))),
             checking=blend((0.6, r("hits")), (0.4, r("blockedShots"))),
             stealing=blend((0.6, r("takeaways")), (0.25, plus), (0.15, ice)))
    made = {}
    for skill in SKILLS:
        side = [(attack[men[i]["club"]] + defend[men[i]["club"]]) / 2 if skill == "speed" else
                (defend if skill in ("checking", "stealing") else attack)[men[i]["club"]] for i in ids]
        made[skill] = settle([MIDDLE + ONE * v + TEAM * s for v, s in zip(z[skill], side)])
    return {i: [made[s][n] for s in SKILLS] for n, i in enumerate(ids)}


def rate_goalies(men, ids):
    saves = spread(rates(men, ids, "saves", "shotsAgainst", 1.0))
    against = spread([-v for v in rates(men, ids, "goalsAgainst")])
    trusted = spread([men[i]["games"] for i in ids])
    parts = [saves, blend((0.5, saves), (0.5, against)), blend((0.7, saves), (0.3, trusted))]
    parts = [settle([MIDDLE + KEEPER * v for v in p]) for p in parts]
    return {i: [p[n] for p in parts] for n, i in enumerate(ids)}


def line_up(forwards, defenders, skills):
    """Nobody changes lines, so the best three start. The very best is third: created players
    take the first two places. In 5-on-5 the fourth and fifth line up at the back."""
    total = lambda i: -sum(skills[i])
    first = sorted(forwards + defenders, key=total)[:3]
    backs = sorted((i for i in defenders if i not in first), key=total)
    rest = sorted((i for i in forwards if i not in first), key=total)
    return [first[1], first[2], first[0], *backs[:2], *rest, *backs[2:]]


def write(file, values):
    with open(file, encoding="utf8") as f:
        lines = [l for l in f.read().rstrip("\n").split("\n") if not re.match("(%s) = " % "|".join(values), l)]
    lines += ["%s = %s" % v for v in values.items()]
    with open(file, "w", encoding="utf8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--season", default="20252026")
    ask.add_argument("--games", type=int, default=1312)
    ask.add_argument("--day", default="2026-04-17", help="a day after the last game")
    a = ask.parse_args()
    os.makedirs(CACHE, exist_ok=True)
    with open(os.path.join(ROOT, "tools", "league.json"), encoding="utf8") as f:
        league = json.load(f)
    table = {t["teamAbbrev"]["default"]: t for t in get("standings/" + a.day)["standings"]}
    men = add_up(everything([f"gamecenter/{a.season[:4]}02{n:04d}/boxscore" for n in range(1, a.games + 1)]))
    clubs = sorted(table)
    attack = dict(zip(clubs, spread([table[c]["goalFor"] / table[c]["gamesPlayed"] for c in clubs])))
    defend = dict(zip(clubs, spread([-table[c]["goalAgainst"] / table[c]["gamesPlayed"] for c in clubs])))
    picked = {c: pick(men, c) for c in clubs}
    skaters = [i for f, d, _ in picked.values() for i in f + d]
    skills = rate_skaters(men, skaters, everything([f"edge/skater-detail/{i}/{a.season}/2" for i in skaters]), attack, defend)
    skills |= rate_goalies(men, [g for _, _, g in picked.values()])
    hands = dict(zip(skaters, (p["shootsCatches"] for p in everything([f"player/{i}/landing" for i in skaters]))))
    print("%-12s %7s %7s %6s  %s" % ("team", "offense", "defense", "goalie", "points in the real table"))
    for file, club in sorted(league["stands_for"].items(), key=lambda t: -table[t[1]]["points"]):
        forwards, defenders, goalie = picked[club]
        roster = line_up(forwards, defenders, skills)
        nameless = [i for i in roster + [goalie] if str(i) not in league["names"]]
        if nameless:
            raise SystemExit(f"{file}: give these players a joke name in tools/league.json: {nameless}")
        ints = lambda v: "PackedInt32Array(%s)" % ", ".join(map(str, v))
        write(os.path.join(ROOT, "data", "teams", file + ".tres"), dict(
            player_names="PackedStringArray(%s)" % ", ".join('"%s"' % league["names"][str(i)] for i in roster + [goalie]),
            player_numbers=ints(men[i]["number"] for i in roster + [goalie]),
            lefties=ints(n for n, i in enumerate(roster) if hands[i] == "L"),
            skater_skills=ints(v for i in roster for v in skills[i]),
            goalie_skills=ints(skills[goalie])))
        mean = lambda which: round(sum(sum(skills[i][k] for k in which) / len(which) for i in roster) / len(roster))
        print("%-12s %7d %7d %6d  %d" % (file, mean((0, 1, 2, 3)), mean((0, 4, 5)), round(sum(skills[goalie]) / 3), table[club]["points"]))


if __name__ == "__main__":
    main()
