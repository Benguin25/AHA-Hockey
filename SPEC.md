# SPEC: AHA Hockey 26

What the game is. Build order is in `INSTRUCTIONS.md`. Working rules are in `CLAUDE.md`.

Items marked **[default]** were not chosen by Ben. They are starting values, so change them freely if playtesting says so.

## 1. The game in one line

EA NHL-style hockey on PC, pushed further: real passing, shooting and refs, but hits can shatter the glass, dump a guy over the bench, or get you thrown in the box with a slow-motion replay of exactly what you did.

- **Main reference:** EA's NHL series ("Chell"). When this spec doesn't cover something, do what NHL does.
- **Other reference:** the old Wii-era MLB game where you could truck the catcher at home plate.
- **Players:** Ben and Zach, each on his own PC, usually in different houses. Maybe Steam or Epic later.

## 2. What decides whether this lives

The MVP has to be **a good, solid hockey game that is fun to play**: skating, puck physics, passing, shooting and scoring that feel close to NHL. If that isn't fun, the project gets scrapped. Glass, fights, injuries and the rest come only after the core passes that test.

## 3. Hard constraints

- **$0.** Free tools, free assets, no paid servers, no paid licences. Money is only on the table if the game really heads to Steam or Epic.
- **AI builds everything.** Ben does not want to do editor work by hand.
- **No real NHL teams, players, logos or names,** and nothing copied from EA's games (code, art, audio, menus). Match how it plays, not its assets.
- Platform: Windows PC. Keyboard and mouse, or Xbox and PlayStation controllers, one or two of them.

## 4. Match rules

| Rule | Value |
|---|---|
| Skaters per side | 3-on-3 plus goalies, or 5-on-5 on a rink 4 m wider. Team size is a setting in data, never hard-coded |
| Periods | 3 periods of 4 minutes by default, adjustable |
| Tie | 3-on-3 sudden-death overtime, then a shootout |
| Overtime length | 1.5x the period length by default (4-minute periods give 6 minutes), adjustable |
| Shootout | 3 rounds each, then sudden death **[default]** |
| Goalies | Always AI |
| Clock | Stops on whistles **[default]** |
| Offside and icing | On in 5-on-5, off in 3-on-3, each with its own toggle, remembered separately (Ben's call) |

## 5. Presets and sliders

One ruleset with sliders from 0 to 100, like Chel. 50 is the normal game. The three presets are just saved slider positions, not separate code.

| Slider | Sim | Normal | Arcade |
|---|---|---|---|
| Hit power | 50 | 50 | 65 |
| Glass breaks | 25, almost never | 50, about 1 game in 8 | 65, about 1 game in 2 |
| Over the boards | 25 | 50 | 75 |
| Injuries | 25, and serious | 50 | 75, and silly |
| Goalie knockback | 25 | 50 | 75 |
| Game speed | 50 | 50 | 75 |
| Referees | 100 | 50 | 25 |

The rest (fights, skating, shots, passes, goalies and so on) stand at 50 in all three. Everything big **can happen in every preset**. The numbers are in `tuning/sliders.tres` and `tuning/preset_*.tres`. How often glass breaks is for a game with somebody playing (Ben's call): the computer hits less.

## 6. Camera

End-to-end. The camera sits behind and above your own net's end, and you attack **up** the screen, like NHL's default. Never a side or broadcast view during play.

- It follows the puck up and down the ice with light smoothing and shows the passing options ahead.
- Online versus, each player sees his own team attacking up the screen.
- Teams swap ends each period in the rules, but the view always flips so you still attack up **[default]**.

## 7. Controls

Keyboard and mouse. Every key and button can be changed on the Controls page (main menu and pause), except aiming, Escape, F1 and F11. A key that is already used can be swapped. The layout below is what it starts on **[default]**.

| Input | With the puck | Without the puck |
|---|---|---|
| WASD | Skate | Skate |
| Shift | Sprint (drains stamina) | Sprint |
| Mouse | Aim passes and shots | Aim checks and pokes |
| Left click | Tap for a wrist shot, hold and release for a slap shot | Body check |
| Right click | Pass toward the cursor, hold for harder | Switch player |
| Ctrl | Hold to skate backwards | Hold to skate backwards |
| Space | Quick deke to the side you steer | Poke check |
| Q | Toe drag | |
| C | Spin move | |
| E | Saucer pass: hold for a harder one, goes when you let go | Stick lift |
| F | Protect the puck | Accept a fight when you are asked |
| Holding left click as a pass arrives | One-timer | |
| Right click while your goalie holds the puck | He passes it. After 3 seconds he covers it | |
| Be a Pro only: right click | Pass, as always | Call for the puck |
| Be a Pro only: R | | Go to the bench for a change |
| Be a Pro only: Space on the bench | | Skip to your next shift |
| 1, 2, 3, 4 after your team scores | One of the four cellies you picked in Settings, from a grid of 12 pictures. Nothing pressed: a random one | |
| X | One-hand reach: long round your man on one hand | |
| G | Pull the goalie, or bring him back | The same |

**Shooting:** aim with the cursor and click. In the attacking zone the cursor picks a spot on the net. On a controller it is NHL's skill stick, below.

**Controller (Ben's call, like Chel):** Xbox and PlayStation, one each for up to four people at one PC. The screen shows the right button names, for whatever was touched last. The buttons can't be changed.

| Input | With the puck | Without the puck |
|---|---|---|
| Left stick | Skate, and aim passes and shots | Skate |
| Left stick click | Sprint while you hold it in | The same |
| Right stick back, then forward | Slap shot. Let go without pushing: he keeps the puck | |
| Right stick up | Wrist shot | Body check (also to the sides) |
| Right stick left or right | Carries the puck to that side by hand, forehand to backhand, as far as you push it. No automatic deke (Ben's call) | |
| RT / R2 | Pass, hold for harder | Switch player |
| RB / R1 | Saucer pass: hold for a harder one, goes when you let go | Poke check |
| A / X | Saucer pass | Stick lift |
| LB / L1 | Toe drag | |
| B / Circle | One-hand reach | |
| Y / Triangle | Protect the puck | Accept a fight |
| LT / L2 | Tap: spin move. Hold: skate backwards | Skate backwards |
| Right stick held back as a pass arrives | One-timer | |
| D-pad after a goal | Celly | |
| LB + View / L1 + touchpad (or Create) | Pull the goalie, or bring him back | The same |
| X / Square | New practice puck, or the bench in Be a Pro | |

**Two to four on one PC (Ben's call):** on one shared screen, with up to four controllers, one of which can be the keyboard and mouse. Any split works: one against one, two against two, one against three, or all on one team. Four on one team always play 5 on 5. Before the teams, every controller that is plugged in and the keyboard start in the middle, and each on a row of its own between the two teams, and each person pushes theirs to a side and back: people on two sides is versus, the same side is together, one alone plays the computer, the middle is not playing. Up and down pick the team, L1 and R1 (Q and E) the jersey, Square (Tab) a random team. In versus each side picks its own team at once, and anybody on a side picks and locks in for it. Everybody has a number and a colour: over his head, round his feet, and on his name and stamina in the corner. With three or four the picture moves further back when they are far apart. In versus the picture turns round every period, so everybody attacks up the screen part of the time **[default]**. Whoever attacks down the screen has the stick the other way round for shots: up to wind up, down to shoot. Hits are always right stick up. If a controller comes unplugged the game pauses, and the computer has that skater until one is back.

**End of a period (Ben's call):** the last ten seconds are counted down in big numbers with a beep each, tenths on the clock, then a horn, the words, and the table a moment later.

**Lost sticks and helmets (Ben's call):** a stick that flies off lies on the ice until he picks it up, or gets a new one at his bench. A helmet lies there until the next faceoff.

In a fight the right stick punches, RT blocks and RB grabs.

**One-timers:** always go on net in the attacking zone. The cursor's side of the net when the shot leaves picks the side, and pointing above the net goes high.

**Player switching:** works like NHL.
- When you pass, you control the receiver.
- On defence, the switch button gives you the skater closest to the puck.
- With several humans on a team, each takes whoever is closest, and two of them can never hold the same skater. If penalties leave fewer skaters than people, the spare one watches until a man is back (Ben's call).

## 8. How it should feel

Build these first and tune them the longest.

**Skating**
- Momentum matters. Quick starts, wide turns at top speed, hard stops with ice spray.
- Slightly slower with the puck. Sprint is a short burst, not a default.

**Puck**
- Slides far on ice, comes off the boards at believable angles, can be lifted, bounced, deflected and lost.
- Rebounds stay live. Posts ring and kick the puck out.
- Carrying it is a loose attachment to the stick, so it can be poked, knocked off by a hit or fumbled.

**Passing**
- Goes where the cursor points, with light aim assist toward an open teammate.
- Leads a moving receiver. Can be picked off if a defender is in the lane.
- Crisp. A pass across the ice should feel instant enough to set up a one-timer.

**Shooting**
- Wrist: quick and accurate. Slap: slow wind-up, hard, less accurate.
- Accuracy drops with distance, bad angles, pressure and being off balance.
- One-timers across the crease are the best way to beat a goalie.

**Goalies**
- Cut down the angle, track the puck with a small reaction delay, and slide side to side.
- Beaten by lateral movement, screens, deflections, rebounds and good placement. Not by luck, and not by one repeatable cheap shot.

**Pulling the goalie (Ben's call, same buttons as Chel)**
- He skates to the bench, and one more skater comes on when he is there. Pressed again, that skater goes off first and then the goalie comes back.
- Pulled by hand he stays off after a whistle, until he is called back, a goal, a new period or a penalty shot **[default]**.
- He also goes by himself, on both teams, while a penalty on the other team is coming or one of theirs is hurt and play goes on. Only once his own team has the puck, because then the whistle goes as soon as the others touch it. He is back for the faceoff.
- In Be a Pro only the coach decides, so only the automatic one **[default]**.

**Hitting**
- Outcome depends on closing speed, angle and whether the target saw it coming.
- Basic body checks that knock a player off the puck are in the MVP. The wild stuff comes later.

### Starting numbers [default]

Rink 60.96 x 25.91 m, corner radius 8.53 m, goal lines 3.35 m from the end boards, blue lines 22.86 m from the end boards. Net 1.83 x 1.22 m. Skating about 8.5 m/s cruising and 11 m/s sprinting. Passes 16 to 24 m/s. Wrist shots 24 to 32 m/s, slap shots 32 to 42 m/s.

Sizes can be cheated for fun or readability, for example a bigger puck or a smaller rink for 3-on-3.

## 9. AI

- Teammates get open, go to the net, cover for you and backcheck.
- Opponents forecheck, cover passing lanes, and pass and shoot like a team instead of all chasing the puck.
- Levels: **Rookie, Pro, All-Star**. They change reaction time, decisions and goalie quality. They must not cheat with impossible speed.

## 10. The arcade layer (after the core is proven)

**Big hits**
- Shatter the glass, from within about 6 m of it (Ben's call). Play stops, everybody leaves the ice and two men put in a new pane. A click skips it (Ben's call).
- Send a player over the boards or into the bench, only when he is hit right next to them (Ben's call).
- Knock a carrier flat, like trucking the catcher.
- Ragdoll on the biggest ones.

**Dirty plays**
- Fouls come from mistimed normal plays, with no extra buttons (Ben's call): a poke that catches his legs is tripping, a bad stick lift is hooking or a high stick, hitting a man without the puck is interference, a hit from behind is boarding, a long run-up is charging.
- Cross-checks and slashes are in: a check in the back without speed, and a poke that catches his hands.

**Refs and penalties**
- Real refs. Minor 2 minutes, major 5 **[default]**, scaled down to suit short periods.
- Power plays with real manpower changes. The penalised team plays a man short: 3-on-2 in 3-on-3 (Ben's call), 5-on-4 in 5-on-5.
- Ref strictness decides what gets called.

**Injuries**
- A big enough hit can put a player out for the rest of the game. A bench player replaces him. Play stops once his own team has the puck (Ben's call).
- Then he is taken off: half of them on a stretcher, the others helped off by two men (Ben's call). The crowd claps for him. No thumbs up: it looked mechanical (Ben's call). They never drop him in Sim, sometimes in Normal and mostly in Arcade (Ben: serious in Sim, funny in Arcade). 6 seconds, a click skips it.

**After the whistle**
- For about 3 seconds you can still hit people. Whether that is a penalty is a rule: never in Arcade, always in Sim, only the huge ones in Normal.

**Fights**
- Drop the gloves, both players must accept, simple punch, block and grab controls. Both get 5 minutes, and both teams stay at full strength. The winner's team gets a stamina boost **[default]**.
- You are asked during play, right after a huge or dirty hit, with 3 seconds to answer. Play goes on unless both accept (Ben's call). F accepts. Left click punches, holding right click blocks, Space grabs. A block beats a punch, a grab beats a block, a punch beats a grab **[default]**.
- A knockout: the last punch in slow motion (not online), his helmet flies, he drops, and the stretcher comes for him (Ben's call). The referee counts him out on the ice and a bell rings. He is out for the rest of the game, and in Be a Pro for 1 to 3 more.

**Over-the-top shots**
- A huge slap shot can knock the goalie back into the net or smash the glass.
- The puck can go over the glass or into a bench, and then there is a faceoff. In Sim, straight over the glass from your own end is a delay of game penalty (Ben's call).
- **Powerups are earned** (Ben, version 0.38; before that there were none). Hits, goals, saves and dekes fill a meter. Full gives one of five by chance, and a button uses it: mega slapshot, super speed, invincible, giant, tiny enemy goalie. On in Arcade, off in Normal and Sim, with a switch in the game settings.
- **Goofy stuff** (Ben, version 0.38). It happens at whistles, can be skipped and never decides a goal. The Chaos slider says how often: Sim 0, Normal now and then, Arcade a lot. Ambulance (rarely it runs him over and reverses), fire truck for a man on a hot streak, hats, hot dogs, trash at the referee, out of his skates, the referee beaten with a stick, Zamboni too early, a fan on the ice you can hit, T-shirt cannon, mascots fighting, a fight in the stands, giant signs, fans who jump far too high. Left out on purpose: helicopter, fighting fans in the stands.

**Replays**
- Pop up on their own after goals, huge hits and every penalty, which shows its name and who did it (Ben's call), in slow motion from a dramatic angle, with a big skip button. Never for a hit after the whistle that was not called, or for a knockout in a fight (Ben's calls). The last 30 seconds can be watched again from the pause menu and at the period end, with a free camera. Hits only when the whistle came within 15 seconds (Ben's call).
- Presses in the first second of a celebration do not skip it, and online it goes on for everybody until everybody skips, so all screens show the same pictures.
- Online, a replay ends early only when everybody skips, and the screen says who has **[default]**. Nobody waits more than 2.5 seconds for somebody whose connection is stuck, once the host has seen it.
- At a period end the hardest hit of the period plays first, with a skip button (Ben's call).
- Whoever flattens somebody may say something about it, in a speech bubble (Ben's call).

## 11. Teams and players

- A set of made-up teams with their own names, colours and rosters. 32 of them, jokes on every real team and player, with skills worked out from the real 2025-26 season (Ben's call). Every team has a full 20: four lines, three defence pairs and two goalies. The game is **AHA Hockey 26**, so the rosters stay as they were that season and need no updates (Ben's call).
- Create your own player: name, number, look, and a skill build.
- Created players can be used in local and online games.

## 12. Modes

**First**
1. Local: one human against the AI.
2. Online versus: up to four people on any split that fits (Ben's call), such as 2 on 2 or 3 on 1. The AI plays every other skater and both goalies.
3. Online co-op: up to four people on one team against the AI. Four on one side needs 5-on-5.

Under PLAY and online there are also:
- 1 v 1: turns on offense, AI goalies, no faceoffs or penalties. 20 seconds a turn, 5 turns each, then sudden death.
- Shootout: 3, 5 or 10 rounds. Pick each shooter, or always the best one left.
- Pond hockey: outdoors, 3 on 3 or 1 on 1, no rules, first to 5.

4. Season (Ben's call): 10, 20, 41 or 82 games with one team, then playoffs. The 32 teams, or a short season with just the 8 countries. Alone or online on one team. Play each game or let the computer work it out, one at a time, several, or up to a date.

5. Be a Pro (Ben's calls):
   - Make one player and play only him, 3-on-3 or 5-on-5, picked at the start. No switching. Right click without the puck calls for a pass.
   - Real shifts. The coach calls you when you are tired and you skate to the bench. You can go early. Staying out tires you and costs grade. On the bench you watch, or skip to your next shift.
   - A tryout game decides the draft: a better grade is a higher pick, and a joke team takes you.
   - You start well below average. Every game gives a grade and points for six skills. The coach sets goals each game.
   - Play badly for a while and you drop down the lines. Keep it up and you are traded or cut.
   - Contracts, joke story moments, and career stats season after season. No records.
   - A Stats page, kept through simmed games too. Most points in the regular season is the MVP.
   - Injuries cost real games and have silly names. You can ask for a trade, and good players get the A and then the C.

**The cup (Ben's ask):** winning the final, played or simmed, in Be a Pro or a season, ends with the team lifting our own trophy, a lap round the ice with it, and a team photo.

6. Tournament: just the playoffs. Pick clubs, countries or a mix. Alone, on one PC, or online on one team or with a team each.

7. Be a Ref: two computer teams, and you make the calls.
   - Skate behind the play and blow the whistle, or watch and judge each close play.
   - Penalties only, or offside and icing too.
   - A grade for right, wrong and missed calls. The crowd boos, players shout, and you can get flattened.
   - One game, or a career from the beer league to the Cup Final. Bad grades drop you, too many get you fired.

**Playoffs** are best of 1, 3, 5 or 7 with 4, 8 or 16 teams, in seasons and tournaments.

**Countries:** Canada, USA, Russia, Finland, Sweden, Czech Republic, Switzerland and Germany, with joke names, made of the joke players by the real player's country. Strong and weak like real life. In Be a Pro your country can call you up between seasons.

**Three stars (Ben's ask):** after the best moment of the game the three skate out one by one, third first. The first star throws his stick into the crowd.

**Opening:** every start of the game plays a slow-motion hit, seen from the front row: he flies over the glass and your head, the logo lands, and the fan beside you turns round with his hands on his head. Under 6 seconds. Any key or click skips it.

**Later:** franchise, ranked, unlocks, play-by-play commentary.

## 13. Online

- One player hosts from inside the game and up to three others join. No server to pay for.
- Everybody has one code. Pasting a friend's joins that friend, or invites them if you are in your own lobby. Whoever's lobby it is hosts.
- Friends you played with once are saved on your PC. You see who is online, and invite or join them with one press.
- Whenever something loads or connects, something turns on the screen.
- + Invite opens your friends over the main screen. Friends who are in wait on theirs, and see what the host points at. Then the rules (everybody sees them, the host changes them), then the sides. The host goes on when all are ready.
- They will be in different houses, so home routers are in the way. The connection method must be free and must be proven with a real two-house test. See `INSTRUCTIONS.md`, milestone 5.
- The host runs the real game. Every joining player's own skater must still respond instantly on his screen, and one bad connection must not slow anybody else.
- Target: feels good at 60 ms ping and stays playable at 120 ms **[default]**.
- If someone drops, the AI takes over his spot, and his game tries by itself to get him back into the same spot (Ben's call). Nobody waits for him. If the host leaves, the game is over for everybody.

## 14. Look and sound

- Mostly realistic proportions, like NHL. Going more stylized is fine wherever realism looks bad or takes too long.
- One consistent style beats a mix of mismatched free assets.
- Free models, animations and sounds from anywhere, as long as the licence allows use in a game that might be sold. Track every one in `ASSETS.md`.
- Sound: skates, sticks, puck on boards, posts, hits, glass, goal horn, whistle, a crowd that reacts.
- An arena announcer over the loudspeakers: goals, penalties, the three stars and the goofy stuff. No play-by-play.

### Look reference (loose guide, from Ben)

Ben shared an NHL 25 screenshot as roughly how the camera, graphics and on-ice previews should look. Use it for direction, not as something to copy: no real logos, names, sponsors, fonts or art. It is only in the private repo, at `assets/private/reference/nhl25-look.jpg` (git-ignored, because this repo is public).

**Camera**
- High and steep behind the play, looking down the ice. In the attacking zone, everything from outside the blue line to the end boards fits on screen.
- The net sits near the top of the screen. Players are small enough that all of them and both faceoff circles are visible at once.

**On-ice previews**
- A see-through red cone from the puck to the net shows where a shot would go. It is wide at the net end, so it also shows how accurate the shot is.
- A small target marker on the net shows the exact aim spot.
- A ring under your player, with a curved stamina bar on its lower edge and his name below it.
- The goalie has a small curved bar under him too.
- Short, faint button hints float near the player when a special move is available.
- Zone pressure in the screenshot is a large ring painted on the ice. Ben has not asked for that mechanic. It only shows the style: game information drawn on the ice instead of in menus.

**Graphics**
- Bright, slightly grey ice with skate scratches, snow, and soft reflections of the arena lights.
- Realistic player proportions, big jersey numbers and soft shadows. One team in dark jerseys and one in white unless the player picks otherwise, and never two that look alike, so they read instantly. Every team has a home, an away and a special jersey.
- Every home team has its own ice art, boards, seats, crowd colours, light and banners, and its own goal horn, so you can tell whose rink it is by eye and by ear. The building and the rink are the same everywhere, and the puck and lines stay easy to see. Clear glass, and a full crowd and benches close behind it.
- A ref on the ice (needed from milestone 6).

**Scoreboard**
- Compact, in the top left: team colours, short team names, score, shots on goal, clock and period in one strip.

## 15. Not in the MVP

5-on-5, fights, injuries, glass breaking, players over the boards, penalties, player creator, full replays, play-by-play commentary, ranked, franchise, Steam or Epic release.

## 16. Still undecided

- Whether 3-on-3 or 5-on-5 is the main mode long term. Decide after playing 3-on-3.
- Whether to add the flick-style shot.
- Whether normal games get line changes too. Only Be a Pro has them now.
