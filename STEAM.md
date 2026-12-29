# If the game goes on Steam

Written 2026-12-29. The money and waiting times come from guides on the web, not from Valve's own pages, and the guides do not all agree. Check them at https://partner.steamgames.com/doc/gettingstarted before paying anything.

## Costs and waiting

- **$100 per game**, once. You get it back after the game has earned $1,000.
- A tax form and a bank account, checked by Valve. Up to a month.
- A wait between paying and releasing for a first game (guides say 21 or 30 days), a "coming soon" page that has been up for at least two weeks, and a review of the page and of the game (a few days each).
- Steam keeps 30% of sales.

## Must be fixed first, or it should not be sold

1. **Team and player names, numbers and skills.** The names are jokes on real teams and players, with their real jersey numbers, and the skills are worked out from real statistics. Free between friends that is one thing. Sold, it is a real legal risk. The safe way is made-up names, numbers and skills. The game reads them all from `data/teams/`, so it is a job in the data and not in the code. If you want to keep them, ask a lawyer first.
2. **"AHA".** Check that nobody owns the name for games. A US college hockey association uses the same letters.
3. **Every licence in `ASSETS.md`** read once more. The songs need their credits, which are in the game already. The Mixamo movements may be inside a sold game but never as loose files.
4. **AI.** Steam asks whether AI made any of what players see or hear, and shows the answer on the page. Answer it truthfully.

## Code changes

| What | How big |
|---|---|
| **Online through Steam.** Invites from the friends list, and no more router trouble: Steam passes the game along when two houses cannot reach each other. Goes in as one more transport in `net/`, the match itself does not change | Big: needs the free GodotSteam plugin and two real accounts to test |
| Start through Steam, and the name from Steam instead of the name box | Small |
| Shift+Tab overlay checked on top of the game | Small |
| Settings, careers and seasons in Steam's cloud. No code, only the save folder typed in on their site | Small |
| Achievements | Optional |
| Steam Deck: controllers work already. Needs a check of small text and speed | Medium |
| A signed `.exe`, so Windows does not warn. Not needed for games started through Steam | None |

## For the page

- Cover pictures in Steam's sizes, at least five screenshots of play, a trailer, a description, tags, an age rating form (say yes to fighting) and what PC it needs.
- What PC it needs has never been measured on a weak one.

## Order

Names first, then online through Steam, then the page. The page can be up and collecting wishlists long before the game is done.
