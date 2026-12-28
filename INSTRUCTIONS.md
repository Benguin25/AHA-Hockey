# INSTRUCTIONS: build order

Do these in the order they appear here: 0 to 4, then **8 (looks and sound)**, then 5, 6, 7 and 9. Ben's prompt says which milestones to build. Finish, test and commit each one before the next, then stop after the last one named so he can play it. When a prompt covers several milestones, do the "Ben checks" for all of them at the end.

Milestones 1 to 4 are the MVP. **Milestone 4 is the keep-or-scrap decision.** Use plain shapes and simple colours until then. No time goes into art before the game is fun.

---

## 0. Setup

- Install Godot 4.8 stable and Git from the command line if they are missing.
- Create the project, folders from `CLAUDE.md`, `PROGRESS.md` and `ASSETS.md`. Use the Git repo this folder is already in. If it isn't in one, run `git init`.
- Add a `.gitignore` before the first commit, covering `.godot/`, `build/`, `export_credentials.cfg` and `assets/private/`.
- Add the headless test runner, the screenshot tool, and one command that exports a Windows build.

**Done when:** an empty rink scene opens, a sample test passes, and the exported `.exe` runs.

## 1. Skating and the puck

- Full rink with boards, rounded corners, nets and lines.
- One skater on keyboard and mouse, end-to-end camera.
- Momentum, turning, stopping, sprint and stamina.
- Puck sliding, bouncing, lifting, hitting posts and going in the net. Pick it up, carry it, lose it.
- Wrist shots, slap shots and cursor aiming on an empty net.
- An on-screen tuning panel (F1) with sliders for speed, turning, friction, shot power and camera. A button saves the values to the tuning file.

**Tests:** puck never escapes the rink, fast shots always register as goals or posts, no invalid numbers after 10 simulated minutes of random input.

**Ben checks:** is just skating around and shooting already kind of fun?

## 2. Passing, goalies and one-timers

- Two AI teammates who get open. Passing with aim assist, pass-and-switch, one-timers, saucer passes.
- AI goalies at both ends, with saves, rebounds and covering the puck.
- Dekes and puck protection.
- Practice mode: you and two teammates against a goalie.

**Tests:** goalie save rates by shot type and distance make sense. A cross-crease one-timer scores clearly more often than a straight shot from the same distance. No single spot on the ice scores over 60%.

**Ben checks:** do passes and one-timers feel like Chell?

## 3. A real game against the AI

- 3-on-3 with full AI for both teams, on Rookie, Pro and All-Star.
- Poke checks, stick lifts, basic body checks, player switching on defence.
- Faceoffs, goals, clock, periods, sudden-death overtime. If overtime ends scoreless the game is a tie until the shootout exists.
- AI-vs-AI runner with the numbers from `CLAUDE.md`.

**Tests:** the `CLAUDE.md` targets are met over at least 40 games.

**Ben checks:** can he finish a full game without being bored or annoyed?

## 4. Make the core feel good, then decide

- Tune skating, passing, shooting, goalies and AI from Ben's notes.
- Add what makes it readable and punchy: basic sounds, ice spray, small camera shake, goal horn, stick and puck clarity.
- Minimal menu: play, difficulty, period length, controls, quit.
- Simple animated players if plain shapes are holding back the feel.

**Decision:** Ben plays at least five full games. If it is fun, continue. If not, spend one more round on tuning. If it still isn't fun, stop here.

## 8. Looks and sound (moved up: comes before 5)

Ben moved this ahead of online on 2026-12-25. It keeps its number so older notes still make sense.

Only visuals, animation, camera, UI and sound. `sim/` and the gameplay tuning do not change, and every existing test still passes.

**Step 1, the look:** finish one end of the rink (stands, crowd, glass, lighting, real ice) and two players. Send Ben screenshots from the gameplay camera. **Stop until he says yes.**

**Step 2, everything else,** one commit each, in this order:

1. Arena: full stands with a crowd that reacts, glass, benches, penalty boxes, scoreboard, made-up ads, lighting. No black void.
2. Ice: all markings, centre logo, reflections, skate marks that build up during a period.
3. Players and goalies: real proportions, detailed jerseys with names and numbers, full gear.
4. Animation (matters most): strides, leaning, crossovers, stops, backwards, stickhandling, shots, passes, pokes, checks, falls, saves, celebrations. No sliding feet, blade on the ice, hands on the stick.
5. Camera: tuned view, intro shot, faceoff framing, goal shot that can be skipped.
6. UI: one broadcast style everywhere. Hints and F1 text move to the pause menu, plus a short first-game tutorial.
7. Sound: full set, with a crowd that follows the game.

- Use the "Look reference" in `SPEC.md` section 14.
- One art style. Free assets only, logged in `ASSETS.md`.
- 60 frames a second at 1080p on Ben's PC. Low, medium and high graphics settings.
- Not yet: fights, breaking glass, replays, penalties, online.
- Every part: play the real game, screenshot it, compare with a modern NHL game, fix the worst things, at least three rounds.

## 5. Online with Zach

Build it in this order:

1. **Same PC:** two copies of the game connected with Godot's built-in ENet. Get versus and co-op working.
2. **Fake bad internet:** add a debug setting for delay, jitter and lost packets. Test at 60, 120 and 200 ms.
3. **Two houses:** connect Ben and Zach for real.

**Design**
- The host runs the sim. The joiner sends inputs every tick, including the last few in case some are lost.
- The host sends snapshots about 30 times a second. The joiner draws far-away players slightly in the past, interpolated, and close ones where they should be by now (see `PROGRESS.md`).
- The joiner predicts his own skater, then corrects smoothly when the host disagrees. The carried puck follows the predicted skater.
- Buttons like shoot and pass are sent as counters so a lost packet never eats a shot.
- Both games compare versions before joining.

**Getting through home routers, all free.** Try in this order and keep the first that works well:

| Option | Notes |
|---|---|
| Tailscale (free personal plan) with ENet | Both install a small app and join by address. Least code, so prove online play with this first. Check the current free plan limits |
| ENet with automatic port opening (UPnP, built into Godot) | No extra app. Many routers block it, and some internet providers make it impossible |
| Steam's networking through a free Godot plugin | Best long term if the game goes to Steam. Sources disagree on whether Valve's public test app ID (480) works for this without paying for your own, so test it for an hour before relying on it, and check the plugin supports Godot 4.8 |

**Tests:** 10 simulated minutes at 120 ms with 2% packet loss, no desync, no lost button presses. Disconnecting hands the skater to the AI.

**Ben checks:** a full versus game and a full co-op game with Zach, from different houses.

## 6. Rules and refs

- Penalties, refs, the box and power plays. Offside and icing with toggles. Shootout. **Built, along with 5-on-5.**
- Sliders and the Sim and Arcade presets. **Built.**

**Tests:** manpower is always correct after stacked penalties, goals on the power play and overtime.

## 7. The arcade layer

One at a time, each playable before the next. **All eight are built.** The sliders came with milestone 6:

1. Bigger hits with ragdolls
2. Automatic slow-motion replays with skip
3. Breaking glass
4. Players going over the boards and into the bench
5. Dirty plays: cross-checks, slashes, late hits
6. Shots that knock the goalie into the net
7. Injuries and bench replacements
8. Fights

Every one has to work online and obey the sliders. Physics for show can look different on each PC, but the result (who fell, where the puck went) must match.

## 9. Teams and created players

- 32 made-up teams with rosters.
- Player creator, usable online.

## 10. Be a Pro, full rosters and the opening (Ben's asks)

See `SPEC.md`, sections 11 and 12.

- 20 men on every team, and the name AHA Hockey 26.
- Be a Pro: a whole career can be played or simmed, from the tryout through the draft and several seasons.
- An opening of under 5 seconds that any key skips.

**Pass:** Ben plays a tryout and a few career games, and the shifts feel right.

## Later

5-on-5, two people on one PC, franchise, ranked, commentary, Steam or Epic release. Before any release: check every licence in `ASSETS.md` and the store's current fees.
