# Progress

## Where things stand

- **Milestone 0 (setup): done.** Tests, screenshot tool and Windows export work.
- **Milestone 1 (skating and the puck): done.**
- **Milestone 2 (passing, goalies, one-timers): done.** Practice mode is choice 4 on the start screen.
- **Milestone 3 (full 3-on-3 game against the AI): done.**
- **Milestone 4 (feel, sound, animation, menu): done.** Ben played it: skating, passing, shooting and physics are good. Keep the game.
- **Milestone 8 (looks and sound): in progress.** Ben moved it ahead of online.
  - Step 1 (one finished end of the rink and two finished players): **built, waiting for Ben's yes.** Only the end you attack has stands. Our own end is still bare and dark.
  - Step 2 (arena, ice, players, animation, camera, UI, sound): waits for Ben's yes on step 1.
- **Order from here:** 8, then 5 (online), 6 (rules and refs), 7 (arcade layer), 9 (teams and created players).

## Commands

| What | How |
|---|---|
| Play | double-click `play.bat` |
| Tests | `powershell -ExecutionPolicy Bypass -File tools\test.ps1` |
| 40 AI-vs-AI games (about 2 minutes) | `powershell -ExecutionPolicy Bypass -File tools\ai_games.ps1 -Games 40 -Team0 pro -Team1 pro` |
| Screenshots (real game, fake keys and mouse) | `powershell -ExecutionPolicy Bypass -File tools\screenshots.ps1` |
| Make the sounds again (needs Python with numpy) | `python tools\make_sounds.py` |
| Build `build\BarnBurner.exe` | `powershell -ExecutionPolicy Bypass -File tools\export.ps1` |
| Look screenshots with close-ups, plus drawing speed | `godot --path . --windowed --resolution 1920x1080 res://tools/look.tscn -- name 3` |
| Rebuild models (needs numpy, and the MakeHuman files from `ASSETS.md` in `.tools/mh`) | `python tools\models\skater.py`, also `goalie.py`, `stick.py`, `fans.py` |
| Rebuild textures (needs numpy, Pillow) | `python tools\make_textures.py` |

## Waiting on Ben

- **Try the new one-timers**, then say yes or no to the step 1 look. Step 2 has not started.
- **The name.** Ben picked Barn Burner. "Barnburners", also an arcade hockey game, is on Steam (In2itiv Gaming, 8 December 2026). Keep or change before anything is sold.

## Decisions

- Team 0 attacks -z. The sim uses `Vector2(x, z)` on the ice and `Vector3` for the puck.
- The puck moves in steps of half its radius, so it cannot skip through posts or nets. Both a loose and a carried puck use the same collision code.
- A carried puck chases the blade. It comes loose if it falls too far behind, or on a hard bump into the boards or a net.
- With the puck the stick follows the cursor. Without it, the stick reaches for a loose puck nearby. Otherwise aiming behind you made you skate past the puck.
- In the attacking zone the cursor picks a spot on the net. The net counts as 2.2x bigger to the cursor (`net_aim_assist`) because it is small on screen. The green dot shows the real target.
- One-timers in the attacking zone always aim on net (Ben's call). The cursor's side of the net on screen when the shot leaves picks the side, and above the net goes high. The normal shot error still applies. It lives in `game/` (`Aiming.one_timer_point`), so the sim and the AI are unchanged. `one_timer_inset` (0.3 m, F1 panel) is how far inside the posts it aims.
- The camera slides with the pass, so a still mouse can change sides of the net before the shot. The green dot shows the live target while shoot is held.
- Shots within 70 degrees of where you face have no accuracy penalty (`free_shot_angle`).
- Boards are drawn only from the inside so the near ones never hide play.
- Puck radius is 6 cm (real is 3.8) and it is drawn 1.5x bigger for readability.
- R gives you a puck, in practice only. It is not in the spec's controls.
- An empty input slot is played by the AI inside the sim, using the sim's one random generator. So a match replays exactly from its seed and the human inputs.
- `game/human_seat.gd` decides which skater a human controls. The sim does not know.
- Goalies are capsules (body, pads, two arms) that the puck really hits. Saves are never a dice roll. Difficulty changes his reaction, speed, positioning and reading of shots. What you see is exactly what stops pucks.
- The difficulty you pick is the opponents'. Your teammates and goalie always play at Pro.
- Skating speed is the same on every level.
- While your team has the puck, left click without it means one-timer. Otherwise it is a body check.
- Faceoffs: first centre to click after the drop wins it back to a teammate. Clicking early locks you out briefly.
- Teams do not swap ends between periods, because the view always flips so you could not tell.
- A goalie who holds the puck always means a faceoff.
- You cannot carry the puck into your own net. It stops on the line.
- Menu: Esc pauses. Difficulty, period length and sound level are remembered in Godot's user folder (`settings.cfg`).
- The horn is for our goals only. Theirs get a buzzer and a groan.
- All sounds are made by our own script, so there are no licences to track.
- Look (milestone 8): gear is sculpted by our own scripts as distance shapes, faces and fans come from the CC0 MakeHuman body. One source, so one style.
- Skaters and goalies share one 17-bone skeleton (`game/player_rig.gd`). Kits are painted by a shader from team data (`data/teams/*.tres`), so a new team needs no new textures.
- Teams are the Ironport Breakers (navy, sky blue) and the Redfall Stags (white, red). Placeholder names Ben can change.
- Lamp and board reflections in the ice are worked out in the ice shader, not by screen-space reflections. Cheaper, and never flickers.
- `tools/screenshots.ps1` reports a low fps now because each picture takes about 0.6 s to save. Trust `tools/look.tscn`.
- Players are animated by code from the sim state (`game/skater_view.gd`): no animation files. The blade is always drawn where the sim says it is.
- A shoot or pass press up to 0.3 s before a pass arrives still counts (one-timer or one-touch pass). While a pass is on its way to you, right click no longer switches player.
- Defenders who back up without sprinting turn to face the puck, like Chell. Sprinting always skates forwards. It is slightly slower (88%).
- Camera (Ben asked for it): follows the puck 88%, your skater 12% (`puck_share`). Your skater only holds the view back when the puck is over 5 m further up the ice than he is, and the puck always wins if both cannot fit. It stops short of the far boards so the whole attacking zone stays in view.
- `tuning/*.tres` holds every value and the scripts hold none. A new ranged value in `sim_tuning.gd` or `camera_tuning.gd` appears in the F1 panel by itself.
- F1 Save writes to `tuning/` when started with `play.bat`. The exported exe cannot write inside itself, so it saves its own copy in Godot's user folder. That copy then wins over new values shipped in later builds.

## Milestone 4 tuning changes

| What | From | To |
|---|---|---|
| Hard stop (`stop_deceleration`) | 17 | 20 |
| Acceleration | 15 | 16 |
| Softest pass (`pass_speed_min`) | 18 | 20 |
| AI: chance needed to shoot (`shot_threshold`) | 0.05 | 0.07 |
| AI: holds the puck before passing (`settle_time`) | 0.7 s | 1.0 s |
| AI: fear of a bad pass (`turnover_cost`) | 0.4 | 0.5 |
| AI: likes setting up one-timers (`one_timer_value`) | 0.25 | 0.32 |
| Pro pokes / checks per second | 1.2 / 0.9 | 0.9 / 0.75 |
| Pro goalie reaction | 0.165 s | 0.158 s |
| Pro goalie reading of the play | 0.7 | 0.8 |
| Pro goalie speed / hands | 6.0 / 4.0 | 6.5 / 4.4 |
| Pro goalie misjudging shots / position | 0.10 / 0.17 m | 0.085 / 0.15 m |

Rookie and All-Star moved the same way. Why: the AI played pinball. The puck changed teams every 1.5 s and 45% of shots came from over 12 m. With better shots being taken, goalies had to get better too.

## Measured

- Milestone 8 step 1, 1080p, RTX 2060 Super: steady 60 fps with vsync (99% of frames under 20 ms). With vsync off 130 to 250 fps. Occasional single slow frame (34 to 91 ms), not traced yet.
- 56 to 60 fps at 1080p on an RTX 2060 Super, while also saving screenshots.
- In the scripted run of the real game, the puck and your skater were on screen in every frame.
- Pro vs Pro, 40 games: 4.3 goals per team, 80.7% saves, 70.0% passes completed, puck never still over 2.5 s, no crashes or bad numbers. 5 went to overtime, 1 tie.
- Flow: 1.9 s per possession (was 1.5), puck loose 18% of play (was 25%), 24% of shots from over 12 m (was 45%), 42 shots per team (was 53). The "was" possession, loose and distance numbers are from a 20-game run after early presses and backward skating went in, before the AI changes.
- How goals went in: wrist 62%, rebounds 20%, one-timers 11%, no shot (jammed or carried in) 6%, slap 1%. 83% from inside 6 m, 2% from beyond 10 m.
- 20 games: All-Star beat Rookie 20-0.
- Pro goalie, set, perfect aim: best spot on the ice scores about 50% (6 m out). A cross-crease one-timer scores 56%, a straight wrist shot from the same spot 7%.
- Assisted one-timers, 600 test shots from all over the zone: 93% on net. The rest miss through normal shot error.

## Known issues

- Animation is still the milestone 4 set on the new bodies: feet slide, some poses look like sitting. That is step 2, part 4.
- The crowd only fidgets. It does not react to play yet.
- All-Star vs Rookie is lopsided (10.2 goals to 1.3).
- The puck cannot leave the rink. High shots bounce off the air above the glass.
- AI defenders never block shots on purpose.
- Bindings are in one table (`game/local_input.gd`). The menu shows the controls but cannot change them yet.
- Nobody on this side can hear: the sounds were only checked by loudness and by playing without errors. Ben's ears decide.

## Later (ideas, not built)

- Changing the controls in the menu.
- See-through shot cone from the look reference in `SPEC.md` section 14.
- Goal light, skate marks left in the ice.
