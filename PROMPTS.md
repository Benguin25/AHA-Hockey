# Prompts for Claude Code

Put `SPEC.md`, `CLAUDE.md`, `INSTRUCTIONS.md` and this file in your repo's main folder and open Claude Code there. Paste these in order. Play the game after each one. If something feels off, just tell Claude Code in your own words before moving on.

## Prompt 1: skating, puck and shooting

```
Read CLAUDE.md, SPEC.md and INSTRUCTIONS.md fully. Then build milestones 0 and 1.

If something would seriously change how you build this, ask me now, all at once. Otherwise pick sensible defaults and go.

I should end up with a game I can launch where I skate around a full rink with keyboard and mouse, carry the puck, and shoot on an empty net, with the camera behind my own net looking up the ice. Include the F1 tuning panel.

Before you tell me it's ready, run the tests, run the actual game, take screenshots and look at them. Fix what's wrong. Then tell me how to launch it and what to try.
```

## Prompt 2: a full game against the AI

```
Read PROGRESS.md, then build milestones 2 and 3, in that order. Test and commit milestone 2 before starting milestone 3.

I should end up with a full 3-on-3 game against the AI: passing, one-timers, goalies, checks, faceoffs, periods, overtime and three difficulty levels.

Run at least 40 AI-vs-AI games and keep tuning until the targets in CLAUDE.md are met. Look closely at how goals are scored and fix anything cheap. Then run the real game, check screenshots, and tell me how to launch it and what to try.
```

## Prompt 3: make it feel good

```
Read PROGRESS.md, then build milestone 4. This is the version I use to decide if the game is worth continuing.

Focus on feel: skating, passing, shooting, goalies and AI that play like Chell. Then add sounds, ice spray, camera shake, a goal horn, simple animated players and a basic menu. No fights, breaking glass or anything else from later milestones.

Rerun the tests and the 40 AI-vs-AI games, run the real game and check screenshots. Then give me a Windows build and tell me what to try.
```

## Prompt 4: online with Zach (only if the game is fun)

```
Read PROGRESS.md, then build milestone 5: online versus and co-op.

Get two copies working on this PC first, then test with fake lag and lost packets, then set it up so Zach can join me from his house. It has to be free.

When it's ready, give me a build I can send Zach and short numbered steps for both of us.
```
