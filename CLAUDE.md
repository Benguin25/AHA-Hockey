# CLAUDE.md

**AHA Hockey**: arcade hockey game for Windows PC, modelled on EA's NHL series ("Chell") with bigger hits. Made in Godot by Ben, with you doing all the building.

- `SPEC.md`: what the game is. Read it before any gameplay work.
- `INSTRUCTIONS.md`: milestones and how to pass each one. Read the current milestone before starting.
- `PROGRESS.md`: where things stand. Read it first every session, update it last. Create it if missing.

## Working with Ben

- Ben does not write code or use the Godot editor. Do everything through files and the command line. If something truly needs him (a login, a download behind an account, a playtest), give him short numbered steps.
- Keep replies short. No praise, no restating what he said.
- **Build only the milestones Ben's prompt names**, in order. Finish, test and commit each one before starting the next. Then stop so he can play it.
- Don't add features those milestones don't list. Put ideas in `PROGRESS.md` under "Later".
- If a choice changes how the game plays, ask. If it is purely technical, decide and note it.
- When Ben says something feels wrong ("passes feel slow"), change tuning values first and code second. Tell him which values changed, from what to what.

## Hard rules

- **Spend nothing.** No paid tools, assets, plugins or servers.
- No real NHL names, logos or players. No assets or code taken from EA games.
- Every outside asset goes in `ASSETS.md` with its source link, licence and date before it is used. If the licence is unclear or bans commercial use, don't use it.
- **This repo is public.** Never commit passwords, keys, IP addresses or invite links. Never commit raw asset files whose licence bans redistributing them (Mixamo is one): keep those in `assets/private/`, which is git-ignored here and is its own private repo (`AHA-Hockey-private`, commit and push there too), and list them in `ASSETS.md` so they can be downloaded again.

## Tech

- **Godot 4.8 stable**, standard build (not .NET). Stay on 4.8.x unless Ben agrees to move. Your knowledge of 4.8 may be out of date, so check the official docs before relying on an API.
- **GDScript with static types everywhere.**
- Scenes and resources in text formats (`.tscn`, `.tres`) so you can edit them.
- Git from the first day. Small commits with clear messages. Tag each finished milestone.

## Architecture

1. **Simulation is separate from presentation.** `sim/` holds the rules, skaters, puck, goalies and AI. It never touches nodes, cameras, sound or input devices. `game/` reads the sim and draws it.
2. **Fixed 60 ticks a second** for the sim. Rendering interpolates between ticks.
3. **Everyone is driven by the same input struct**: local human, remote human or AI. The sim cannot tell them apart. This is what makes online possible later, so never break it.
4. **Gameplay movement is our own code**, not rigid bodies: skaters, puck, boards, sticks and saves. Use Godot's physics engine only for things that don't affect play, such as ragdolls, glass shards and flying helmets.
5. **The sim emits events** (`shot`, `save`, `hit`, `goal`, `penalty`). Sound, effects, replays and stats listen to them.
6. **All tuning lives in data**, in `tuning/*.tres`. No magic numbers in code. Presets (Sim, Arcade) are just tuning files.
7. **Team size is data.** Nothing may assume 3 skaters.
8. **All randomness goes through one seeded generator** in the sim, so any match can be replayed from its seed and inputs.
9. **Networking sits behind one small interface** (`host`, `join`, `send`, `receive`, `close`), so the connection method can be swapped without touching the game.

```
sim/        rules, skaters, puck, goalies, AI (no nodes)
game/       scenes, camera, animation, effects, audio, UI
net/        transport interface and implementations
tuning/     .tres values and presets
data/       teams, rosters
assets/     models, animations, textures, audio
tests/      headless tests and AI-vs-AI runs
tools/      build and screenshot scripts
```

## Checking your work

You can't feel the game, so measure it.

- **Tests:** `tests/` runs headless with `godot --headless`. Run them before every commit. Never commit with a failing test.
- **AI-vs-AI runs:** a headless script plays at least 40 full games at high speed and prints goals, shots, save percentage, passes completed, hits, longest time the puck sat still, crashes and invalid numbers. Run it after any change to physics, AI, goalies or tuning.
- **Goal breakdown:** the same script logs how each goal was scored (distance, shot type, how far the goalie was from the puck). Use it to find cheap goals and broken goalies.
- **Look at it:** run the real game, save screenshots, and open them after any visual change. Headless mode does not draw, so use a normal window for this.
- Never tell Ben something works unless you ran it. If you couldn't check it, say so.

### Starting targets (3-on-3, three 4-minute periods, Pro vs Pro)

| Measure | Target |
|---|---|
| Goals per team | 3 to 6 |
| Save percentage | 78 to 88% |
| Pass completion | 65 to 80% |
| Puck motionless during play | never over 3 seconds |
| All-Star beats Rookie | at least 85% of games |

Ben's opinion beats these numbers. If he says it is fun and a target disagrees, change the target.

### Known traps

- Goalies must move along the line from the puck to the middle of the net and come out to cut the angle. If they only match the puck's side-to-side position, they hug one post and leave the far side wide open on sharp-angle shots.
- Measure a goalie's reach as distance from the shot's path, not sideways distance at his depth. Otherwise angled shots go in far too often.
- Fast pucks can pass through goalies, posts and the goal line between ticks. Check the whole path travelled each tick, not just where the puck ends up.

## End of every session

1. Tests pass and the work is committed.
2. `PROGRESS.md` says what is done, what is next, known bugs and tuning changes.
3. Tell Ben what to try, in one to three lines.
