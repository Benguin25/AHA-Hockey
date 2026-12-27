# Assets

Every outside asset goes here before it is used: source link, licence, date.

## From outside

| Asset | Source | Licence | Date | Committed? |
|---|---|---|---|---|
| Human base mesh, body shapes and bone weights. Used for player faces (`skater.glb`, `goalie.glb`) and the crowd (`fans.glb`) | MakeHuman, https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data (`3dobjs/base.obj`, `targets/macrodetails`, `rigs/default*`) | CC0 1.0 for all bundled assets, see `LICENSE.md` section C there. Free for commercial use | 2026-12-25 | Only our finished models. The source files sit in `.tools/mh` |
| Barlow Condensed font (SemiBold, Bold, ExtraBold) | https://github.com/google/fonts/tree/main/ofl/barlowcondensed | SIL Open Font License 1.1. Fine inside a sold game, keep the licence file with it | 2026-12-25 | Yes, `assets/fonts/`, with `OFL-BarlowCondensed.txt` |
| Saira Condensed ExtraBold font | https://github.com/google/fonts/tree/main/ofl/sairacondensed | SIL Open Font License 1.1, same terms | 2026-12-25 | Yes, `assets/fonts/`, with `OFL-SairaCondensed.txt` |
| Motion-captured movements for fights, cellies and falls: Big Hit To Head (from a right punch), Center Block (high), Cheering (two fists pump), Combo Punch, Defeat (covering face), Defeated, Excited, Fall Flat, Falling Down, Fighting Idle (male, boxing stance), Fist Pump (high enthusiasm), Gangnam Style, Getting Up From Back, Getting Up From Stomach, Grab And Slam, Guitar Playing (a guitar), Head Hit (straight punch), Hit To Body (straight punch), Hit To Side Of Body, Jogging Stumble, Knocked Out (to back), Punching Hook (rear hand), Rallying, Soccer Tackle (running), Stumble Backwards, Stylish Flip, Uppercut (left), Victory | Adobe Mixamo, https://www.mixamo.com (search the names, X Bot, FBX Binary, With Skin, 30 fps) | Royalty free for personal and commercial projects, including video games, see https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html. The raw files must not be passed on | 2026-12-26 | No. The raw files sit in `assets/private/mixamo/`. `tools/bake_mocap.gd` turns them into `assets/mocap/*.res`, which is git-ignored too. Both only on Ben's PC. Without them the game uses its code-made moves |
| Numbers behind the lower half of each roster (fourth line, last two defence pairs, backup goalie): jersey numbers, shooting hands and 2025-26 counting statistics, typed into `tools/rosters.txt` | Wikipedia, the "2025–26 [team] season" page of each of the 32 teams, starting from https://en.wikipedia.org/wiki/2025%E2%80%9326_NHL_season, the team roster templates, and ten players' own pages for Chicago | Text is CC BY-SA 4.0, https://en.wikipedia.org/wiki/Wikipedia:Copyrights. Only facts were used, no text or tables copied, no real names kept | 2026-12-27 | Yes, `tools/rosters.txt`, with joke names only |

## Made for this game

| Asset | Made by |
|---|---|
| Sounds in `assets/audio/` | `tools/make_sounds.py` (pure maths, no samples) |
| Hockey gear, sticks and goalie gear in `assets/models/` | `tools/models/skater.py`, `goalie.py`, `stick.py` |
| Player faces in `assets/textures/faces/` (made-up men) and the shapes of their heads | `tools/models/faces.py`, on the MakeHuman base above |
| Jersey creases and weave (`cloth.png`, `knit.png`) | `tools/models/cloth.py` |
| Crowd poses and clothes | `tools/models/fans.py` |
| Ice wear, board and ice ads, ribbon messages and the AHA logo in `assets/textures/` | `tools/make_textures.py` |
| Team crests | Drawn in code (`tools/make_crests.py`). The team and player names are jokes on real ones, the logos are our own cartoons and copy nothing from a real team. The sponsors are made up |
| Special jerseys | Drawn in code by `game/shaders/kit.gdshader` |
| Skills in `data/teams/` | Our own sums (`tools/rate_league.py`) on statistics from the NHL's public web pages (api-web.nhle.com), read 2026-12-27. No names, pictures or tables from there are in the game. The lower half of each roster comes from `tools/fill_rosters.py` and the Wikipedia row above |
| Arenas of the 24 new teams in `assets/menu/rink_*.jpg` | Worked out from our own 8 photographs by `tools/tint_rinks.py` |
| Menu pictures in `assets/menu/` | Photographs of this game: `tools/menu_photos.tscn`, `tools/player_photos.tscn` and `tools/slider_photos.tscn` |
