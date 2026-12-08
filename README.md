# StuperCheck

Price checks from your **Auctionator** scans, right from chat. It's a WoW Forever addon and needs Auctionator installed.

## Use

**`!SC <item>`** or **`!PC <item>`** in chat posts the price there:

```
!SC Runecloth
[SC] [Runecloth]: 1s 35c (seen 3 days ago, 15,429 listed) - AH scanned 2 days ago (may be out of date)
```

The item name in the answer is a real, clickable **item link**. For random-enchant gear it links the exact version, such as `[Forest Buckler of the Bear]`.

**`/sc <item>`** checks privately, so only you see the answer.

What you can type after `!SC` or `!PC`:
- **An item name**, any capitalization: `!SC thorium ore`.
- **Part of a name**: `!SC leather` lists the matches with prices, shortest names first. Add more of the name to narrow it down.
- **Random-enchant gear**: `!SC Forest Buckler of the Bear` gives that exact version. Just `!SC Forest Buckler` lists how many versions you've scanned and the 3 cheapest.
- **An item link**: Shift-click an item into the chat box after `!SC`.

Each answer shows:
- a link to the item,
- the last scanned price,
- how long ago it was seen,
- the 7-day average when it differs from the last price,
- how many were listed,
- **when you last ran a full AH scan**, flagged "may be out of date" once it's older than 24 hours.

## Is my pricing out of date?

- **`!SC scan`** (or `!PC scan`) in chat, or **`/sc scan`**, shows exactly when you last ran a full scan, e.g. `Last full AH scan: Sat Dec 5, 7:06 PM (2 days ago) - prices may be out of date.`
- **When you open the auction house** with old data, StuperCheck reminds you to run a full scan from Auctionator's tab.
- `/sc stale <hours>` sets when prices count as old. The default is 24.
- `/sc scaninfo always | stale | off` sets whether answers show the scan note on every answer (the default), only when it's old, or never.

StuperCheck takes the scan time from when Auctionator finishes a full scan. Before you've run one with StuperCheck installed, it uses Auctionator's own record of when your last full scan started. If neither exists, it uses the newest day in your price data.

## Where it answers

| Where `!SC` / `!PC` is typed | Who asked | Answer |
|---|---|---|
| Guild, officer, party, raid, instance | You or anyone | Posted in the same channel |
| A whisper to you | Someone else | Whispered back to them |
| A whisper you send | You | Whispered to that person |
| Say, yell, Trade or other channels | You | Shown only to you, because addons can't post there |
| Say, yell, Trade or other channels | Someone else | Ignored |

- Answers are kept within chat's 255-character limit. Long lists drop items ("+3 more") rather than cutting a link in half.
- Answers start with `[SC]` and are posted about 0.2 seconds after the question. A burst of questions is spaced half a second apart.
- Your own questions are always answered, even repeats. If someone else asks the same item in the same place within 5 seconds, it's only answered once.

## Commands

| Command | What it does |
|---|---|
| `/sc <item>` | Private price check |
| `/sc` | Help and current settings |
| `/sc on` / `/sc off` | Turn `!SC` in chat on or off |
| `/sc others` | Toggle answering other people's `!SC` (on by default) |
| `/sc private` | Toggle private mode: your `!SC` answers show only to you, and other people's are ignored |
| `/sc scan` | When the AH was last fully scanned |
| `/sc stale <hours>` | When prices count as out of date (default 24) |
| `/sc scaninfo always\|stale\|off` | Scan note on every answer, only when old, or never |
| `/sc status` | How many items are indexed |
| `/sc reindex` | Rebuild the item-name index |

`/stupercheck` works too.

## How it works

- Prices come from **Auctionator's public API** and its price database for your realm, so they're whatever your last scans saw.
- Auctionator stores prices by item ID, not name. StuperCheck builds a name index of everything you've scanned:
  - The first time takes about a minute in the background.
  - The index is saved, so later logins are instant.
  - New items are added after each auction house visit.
- If you ask about an item while the index is still building, StuperCheck says so. Try again in a moment.

## Install

Copy the `StuperCheck` folder into `World of Warcraft\_forever_\Interface\AddOns\`, then fully restart the game.
