# StuperCheck

Price checks from your **Auctionator** scans, right from chat. It's a WoW Forever addon and needs Auctionator installed.

## Use

**`!SC <item>`** in chat posts the price there:

```
!SC Runecloth
[StuperCheck] Runecloth: 1s 35c (seen 3 days ago, 15,429 listed)
```

**`/sc <item>`** checks privately, so only you see the answer.

What you can type after `!SC`:
- **An item name**, any capitalization: `!SC thorium ore`.
- **Part of a name**: `!SC leather` lists the matches with prices, shortest names first. Add more of the name to narrow it down.
- **Random-enchant gear**: `!SC Forest Buckler of the Bear` gives that exact version. Just `!SC Forest Buckler` lists how many versions you've scanned and the 3 cheapest.
- **An item link**: Shift-click an item into the chat box after `!SC`.

Each answer shows:
- the last scanned price,
- how long ago it was seen,
- the 7-day average when it differs from the last price,
- how many were listed.

## Where it answers

| Where `!SC` is typed | Who asked | Answer |
|---|---|---|
| Guild, officer, party, raid, instance | You or anyone | Posted in the same channel |
| A whisper to you | Someone else | Whispered back to them |
| A whisper you send | You | Whispered to that person |
| Say, yell, Trade or other channels | You | Shown only to you, because addons can't post there |
| Say, yell, Trade or other channels | Someone else | Ignored |

- Replies are spaced at least 1.5 seconds apart per channel.
- The same question in the same place within 20 seconds is only answered once.

## Commands

| Command | What it does |
|---|---|
| `/sc <item>` | Private price check |
| `/sc` | Help and current settings |
| `/sc on` / `/sc off` | Turn `!SC` in chat on or off |
| `/sc others` | Toggle answering other people's `!SC` (on by default) |
| `/sc private` | Toggle private mode: your `!SC` answers show only to you, and other people's are ignored |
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
