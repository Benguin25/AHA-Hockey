"""Rates every skater and goalie by his last three real seasons and writes them into data/teams/*.tres.

    python -X utf8 tools/rate_careers.py [--dry] [--show TEAM]

One season is not enough: a star who was hurt or cold for a winter would look ordinary. So
goals, assists and save percentage come from 2023-24 to 2025-26, the newest counting most,
and nobody is marked down because his team lost a lot.

Speed, checking and stealing were measured in 2025-26 (tools/rate_league.py) and are kept in
tools/measured.json, by place on the roster in tools/rosters.txt and tools/league.json.

The seasons come from the English Wikipedia (see ASSETS.md) and stay in .tools/wiki, which git
ignores. Real names are never written anywhere. Order of the skills: see sim/skills.gd.
"""
import json, math, os, re, sys, time, urllib.parse, urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CACHE = os.path.join(ROOT, ".tools", "wiki")
WHO = {"User-Agent": "season-stats-reader/1.0 (python urllib)"}
WIKI = "https://en.wikipedia.org/w/api.php"
# What each season counts.
SEASONS = {"2023–24": 0.6, "2024–25": 0.8, "2025–26": 1.0}
MIDDLE, LEAST, MOST = 75, 42, 99
CORE, WIDE = 9, 6
SPEED, SHOOTING, PASSING, HANDS, CHECKING, STEALING = range(WIDE)
# Points for one standard deviation.
ONE, KEEPER = 9.5, 6.5
# Few games prove little: this many average ones are mixed into everybody's.
GAMES, NIGHTS = 14, 25
# How much a man is measured against his own position, not against everybody.
OWN_KIND = 0.30
# What being a star adds to the three that nobody counts goals for.
STAR = {SPEED: 1.5, CHECKING: 0.0, STEALING: 1.5}
CLUBS = {
    "SEA": "Seattle Kraken", "DET": "Detroit Red Wings", "PHI": "Philadelphia Flyers", "MIN": "Minnesota Wild", "BOS": "Boston Bruins",
    "ANA": "Anaheim Ducks", "SJS": "San Jose Sharks", "EDM": "Edmonton Oilers", "BUF": "Buffalo Sabres", "CGY": "Calgary Flames",
    "CAR": "Carolina Hurricanes", "CHI": "Chicago Blackhawks", "COL": "Colorado Avalanche", "CBJ": "Columbus Blue Jackets", "DAL": "Dallas Stars",
    "FLA": "Florida Panthers", "LAK": "Los Angeles Kings", "MTL": "Montreal Canadiens", "NSH": "Nashville Predators", "NJD": "New Jersey Devils",
    "NYI": "New York Islanders", "NYR": "New York Rangers", "OTT": "Ottawa Senators", "PIT": "Pittsburgh Penguins", "STL": "St. Louis Blues",
    "TBL": "Tampa Bay Lightning", "TOR": "Toronto Maple Leafs", "UTA": "Utah Mammoth", "VAN": "Vancouver Canucks", "VGK": "Vegas Golden Knights",
    "WSH": "Washington Capitals", "WPG": "Winnipeg Jets"}


# ---- reading ----

def fetch(url, ask):
    for wait in (3, 8, 20, 0):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, urllib.parse.urlencode(ask).encode(), WHO), timeout=60) as page:
                return json.loads(page.read())
        except OSError as e:
            if getattr(e, "code", 0) == 403 or not wait:
                raise
            # It says itself how long to stay away.
            print("asked to wait", (getattr(e, "headers", None) or {}).get("Retry-After"), flush=True)
            time.sleep(max(wait, int((getattr(e, "headers", None) or {}).get("Retry-After") or 0)))


def kept(name, make):
    file = os.path.join(CACHE, name + ".json")
    if not os.path.exists(file):
        os.makedirs(CACHE, exist_ok=True)
        made = make()
        with open(file, "w", encoding="utf8") as f:
            json.dump(made, f, ensure_ascii=False)
    with open(file, encoding="utf8") as f:
        return json.load(f)


def pages(titles):
    """The text of each article, by the title it was asked for. Kept as they come in, so a
    run that was stopped goes on where it was."""
    file = os.path.join(CACHE, "articles.json")
    found = {}
    if os.path.exists(file):
        with open(file, encoding="utf8") as f:
            found = json.load(f)
    left = sorted(set(titles) - set(found))
    for k in range(0, len(left), 40):
        some = left[k:k + 40]
        d = fetch(WIKI, dict(action="query", prop="revisions", rvprop="content", rvslots="main", format="json", formatversion=2, redirects=1, titles="|".join(some)))["query"]
        ways = {a["from"]: a["to"] for a in d.get("normalized", []) + d.get("redirects", [])}
        texts = {p["title"]: p["revisions"][0]["slots"]["main"]["content"] for p in d["pages"] if "revisions" in p}
        for t in some:
            end = t
            while end in ways:
                end = ways[end]
            found[t] = texts.get(end, "")
        with open(file, "w", encoding="utf8") as f:
            json.dump(found, f, ensure_ascii=False)
        print("articles left:", max(len(left) - k - 40, 0), flush=True)
        time.sleep(3)
    return {t: found[t] for t in titles}


def titles_by_id(ids):
    ask = ("SELECT ?id ?t WHERE { VALUES ?id {%s} ?p wdt:P3522 ?id. ?a schema:about ?p; schema:isPartOf <https://en.wikipedia.org/>; schema:name ?t }"
           % " ".join('"%s"' % i for i in ids))
    rows = fetch("https://query.wikidata.org/sparql", dict(query=ask, format="json"))["results"]["bindings"]
    return {r["id"]["value"]: r["t"]["value"] for r in rows}


def plain(cell):
    """A table cell without its links, notes and style."""
    cell = re.sub(r"<ref.*?(/>|</ref>)|<[^>]*>|\{\{[^{}]*\}\}|'''?", " ", cell, flags=re.S)
    cell = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", cell)
    return cell.split("|")[-1].strip()


def rows(text):
    for row in re.split(r"\n\|-", text):
        yield [plain(c) for c in re.split(r"\|\||\n\s*[|!]|!!", "\n" + row.split("\n", 1)[-1])[1:]]


def number(word):
    word = word.replace(",", "").replace("−", "-").replace("–", "-").replace("*", "").replace("+", "").strip()
    return float(word) if re.fullmatch(r"-?\d*\.?\d+", word) else None


def seasons(article):
    """What follows the league's name in the NHL rows of the three seasons."""
    at = article.find("Career statistics")
    out = []
    for cells in rows(article[at:] if at >= 0 else ""):
        when = next((s for s in SEASONS for c in cells[:2] if c.startswith(s)), None)
        league = next((i for i, c in enumerate(cells[:4]) if c in ("NHL", "National Hockey League")), None)
        if when and league is not None:
            out.append((when, [number(c) for c in cells[league + 1:]]))
    return out


def listed(article):
    """Articles of everybody in a team's tables, with the numbers it gives for him."""
    found = {}
    # Chicago's has no such table: its bench is rated on last season.
    part = re.search(r"^== *[^=\n]*stat[^=\n]*==\n(.*?)(?=^==[^=])", article, re.M | re.I | re.S)
    for row in re.split(r"\n\|-", part[1] if part else ""):
        row = re.sub(r"\[\[File:[^\]]*\]\]", "", row)
        name = re.search(r"\{\{\s*sort ?name\s*\|([^|}]*)\|([^|}]*)((?:\|[^}]*)?)\}\}", row, re.I)
        link = re.search(r"\[\[([^|\]]*)", row)
        if name:
            more = [p.strip() for p in name[3].split("|") if p.strip()]
            other = next((p for p in more if "=" not in p), None)
            kind = next((p.split("=")[1].strip() for p in more if p.startswith("dab")), None)
            title = other or f"{name[1].strip()} {name[2].strip()}" + (f" ({kind})" if kind else "")
        elif link:
            title = link[1].strip()
        else:
            continue
        found.setdefault(title, []).append([c for c in (number(w) for w in next(rows("x\n" + row.split("\n", 1)[-1]))) if c is not None])
    return found


def find(squad, others, man):
    """The article of a bench player, known by his numbers: in his team's table, or his whole season."""
    want = [float(v) for v in man[4:7]] if man[2] != "G" else [float(man[4]), float(man[5])]
    fits = []
    for title, tables in squad.items():
        season = [cells for when, cells in seasons(others.get(title, "")) if when == "2025–26"]
        if not season:
            continue
        if man[2] == "G":
            all_games = sum(c[0] or 0 for c in season)
            same = any(t and t[0] == want[0] and any(abs(v - want[1]) < 0.0001 for v in t) for t in tables)
            same = same or all_games == want[0] and any(v is not None and abs(v - want[1]) < 0.0011 for c in season for v in c)
        else:
            whole = [sum(c[k] or 0 for c in season) for k in range(3)] if all(len(c) > 2 for c in season) else []
            same = whole == want or any(t[:3] == want for t in tables)
        if same:
            fits.append(title)
    return fits[0] if len(fits) == 1 else None


# ---- sums ----

def spread(values):
    mean = sum(values) / len(values)
    wide = math.sqrt(sum((v - mean) ** 2 for v in values) / len(values)) or 1.0
    return [(v - mean) / wide for v in values]


def settle(values, count):
    """Whole numbers in range. The first `count` average MIDDLE, or every game would play differently."""
    shift = 0.0
    for _ in range(30):
        out = [max(LEAST, min(MOST, round(v + shift))) for v in values]
        shift += MIDDLE - sum(out[:count]) / count
    return out


def per_game(men, key):
    middle = sum(m[key] for m in men) / sum(m["games"] for m in men)
    return [(m[key] + middle * GAMES) / (m["games"] + GAMES) for m in men]


def against(men, values, count):
    """Standard deviations from the middle: partly of everybody, partly of his own position.
    Only the first `count` say where the middle is and how far apart people are."""
    def far(group):
        known = [values[i] for i in group if i < count]
        mean = sum(known) / len(known)
        wide = math.sqrt(sum((v - mean) ** 2 for v in known) / len(known))
        return {i: (values[i] - mean) / wide for i in group}
    everybody = far(range(len(men)))
    kinds = {}
    for back in (False, True):
        kinds |= far([i for i, m in enumerate(men) if m["back"] == back])
    return [(1 - OWN_KIND) * everybody[i] + OWN_KIND * kinds[i] for i in range(len(men))]


# ---- files ----

def ints(values):
    return "PackedInt32Array(%s)" % ", ".join(map(str, values))


def field(text, key):
    return re.search(r"^%s = \w+\((.*)\)$" % key, text, re.M).group(1)


def numbers(text, key):
    inside = field(text, key)
    return [int(v) for v in inside.split(",")] if inside.strip() else []


def tres(team):
    return os.path.join(ROOT, "data", "teams", team + ".tres")


def main():
    with open(os.path.join(ROOT, "tools", "league.json"), encoding="utf8") as f:
        league = json.load(f)
    with open(os.path.join(ROOT, "tools", "measured.json"), encoding="utf8") as f:
        measured = json.load(f)
    ids = {}
    who = kept("who", lambda: titles_by_id(league["names"]))
    articles = kept("pages", lambda: pages(who.values()))
    tables = kept("teams", lambda: {c: t for c, t in zip(CLUBS, map(pages([f"2025–26 {n} season" for n in CLUBS.values()]).get, [f"2025–26 {n} season" for n in CLUBS.values()]))})
    bench = {}
    with open(os.path.join(ROOT, "tools", "rosters.txt"), encoding="utf8") as f:
        for line in f:
            if "|" in line and not line.startswith("#"):
                bench[team].append(line.strip().split("|"))
            elif ":" in line and not line.startswith("#"):
                team = line.split(":")[0]
                bench[team] = []

    # Everybody in each team's own table, and which of them has a bench player's numbers.
    squads = {team: listed(tables[league["stands_for"][team]]) for team in bench}
    others = kept("bench", lambda: pages([t for squad in squads.values() for t in squad]))
    named = {f"{team}:{man[0]}": find(squads[team], others, man) for team, men in bench.items() for man in men}
    print("bench players without an article, rated on last season alone:", [k for k, t in named.items() if not t])

    joke = {(v): k for k, v in league["names"].items()}
    core, spare, keepers, texts = [], [], [], {}
    for team in sorted(bench):
        with open(tres(team), encoding="utf8") as f:
            texts[team] = f.read()
        names = re.findall(r'"([^"]*)"', field(texts[team], "player_names"))
        backs, lefts, worn = (numbers(texts[team], k) for k in ("backs", "lefties", "player_numbers"))
        last = {m[0]: m for m in bench[team]}
        for at, name in enumerate(names):
            m = dict(team=team, name=name, at=at, number=worn[at], back=at in backs, left=at in lefts, games=0.0, goals=0.0, assists=0.0, played=0)
            if name in joke and f"{team}:{name}" not in named:
                article = articles[who[joke[name]]]
            else:
                article = others.get(named.get(f"{team}:{name}") or "", "")
            found = seasons(article)
            if at >= len(names) - 2:
                # Games first, save percentage is the last below 1 before the playoffs.
                m["nights"], m["saved"] = 0.0, 0.0
                for when, cells in found:
                    share = [c for c in cells[:10] if c is not None and 0.7 < c < 1.0]
                    if cells and cells[0] and share:
                        m["nights"] += cells[0] * SEASONS[when]
                        m["saved"] += cells[0] * SEASONS[when] * share[0]
                        m["played"] += cells[0] if when == "2025–26" else 0
                if not m["nights"]:
                    line = last[name]
                    m["nights"], m["saved"], m["played"] = float(line[4]), float(line[4]) * float(line[5]), float(line[4])
                keepers.append(m)
                continue
            for when, cells in found:
                if len(cells) >= 3 and None not in cells[:3]:
                    for key, value in zip(("games", "goals", "assists"), cells):
                        m[key] += value * SEASONS[when]
            if not m["games"]:
                m["games"], m["goals"], m["assists"] = map(float, last[name][4:7])
            m["points"] = m["goals"] + m["assists"]
            m["kept"] = measured[f"{team}:{name}"]
            (core if at in range(len(names)) and f"{team}:{name}" not in named else spare).append(m)

    men, count = core + spare, len(core)
    assert count == 32 * CORE, count
    z = {k: against(men, per_game(men, k), count) for k in ("goals", "assists", "points")}
    made = [[0.0] * WIDE for _ in men]
    for i, m in enumerate(men):
        star = max(z["points"][i], 0.0)
        made[i][SHOOTING] = MIDDLE + ONE * (0.8 * z["goals"][i] + 0.2 * z["points"][i])
        made[i][PASSING] = MIDDLE + ONE * (0.8 * z["assists"][i] + 0.2 * z["points"][i])
        made[i][HANDS] = MIDDLE + ONE * z["points"][i]
        for k, v in zip((SPEED, CHECKING, STEALING), m["kept"]):
            made[i][k] = v + STAR[k] * star
    columns = [settle([row[k] for row in made], count) for k in range(WIDE)]
    for i, m in enumerate(men):
        m["skills"] = [c[i] for c in columns]

    middle = sum(m["saved"] for m in keepers) / sum(m["nights"] for m in keepers)
    first = [m for m in keepers if m["at"] == max(k["at"] for k in keepers if k["team"] == m["team"]) - 1]
    save = lambda m: (m["saved"] + middle * NIGHTS) / (m["nights"] + NIGHTS)
    known = [save(m) for m in first]
    mean = sum(known) / len(known)
    wide = math.sqrt(sum((v - mean) ** 2 for v in known) / len(known))
    keepers = first + [m for m in keepers if m not in first]
    good = settle([MIDDLE + KEEPER * (save(m) - mean) / wide for m in keepers], len(first))
    for m, v in zip(keepers, good):
        m["skills"] = [v, v, v]

    for team in sorted(bench):
        own = sorted((m for m in men if m["team"] == team), key=lambda m: m["at"])
        best = sorted(own, key=lambda m: (-sum(m["skills"]), -m["skills"][SHOOTING]))[:3]
        # The very best is third: created players take the first two places. Everybody else
        # stays where he was, and the man who loses his place takes the winner's.
        order = own[:]
        for place, man in zip((2, 0, 1), best):
            here = order.index(man)
            order[place], order[here] = order[here], order[place]
        goalies = sorted((m for m in keepers if m["team"] == team), key=lambda m: m["at"])
        everybody = order + goalies
        new = dict(player_names="PackedStringArray(%s)" % ", ".join('"%s"' % m["name"] for m in everybody),
                   player_numbers=ints(m["number"] for m in everybody),
                   lefties=ints(i for i, m in enumerate(order) if m["left"]), backs=ints(i for i, m in enumerate(order) if m["back"]),
                   skater_skills=ints(v for m in order for v in m["skills"]),
                   goalie_skills=ints(goalies[0]["skills"]), backup_skills=ints(goalies[1]["skills"]))
        if "--show" in sys.argv and team in sys.argv:
            for m in everybody:
                print("%-14s %s %s" % (m["name"], "D" if m["back"] else "F", m["skills"]))
        text = texts[team]
        for key, value in new.items():
            text = re.sub(r"^%s = .*$" % key, lambda _: f"{key} = {value}", text, flags=re.M)
        if "--dry" not in sys.argv:
            with open(tres(team), "w", encoding="utf8", newline="\n") as f:
                f.write(text)
    for m in sorted(men, key=lambda m: -sum(m["skills"]))[:45]:
        print("%5.1f %-11s %-14s %s" % (sum(m["skills"]) / WIDE, m["team"], m["name"], m["skills"]))
    print("goalies", [(m["name"], m["skills"][0]) for m in sorted(keepers, key=lambda m: -m["skills"][0])])


if __name__ == "__main__":
    main()
