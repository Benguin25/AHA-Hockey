# Progress

## Where things stand

- **Milestone 0 (setup): done.** Tests, screenshot tool and Windows export work.
- **Milestone 1 (skating and the puck): done.**
- **Milestone 2 (passing, goalies, one-timers): done.** Practice mode is choice 4 on the start screen.
- **Milestone 3 (full 3-on-3 game against the AI): built, waiting for Ben's playtest.**
- **Next:** Ben's notes on feel, then milestone 4 (sound, juice, menu, the keep-or-scrap decision).

## Commands

| What | How |
|---|---|
| Play | double-click `play.bat` |
| Tests | `powershell -ExecutionPolicy Bypass -File tools\test.ps1` |
| 40 AI-vs-AI games (about 2 minutes) | `powershell -ExecutionPolicy Bypass -File tools\ai_games.ps1 -Games 40 -Team0 pro -Team1 pro` |
| Screenshots (real game, fake keys and mouse) | `powershell -ExecutionPolicy Bypass -File tools\screenshots.ps1` |
| Build `build\ArcadeHockey.exe` | `powershell -ExecutionPolicy Bypass -File tools\export.ps1` |

## Decisions

- Team 0 attacks -z. The sim uses `Vector2(x, z)` on the ice and `Vector3` for the puck.
- The puck moves in steps of half its radius, so it cannot skip through posts or nets. Both a loose and a carried puck use the same collision code.
- A carried puck chases the blade. It comes loose if it falls too far behind, or on a hard bump into the boards or a net.
- With the puck the stick follows the cursor. Without it, the stick reaches for a loose puck nearby. Otherwise aiming behind you made you skate past the puck.
- In the attacking zone the cursor picks a spot on the net. The net counts as 2.2x bigger to the cursor (`net_aim_assist`) because it is small on screen. The green dot shows the real target.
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
- The F2 start screen stands in until the milestone 4 menu.
- Camera raised and pulled back for milestone 3 (height 8.5 to 12, distance 11.5 to 13, look ahead 7 to 5, puck pull 2.5 to 8, furthest back 38 to 40). The puck was off screen when defending.
- `tuning/*.tres` holds every value and the scripts hold none. A new ranged value in `sim_tuning.gd` or `camera_tuning.gd` appears in the F1 panel by itself.
- F1 Save writes to `tuning/` when started with `play.bat`. The exported exe cannot write inside itself, so it saves its own copy in Godot's user folder. That copy then wins over new values shipped in later builds.

## Measured

- Empty-net shots at the top corner, skating in: wrist 100% from 9 m and 91% from 20 m, slap 85% from 20 m.
- 60 fps at 1080p on an RTX 2060 Super.

- Pro vs Pro, 40 games: 4.6 goals per team, 82.9% saves, 69.7% passes completed, puck never still over 2.3 s, no crashes or bad numbers. 6 went to overtime, 1 tie.
- How those goals went in: wrist 51%, rebounds 24%, one-timers 19%, no shot (jammed or carried in) 4%, slap 1%. 78% from inside 6 m, 5% from beyond 10 m.
- 20 games each: All-Star beat Rookie 20-0, Pro beat Rookie 18-2, All-Star beat Pro 17-3.
- Pro goalie, set, perfect aim: best spot on the ice scores about 50% (6 m out). A cross-crease one-timer scores 54%, a straight wrist shot from the same spot 7%.

## Known issues

- All-Star vs Rookie is lopsided (about 10.7 goals to 1.8).
- The puck cannot leave the rink. High shots bounce off the air above the glass.
- AI defenders never block shots on purpose.
- Bindings are in one table (`game/local_input.gd`) but there is no menu to change them yet.

## Later (ideas, not built)

- Puck trail on hard shots.
