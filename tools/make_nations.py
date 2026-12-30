"""Writes the eight countries' teams into data/teams/nation_*.tres.

    python tools/make_nations.py

The men are the joke players of the 32 clubs, sorted by where the player behind the joke is
from, with the skills they have there. Countries with too few of them get made-up men.
Run it again after anything changed the clubs' rosters or skills.
"""
import os, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "teams")
WIDE = 6

# Six forwards and three defenders who play most (F F F D D F F F D), six more forwards,
# three more defenders, two goalies. "club:NAME", or a made-up man: "NAME number L/R rating".
MEN = {
"canada": """avalunch:MACKINNUGGET boilers:MCDIVOT shakes:CELERYBEANIE avalunch:MACARONI boilers:BUTCHARD knits:MARINATOR pigeons:CROSSEYED
 knits:KIDNEYSTONE stares:HARDLY canoedians:JACUZZI jetlags:SHEEPFULL pancakes:RAINHEART backhoes:BEDHEAD lightbulbs:POINTLESS bottlecaps:WILLSNORE
 jetlags:MORRISSNEEZE knits:THEADORABLE rings:DOUGHY bottlecaps:TOMBSTONE boos:BIDDINGTON""",
"usa": """leaks:MATTRESSES evileggs:HUGE knits:ICICLE mild:HUGEST jorts:WEARINSKI pancakes:TKACHUNK mild:MOLDY savers:THUMPSON brewins:MCAVOID
 stares:ROBBERTSON lightbulbs:PRETZEL canoedians:COFFEEFIELD jetlags:CORNER manmoths:KILLJOY hotwings:LURKIN
 cinnators:SANDALSON strangers:SOX mild:FIBBER jetlags:HELLOBUCK brewins:SWAMPMAN""",
"russia": """lightbulbs:COUCHEROV mild:KAPSNOOZOV rings:PANINI manmoths:SIRGOTCHA brewins:DOORSTOPOV candycanes:SVETCHUP avalunch:NACHOSHKIN jorts:MUNCHENKO
 strangers:GRAVYKOV bottlecaps:OVENCHICKEN canoedians:DEMIGOD fryers:MUNCHKOV boos:BUTTONEDVICH knits:DOORFRAME pigeons:CHINOOKOV
 jorts:PROVOLONE quacks:MINTYFRESH shakes:MUKLUK lightbulbs:VASELINSKIY strangers:CHESTERCAN""",
"finland": """stares:RANTALOT candycanes:AHOY stares:TAKEAHINTZ stares:HEISTCANNON pancakes:MICROLA avalunch:LEAKONEN pancakes:LAUNDRELL quacks:GRANDLOAN
 stares:LENTIL krackers:TOLVANILLA pancakes:LOOSETARINEN breadators:HAULAHOOP backhoes:TEARYVAINEN canoedians:KAPOWNEN coconuts:RATTY
 fryers:RESTLAINEN brewins:JOKEHARDER strangers:VACATIONEN savers:LUKEWARMEN breadators:SORROWS""",
"sweden": """leaks:NYLONDER breadators:FORKSBERG rings:KEMPTY savers:DAHLING lightbulbs:HEADMAN hotwings:RAYGUN evileggs:BRATWURST coconuts:PETTINGSSON
 pigeons:SNARLSSON strangers:ZIPLINEJAD mild:EKSAMPLE quacks:CARLSPOON avalunch:LANDESFROG brewins:LINDHOME shakes:EKLAIR
 pancakes:FROSTLING boilers:EGGHOLM brewins:LINDHOMIE mild:GUSTOFWIND cinnators:SKIDMARK""",
"czechia": """brewins:PASTASNACK avalunch:NECKLACE knits:HURTLE coconuts:HORNET quacks:GOUDA brewins:ZACHATTACK fryers:DEVOURAK stares:FAXMACHINE
 KNEDLICKY|44|L|69 POLKADOTTA|21|R|70 STROODLE|62|L|69 KOLACHEK|13|R|68 GOULASHEK|27|L|67 HOCKEYPUCEK|9|L|67 DUMPLIK|72|R|66
 BOUNCEK|5|L|69 CHECKBOOK|3|R|68 RUBBERCEK|77|L|67 quacks:DUSTALL fryers:VLADDER""",
"switzerland": """evileggs:HICCUPER evileggs:MIREMEIER rings:FAILA breadators:JOSTLY lightbulbs:LAWNMOSER boos:SUITOR jetlags:NEEDARIDER shakes:CRASHEV
 evileggs:SEAGULLTALER FONDUDE|16|L|70 TOBLERUNNER|8|R|70 YODELMANN|19|L|69 COOCOOCLOCK|12|R|68 RACLETTER|24|L|67 ALPENHORNER|61|R|67
 GRUYERELY|4|L|69 ARMYKNIFE|7|R|69 VAULTER|55|L|68 knits:SCHMEAR BANKERLI|1|L|72""",
"germany": """boilers:DRYCYCLE cinnators:STRUDEL manmoths:PETERPANKA hotwings:CIDER GESUNDHEIT|4|R|70 PRETZELMANN|9|L|71 KINDERGARTNR|17|R|70 AUTOBAHNER|11|L|70
 SCHNITZLER|7|L|70 LEDERHOSER|22|R|69 KRAUTLAND|15|L|68 WUNDERBAR|37|R|68 ZEPPELINO|47|L|67 DACHSHUND|91|R|67 GUMMIBEAR|28|L|66
 NEINDANKE|44|L|69 KAPUTT|3|R|68 WINTERTIRE|77|L|67 krackers:GRUBWORM SPATZLER|30|L|70""",
}
BACKS = [3, 4, 8, 15, 16, 17]
# A made-up man's skills round his rating: forwards, defenders. Speed, shooting, passing, hands, checking, stealing.
BASE = ((1, 2, 0, 2, -4, -1), (-1, -6, 1, -3, 6, 3))
LOOKS = "design main trim accent second pants helmet glove print edge".split()


def c(h, dark=1.0):
    v = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return "Color(%s, 1)" % ", ".join("%.4g" % (x ** 1.0 * dark) for x in v)


# city, nickname, three letters, then colours: main, trim, accent, pants, brand, glow; the special jersey;
# the rink: pattern size, paint, ice one, ice two, strength, crowd, banner.
TEAMS = {
"canada": ("Canuckia", "Eh Team", "CAN", "b3121f f0f2f5 141416 141416 c8182c ff5a5a", ("Sorry Night", 6, "141418 f0f2f5 c8182c 5a0a12 141418 f0f2f5 c8182c"), (4.0, 2, "ff9a9a", "d8242c", .36, 2, 4)),
"usa": ("United Skates", "Cheeseburgers", "USA", "12265c f0f2f5 b81a2c 12265c 1c3a9c 6f93f0", ("Extra Pickles", 9, "f0f2f5 12265c b81a2c d9dde6 b81a2c 12265c f0f2f5"), (4.2, 5, "9ab4ff", "d8404c", .34, 4, 0)),
"russia": ("Rushin'", "Bear Hugs", "RUS", "8f0d18 f0c860 f0f2f5 5c0810 b81424 ffb04a", ("Hibernation", 7, "dfe8f0 8f0d18 f0c860 a9bccd 8f0d18 8f0d18 f0c860"), (4.6, 6, "ffd08a", "c81c28", .34, 1, 1)),
"finland": ("Finishland", "Sauna Boys", "FIN", "f0f2f5 14469c 7fb2f0 14469c 1c5ac0 7fb8ff", ("Too Hot", 8, "24140c ff9a3c f0f2f5 a03408 24140c ff9a3c 24140c"), (3.6, 1, "b0d4ff", "2c6cd0", .36, 3, 2)),
"sweden": ("Sweeten", "Meatballs", "SWE", "f2c21c 14509c 0c2c5c 14509c d8a800 ffe066", ("Flat Pack", 11, "14509c f2c21c f0f2f5 0c3a78 f2c21c f2c21c 14509c"), (3.8, 0, "ffe58a", "3c7cd0", .32, 5, 3)),
"czechia": ("Czech Republick", "Bouncy Czechs", "CZE", "f0f2f5 b81a2c 1c3a7c 1c3a7c 2c4ca0 8aa4ff", ("Insufficient Funds", 14, "1c3a7c f0f2f5 b81a2c 14285a b81a2c f0f2f5 b81a2c"), (4.0, 7, "ff9a9a", "5c82e0", .34, 2, 1)),
"switzerland": ("Swisserland", "Holey Cheeses", "SUI", "c41a24 f0f2f5 f2c84a c41a24 d8242c ffd860", ("Fondue Pot", 10, "f2c84a c41a24 f0f2f5 c89a1c c41a24 f0f2f5 c41a24"), (3.4, 3, "ffe08a", "e05050", .36, 1, 4)),
"germany": ("Germanny", "Bratwursts", "GER", "1a1a1e f2c21c b81a2c 1a1a1e c89a10 ffd23c", ("Oktoberfeast", 13, "f0f2f5 3c82d0 1a1a1e 5c9ce0 3c2414 3c2414 1a1a1e"), (4.0, 5, "ffe58a", "d85050", .34, 4, 0)),
}


def clubs():
    found = {}
    for f in sorted(os.listdir(ROOT)):
        if not f.endswith(".tres") or f.startswith("nation_"):
            continue
        t = open(os.path.join(ROOT, f), encoding="utf-8").read()
        g = lambda key: re.search(r"^%s = \w+\((.*)\)$" % key, t, re.M).group(1)
        n = lambda key: [int(x) for x in g(key).split(",") if x.strip()]
        names, numbers, left, skills = re.findall(r'"([^"]*)"', g("player_names")), n("player_numbers"), n("lefties"), n("skater_skills")
        for i, name in enumerate(names):
            has = skills[i * WIDE:(i + 1) * WIDE] if i < 18 else n("goalie_skills" if i == 18 else "backup_skills")
            found["%s:%s" % (f[:-5], name)] = (name, numbers[i], i in left, has, "G" if i > 17 else "D" if i in n("backs") else "F")
    return found


def roster(words, known):
    names, numbers, left, skills, goalies = [], [], [], [], []
    for i, one in enumerate(words.split()):
        job = "G" if i > 17 else "D" if i in BACKS else "F"
        if "|" in one:
            name, number, hand, rating = one.split("|")
            number, rating = int(number), int(rating)
            has = [rating] * 3 if job == "G" else [rating + d for d in BASE[job == "D"]]
            shoots_left = hand == "L"
        else:
            name, number, shoots_left, has, was = known[one]
            assert was == job, "%s plays %s" % (one, was)
        while number in numbers:
            number = number % 98 + 1
        assert len(name) <= 12, name
        names.append(name); numbers.append(number)
        if shoots_left:
            left.append(i)
        (goalies if job == "G" else skills).append(has)
    assert len(names) == 20, len(names)
    # The best man stands third, like on the clubs: a player you make yourself takes the first place.
    # The two next to him are the best of the rest, because they start 3 on 3.
    was = [i in left for i in range(len(names))]
    for spot in (2, 0, 1):
        taken = {2: [], 0: [2], 1: [2, 0]}[spot]
        best = max((i for i in range(18) if i not in taken), key=lambda i: (sum(skills[i]), i == spot))
        for row in (names, numbers, skills, was):
            row[best], row[spot] = row[spot], row[best]
    return names, numbers, [i for i, on in enumerate(was) if on], sum(skills, []), goalies


def ints(v):
    return "PackedInt32Array(%s)" % ", ".join(map(str, v))


def main():
    known = clubs()
    for key, (city, nick, short, colours, special, rink) in TEAMS.items():
        main_c, trim, accent, pants, brand, glow = colours.split()
        title, design, own = special
        s_main, s_trim, s_accent, s_second, s_pants, s_helmet, s_glove = own.split()
        size, paint, one, two, strong, crowd, banner = rink
        names, numbers, left, skills, goalies = roster(MEN[key], known)
        light = sum(int(main_c[i:i + 2], 16) for i in (0, 2, 4)) > 380
        ink, edge = (pants, trim) if light else (trim, pants)
        s_light = sum(int(s_main[i:i + 2], 16) for i in (0, 2, 4)) > 380
        s_ink = s_trim if sum(int(s_trim[i:i + 2], 16) for i in (0, 2, 4)) < 380 or not s_light else "141418"
        file = "nation_" + key
        text = f'''[gd_resource type="Resource" script_class="TeamData" load_steps=8 format=3]

[ext_resource type="Script" path="res://data/team.gd" id="1"]
[ext_resource type="Texture2D" path="res://assets/textures/crest_{file}.png" id="2"]
[ext_resource type="Script" path="res://data/jersey.gd" id="3"]
[ext_resource type="Script" path="res://data/rink_look.gd" id="4"]
[ext_resource type="Texture2D" path="res://assets/textures/patterns/{file}.png" id="5"]

[sub_resource type="Resource" id="special"]
script = ExtResource("3")
title = "{title}"
design = {design}
main_colour = {c(s_main)}
trim_colour = {c(s_trim)}
accent_colour = {c(s_accent)}
second_colour = {c(s_second)}
pants_colour = {c(s_pants)}
helmet_colour = {c(s_helmet)}
glove_colour = {c(s_glove)}
print_colour = {c(s_ink)}
print_edge = {c("f0f2f5" if s_light else "141418")}

[sub_resource type="Resource" id="rink"]
script = ExtResource("4")
pattern = ExtResource("5")
pattern_size = {size}
paint = {paint}
ice_one = {c(one)}
ice_two = {c(two)}
ice_strength = {strong}
ring = {c(brand)}
ring_pattern = {c("f0f2f5")}
boards = Color(0.94, 0.94, 0.93, 1)
kick_plate = {c(two)}
ledge = {c(brand)}
panel = {c(brand)}
panel_pattern = {c("f0f2f5")}
seats = {c(brand, .06)}
shirt_one = {c(brand)}
shirt_two = {c("f0f2f5")}
crowd = {crowd}
walls = {c(brand, .03)}
steps = {c(two)}
stand_light = {c(one)}
stand_glow = 0.5
lamps = Color(1, 1, 1, 1)
banner = {banner}
banner_one = {c(brand)}
banner_two = {c("f0f2f5")}
horn = "res://assets/audio/horns/{file}.ogg"

[resource]
script = ExtResource("1")
city = "{city}"
nickname = "{nick}"
short_name = "{short}"
main_colour = {c(main_c)}
trim_colour = {c(trim)}
accent_colour = {c(accent)}
pants_colour = {c(pants)}
helmet_colour = {c(pants)}
glove_colour = {c(pants)}
print_colour = {c(ink)}
print_edge = {c(edge)}
brand_colour = {c(brand)}
glow_colour = {c(glow)}
crest = ExtResource("2")
special = SubResource("special")
rink = SubResource("rink")
goalie_skills = {ints(goalies[0])}
player_names = PackedStringArray({", ".join('"%s"' % n for n in names)})
player_numbers = {ints(numbers)}
lefties = {ints(left)}
backs = {ints(BACKS)}
skater_skills = {ints(skills)}
backup_skills = {ints(goalies[1])}
'''
        with open(os.path.join(ROOT, file + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print("%-12s %.1f skaters, %d in goal" % (key, sum(skills) / len(skills), goalies[0][0]))


if __name__ == "__main__":
    main()
