# Assets

Every outside asset goes here before it is used: source link, licence, date.

## From outside

| Asset | Source | Licence | Date | Committed? |
|---|---|---|---|---|
| Human base mesh, body shapes and bone weights. Used for player faces (`skater.glb`, `goalie.glb`) and the crowd (`fans.glb`) | MakeHuman, https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data (`3dobjs/base.obj`, `targets/macrodetails`, `rigs/default*`) | CC0 1.0 for all bundled assets, see `LICENSE.md` section C there. Free for commercial use | 2026-12-25 | Only our finished models. The source files sit in `.tools/mh` |
| Barlow Condensed font (SemiBold, Bold, ExtraBold) | https://github.com/google/fonts/tree/main/ofl/barlowcondensed | SIL Open Font License 1.1. Fine inside a sold game, keep the licence file with it | 2026-12-25 | Yes, `assets/fonts/`, with `OFL-BarlowCondensed.txt` |
| Saira Condensed ExtraBold font | https://github.com/google/fonts/tree/main/ofl/sairacondensed | SIL Open Font License 1.1, same terms | 2026-12-25 | Yes, `assets/fonts/`, with `OFL-SairaCondensed.txt` |

## Made for this game

| Asset | Made by |
|---|---|
| Sounds in `assets/audio/` | `tools/make_sounds.py` (pure maths, no samples) |
| Hockey gear, sticks and goalie gear in `assets/models/` | `tools/models/skater.py`, `goalie.py`, `stick.py` |
| Player faces in `assets/textures/faces/` (made-up men) and the shapes of their heads | `tools/models/faces.py`, on the MakeHuman base above |
| Jersey creases and weave (`cloth.png`, `knit.png`) | `tools/models/cloth.py` |
| Crowd poses and clothes | `tools/models/fans.py` |
| Ice wear, board and ice ads, ribbon messages and the AHA logo in `assets/textures/` | `tools/make_textures.py` |
| Team crests | Drawn in code. The teams and sponsors are made up |
