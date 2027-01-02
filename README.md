# SwiftQuest

Accepts quests and hands them in as soon as you talk to the quest giver. An addon for World of Warcraft: Forever (client 1.60.x).

## What it does

Talk to a quest giver and SwiftQuest does the clicking:

- **accepts** the quests they offer, and
- **hands in** the quests you have finished, straight through to the reward.

Hold **Shift** while talking to someone to do it all by hand that time, for instance when you want to read the quest. On a controller, set the **Pause** key instead (Key Bindings > AddOns > SwiftQuest), type `/swiftquest pause`, or tick **Paused for this session** at the top of the options. While it's paused, the options window's title says so.

If your bags are too full for a quest's reward, SwiftQuest doesn't try to hand it in (the game would only fail it); it says how much room you need. With [JunkMate](https://www.curseforge.com/wow/addons/junkmate) installed, JunkMate offers to make room and hands the quest in for you.

## What it will not do

- **Choose a reward for you.** A quest that offers a choice stops at the reward window.
- **Pay for a quest.** One that asks for money is left for you to confirm.
- **Pick up low-level (gray), repeatable, or group, dungeon, raid and elite quests**, unless you turn those on. Repeatable quests usually take items each time, and group quests fill your log with ones you won't do solo, so they are left alone by default.

## A full quest log

With only two places left in your quest log, SwiftQuest stops accepting new quests (it says so once), so there's room for the ones you pick yourself. It still hands quests in, which makes room, and then carries on. Turn it off in the options or with `/swiftquest room`.

## Reward choices

SwiftQuest never picks a reward for you, but when a quest offers a choice it marks them with a badge on the icon (the words are in the item's tooltip): a **green arrow** (Upgrade?) on gear that gives your class more than what you have on in that slot, judged on armor, weapon damage and the stats your character uses, from its spec (the talent tree with the most points: a Holy paladin wants Intellect, a tank Stamina and armor) and the gear it has on, the same way for every class (or for an empty slot), and a gold **coin** (Sells for most) on the one that sells for the most, for when you'd rather sell one, at a vendor or (with JunkMate's auction prices) at the auction house after its cut. A line in chat gives the numbers. Turn it off in the options or with `/swiftquest rewards`.

## Class quests

**Class quests: now and coming up**, the button at the top of the options (or `/swiftquest class`, or a key binding), lists the quests your class can start now and at the next levels:

- who gives each one and where, and which spell the quests teach you;
- press a row (**A** on a controller) and SwiftQuest puts a pin on your map;
- only the next step of a quest line is shown, and what you've finished leaves the list by itself: the game says what is finished;
- **Not for me** hides a quest and what follows it. **Show hidden** brings it back. This is kept for each character.

When a new level opens class quests, one line in chat says so. Quests that wait for an ordinary quest show up once that one is done. A few quests have no known place yet, and the page says so. A on a quest you already have makes the game follow it, so its map shows where to go.

Which quests there are, from what level and where they start comes from the WoW Forever database of the [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) addon, used under its MIT license (LICENSE-AllTheThings.txt).

## Quest levels

When a quest giver lists their quests, each one shows its level in front of its name, like **[23] The Defias Brotherhood**, in the color the game gives quests: gray (too low to be worth much), green, yellow, orange, red (too hard for now). A **+** means an elite quest, like **[30+]**. That's in the conversation window and in the quest giver's list of quests. The game's own quest log and quest tracker already show levels this way, so SwiftQuest leaves those alone. Turn it off in the options or with `/swiftquest levels`; lists that are open change straight away.

## Quest enemies

Enemies one of your quests still needs get a yellow **!** above their nameplate, with your progress, like **2/8**. When the objective is done, or the enemy dies, the mark goes. It needs the game's enemy nameplates on (the **V** key, or Options > Nameplates); if they're off, SwiftQuest says so once. Turn it off in the options or with `/swiftquest marks`.

## Options

Type `/swiftquest` (or `/squest`) to open the options, use the addon's entry in the minimap's addon list, find it in the game's **Options > AddOns**, or set a key for it in Key Bindings.

New here? **How to use**, at the top of the options (or `/swiftquest how`), is one short page with the few things to know. It shows by itself the first time a new player opens the options.

| Setting | Command |
|---|---|
| Accept quests when they are offered | `/swiftquest accept` |
| Hand in finished quests | `/swiftquest turnin` |
| Leave low-level (gray) quests to me | `/swiftquest lowlevel` |
| Leave repeatable quests to me | `/swiftquest repeatable` |
| Leave group, dungeon and elite quests to me | `/swiftquest group` |
| Keep two places free in the quest log (see above) | `/swiftquest room` |
| Mark the best rewards (never picks one; see above) | `/swiftquest rewards` |
| Show quest levels (colored by difficulty; see above) | `/swiftquest levels` |
| Mark quest enemies (a ! and your progress over their nameplate) | `/swiftquest marks` |
| Class quests: now and coming up | `/swiftquest class` (or a key binding) |
| Pause or resume for this session | `/swiftquest pause` (or a key binding, or the top row of the options) |

`/swiftquest debug` prints the version and settings, handy for a bug report.

## Controller

With the game's controller menus on, a line under the window says what each button does right now, with pictures that match your controller (Xbox, PlayStation or Nintendo). This page uses the Xbox names: on a PlayStation controller A is Cross, B is Circle, X is Square and Y is Triangle, and on a Nintendo one A and B, and X and Y, are the other way around.

With a game controller, the **D-pad** moves the game's cursor over the options' rows and **A** ticks or unticks the one it is on. The **B** button closes the SwiftQuest options, like the X and Escape do. While a window is open, B closes it; once it is closed, B goes back to whatever you have it set to. When a fight starts, B goes straight back to its usual job, even with the window open.

## Found a bug?

If something goes wrong, SwiftQuest notes the Lua error and says so in chat once. Type `/swiftquest errors` to see what it noted, or `/swiftquest errors copy` to open it ready to copy (Ctrl+C), then paste it into a comment on the addon's CurseForge page or an [issue on GitHub](https://github.com/bizzal70/SwiftQuest/issues). Read it first: it can name items or characters. `/swiftquest errors clear` empties the log.

## More from this author

Other small addons for World of Warcraft: Forever, all free:

- **[Bizzal's Forever Toolkit](https://www.curseforge.com/wow/addons/bizzals-forever-toolkit)** installs all of these at once with the CurseForge app, and shows in one window which you have, what each adds to the others, and when one needs updating.
- **[MailMate Forever](https://www.curseforge.com/wow/addons/mailmate-forever)** gives you a clean mail window: take everything in a press, and send to your own characters in a press.
- **[BagMate](https://www.curseforge.com/wow/addons/bagmate)** gives you a clean bank window and clean bags: move things in a press, put materials in all at once, and see what each of your characters keeps. Gear your SecondOpinion plan wants gets its own group.
- **[GatherLog](https://www.curseforge.com/wow/addons/gatherlog)** remembers ore, herbs, fishing pools, skinning spots, chests and rares across all your characters, and guides you back to the best spots.
- **[MouseTip](https://www.curseforge.com/wow/addons/mousetip)** shows tooltips at your mouse cursor, or in a corner of the screen when you use a controller.
- **[JunkMate](https://www.curseforge.com/wow/addons/junkmate)** sells junk and repairs at vendors, makes room for loot when your bags are full, and tidies your bank.
- **[AltGlance](https://www.curseforge.com/wow/addons/altglance)** shows all your characters at a glance: level, gold, rested and where you left them, with a profession planner that says what to send to whom.
- **[SessionRecap](https://www.curseforge.com/wow/addons/sessionrecap)** keeps a running tally of your play session: gold, experience per hour, quests, gathering and loot.
- **[MacroKit](https://www.curseforge.com/wow/addons/macrokit)** adds ready-made macros for your class and spec, for all nine classes, and never overwrites your own.
- **[ZoomPad](https://www.curseforge.com/wow/addons/zoompad)** puts big + and - buttons on screen that zoom the camera, made for handheld touchscreens like the Legion Go and Steam Deck.
- **[GamepadMacros](https://www.curseforge.com/wow/addons/gamepadmacros)** adds ready-made macros for controller players, on a PC or a handheld like the Legion Go or Steam Deck: heal yourself, use a quest item, eat and drink, save and wear gear, leave a group, emotes.
- **[FDR - Flight Data Recorder](https://www.curseforge.com/wow/addons/fdr-flight-data-recorder)** times every flight-master flight and counts your next one down to landing.
- **[AuctionMate](https://www.curseforge.com/wow/addons/auctionmate)** gives you a clean auction house window: what to price things at, shopping lists, and which of your auctions are undercut. With SecondOpinion, its Upgrades tab shows the gear for sale that your AI picked.
- **[TalentMate](https://www.curseforge.com/wow/addons/talentmate)** picks a leveling talent build for your class and the tree you want, from Forever community guides, and says which talent to take with each new point, and why.
- **[SecondOpinion](https://www.curseforge.com/wow/addons/secondopinion)** records your fights, shows what to fix first with the evidence, and writes a report your own AI (Claude, ChatGPT, any chat) can coach you from. Its plan picks your gear: first at the auction house with AuctionMate, and grouped first in your bags with BagMate.
- **[RangeShade](https://www.curseforge.com/wow/addons/rangeshade)** shades action buttons red when your target is out of range, and flashes them when they're ready again.
- **[CooldownMate](https://www.curseforge.com/wow/addons/cooldownmate)** shows only your abilities on cooldown, in one bar you can drag anywhere, with a countdown, and your missing buffs above it. It works with macros and in fights.

## Installing

Copy this folder into `World of Warcraft\_forever_\Interface\AddOns\` as `SwiftQuest`, restart the game, and enable SwiftQuest on the character select screen.

## Developing

- `tools\Link-Addon.ps1` links this folder into the game's AddOns folder, so edits are live after `/reload`.
- `python tests/run.py` runs the tests (`pip install lupa` once). They run the addon in real Lua 5.1 against a fake of the game's API.
- `tools\Publish.ps1 -Message "..."` runs the tests and pushes to GitHub. GitHub runs the tests again on every push.

## Releasing

`tools\Publish.ps1 -Message "Release x.y.z" -Tag vx.y.z` publishes and tags. The tag makes GitHub package the addon and attach the zip to a GitHub release.

To also upload to CurseForge and Wago, two things are needed once:

1. Create the project on each site, then add its ID to `SwiftQuest.toc`:
   `## X-Curse-Project-ID: 123456` and `## X-Wago-ID: abc123`.
2. Create an upload token on each site and add it to this repository's secrets (Settings, Secrets and variables, Actions) as `CF_API_KEY` and `WAGO_API_TOKEN`.

Before each release: raise `## Version:` in `SwiftQuest.toc` and add the version to `CHANGELOG.md`.

## License

MIT. See `LICENSE`.
