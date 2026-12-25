# Progress

## Where things stand

- **Milestone 0 (setup): done.** Tests, screenshot tool and Windows export work.
- **Milestone 1 (skating and the puck): done.**
- **Milestone 2 (passing, goalies, one-timers): done, waiting for Ben's playtest.**
- **Next:** milestone 3 (full game against the AI).

## Commands

| What | How |
|---|---|
| Play | double-click `play.bat` |
| Tests | `powershell -ExecutionPolicy Bypass -File tools\test.ps1` |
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
- R gives you a puck. It is a practice helper and not in the spec's controls.
- `tuning/*.tres` holds every value and the scripts hold none. A new ranged value in `sim_tuning.gd` or `camera_tuning.gd` appears in the F1 panel by itself.
- F1 Save writes to `tuning/` when started with `play.bat`. The exported exe cannot write inside itself, so it saves its own copy in Godot's user folder. That copy then wins over new values shipped in later builds.

## Measured

- Empty-net shots at the top corner, skating in: wrist 100% from 9 m and 91% from 20 m, slap 85% from 20 m.
- 60 fps at 1080p on an RTX 2060 Super.

## Known issues

- Bindings are in one table (`game/local_input.gd`) but there is no menu to change them yet.

## Later (ideas, not built)

- Puck trail on hard shots.
