# SwiftQuest

## 0.15.3

- **Quest rewards that are upgrades now have a green arrow** on their icon, instead of the small green +. It's bigger and easier to spot, and the same arrow JunkMate 0.59.0 puts on upgrades in your bags. Tooltips and chat use it too.

## 0.15.2

- **Fixed: the controller's yellow arrow could float outside the window** when a list was scrolled with the mouse wheel or the scroll bar. The cursor now moves along to the nearest line you can see.

## 0.15.1

- **See which of your characters has a class quest waiting:** with AltGlance 0.29.0 or newer, its new Class quests page lists them for all your characters. Nothing changes without AltGlance.

## 0.15.0

- **New: Class quests.** See which quests your class can start now and at the next levels, who gives them and where, and which ones teach you a spell. It's the button at the top of the options.
- **Pick a quest to get the way there:** SwiftQuest puts a pin on your map. A quest you already have is followed instead, so the game's map shows where to go.
- **Only the next step is shown,** not the whole quest line. Finished quests leave the list by themselves.
- **Not for me** hides a quest you don't want to do. **Show hidden** brings it back.
- **At a level up, one line in chat says so when your class has new quests.**
- Works from start to finish with a controller: the D-pad moves, A shows the way. When a page opens, the cursor now goes straight onto it.
- The quest list comes from players, so a few quests may be missing or have the wrong place. If you find one, please tell me in a comment.
- New files: needs a full restart of the game (not just /reload).

## 0.14.2

- **With a controller, the message about enemy nameplates says where to turn them on:** the game's Options, then Nameplates. Before, it said to press V, a keyboard key.
- **Easier to find in the game's addon list:** it now sits under one heading with the other addons, Bizzal's Forever Toolkit.

## 0.14.1

- **With a controller, the options say how to do a quest by hand:** tick Paused first. Before, they said to hold Shift, which a controller can't do.
- The page with errors for a bug report says when something takes a keyboard, and that a screenshot of it helps just as much.

## 0.14.0

- **New: How to use.** One short page with pictures: what SwiftQuest does by itself, how to read a quest first, choosing a reward, and which quests it leaves to you. New players see it once, the first time they open the options. Everyone can open it with **How to use** at the top of the options, or `/swiftquest how`.
- **Your controller's own button names everywhere:** PlayStation and Nintendo controllers get their own button names in SwiftQuest's texts.
- New file: needs a full restart of the game (not just /reload).

## 0.13.1

- **The "+ Upgrade?" line isn't shown twice.** In AuctionMate's window (1.15.0 or newer), which says "For you: Better" itself, SwiftQuest leaves it out. Everywhere else it's as before.

## 0.13.0

- **With a controller, a line under the window says what each button does right now,** and changes as you move. The pictures match your controller: Cross and Circle on PlayStation, A and B on Xbox, Nintendo's own letters. They only show while the game's controller cursor is on the window.
- New file: needs a full restart of the game (not just /reload).

## 0.12.0

- Quest enemies are marked: a yellow ! with your progress (like 2/8) shows above the nameplate of every enemy a quest of yours still needs, such as the Skyhoppers for Bugged. It goes when the objective is done or the enemy dies. Needs enemy nameplates on (V); SwiftQuest says so once if they are off. Turn it off in the options or with /swiftquest marks. Needs a full game restart once (a new file).

## 0.11.2

- **B, A, X and Y no longer stop working after you close a window by touching the screen.** Back on the controller, the closed window still held them.

## 0.11.1

- Fixed an error on item tooltips just after login: a two-handed weapon was weighed against gear the game hadn't loaded yet. It now waits for it, and looks again.
- **Protection keeps its shield.** For a Protection warrior or paladin, a two-handed weapon (or anything else that takes the shield's place) is no longer marked as an upgrade.

## 0.11.0

- **Quest levels at quest givers:** each quest in a quest giver's list shows its level in front of its name, like **[23] The Defias Brotherhood**, colored the way the game colors quests (gray, green, yellow, orange, red), with **+** for an elite quest (**[30+]**). In the conversation window and in a quest giver's list of quests.
- The quest log and the quest tracker already show levels in this game, so they're left as they are.
- **"Show quest levels" in the options** (on to start with), or `/swiftquest levels`. Lists that are open change straight away.
- Under the hood: it only changes the text the game already shows, never the game's buttons themselves, so the controller's cursor and the game's own clicks work as before. A title that would need another line gets the room the game would give it, except in a fight, when the game's title is left as it was.

## 0.10.2

- The Options window widens to fit its longest line and grows taller when the hint at the bottom wraps (a bigger text size or a handheld's scaling no longer runs text off the window).
- With a controller, B closes the loot window again while one of SwiftQuest's windows is open (it used to close SwiftQuest's window and leave the loot up).
- Under the hood: the shared controller files (PadClose.lua, DPad.lua) are now the same in every addon of the suite.
- Under the hood: README refreshed: the options table has the quest-log room and reward-marking rows, the Controller section mentions the D-pad, and "More from this author" is up to date.
- Under the hood: when something inside the addon goes wrong, the error log keeps every answer the code was giving back (a function returning a gap, like 1, nil, 3, lost the 3).

## 0.10.1

- **Smoother on hover and at the reward window:** to say "Upgrade?", SwiftQuest compared each item with what you wear, and re-read your worn gear for every item (4-6 item tooltips built each time). It now reads your worn gear once and keeps it until you change gear, so each item costs one look of its own.

## 0.10.0

- **"Paused for this session" in the options:** a row at the top that pauses or resumes SwiftQuest, the same as the Pause key and `/swiftquest pause`. Ticked while it's paused, so you can always see.
- **The options window's title says "Paused"** while SwiftQuest is paused.
- **The hint at the bottom of the options fits:** it wraps onto two lines instead of running off the window.

## 0.9.5

- **If SwiftQuest stops after a problem, it now says how to start it again:** one line in chat, "Stopped after a problem (noted in /swiftquest errors). /reload to start it again." The problem is kept in **/swiftquest errors** for a bug report.
- **"Your quest log has ... left" only shows when there's a quest to take.** Before, it could show at any NPC you talked to, even one with no quests.
- **A group quest from a quest giver with just one quest is no longer skipped without a word:** chat says "<quest> is left to you (it's meant for a group)." once for each quest.
- The /swiftquest help now says the coin marks the reward that **sells for the most**.

## 0.9.4

- **Its page in the game's Options > AddOns is back:** the game refused to place the page's button (an error at every login), so the page wasn't listed. Fixed.

## 0.9.3

- **The controller cursor does less in the background:** it only looks the window over while a controller is in use, and once a second (not four times) while it stays on one button.
- **The shared controller fixes the other addons got on 4 Dec:** the game's yellow pointer is put away if it stays on screen after a window closes.

## 0.9.2

- **No more getting stuck on one quest:** when SwiftQuest opened a quest it then had to leave to you (one meant for a group, or a hand-in that costs money), talking to the quest giver again opened that same quest every time, and with a controller there was no way to reach their other quests. Now it says the quest is left to you and skips it for ten minutes, so you see the full list.
- **Smoother after a loading screen or a gear swap:** the upgrade verdicts (the + on JunkMate's bag slots and the tooltip line) are only worked out again when what you're wearing has really changed, instead of after every loading screen, which caused a stall the next time your bags were drawn. Errors from other addons cost less.

## 0.9.1

- **The button on the game's Settings page closes that window cleanly.** It now presses the Settings window's own Close button, as you would, instead of closing it from the addon. Closing it from an addon could leave the controller stuck afterwards.

## 0.9.0

- **The controller's D-pad moves through the window:** A presses, B closes, and the cursor goes where you look: Up and Down keep to the same column, Left and Right to the same row, and back the way you came returns you.

## 0.8.1

- A quest reward's tooltip no longer shows "+ Upgrade?" twice (the line for all items and the one for rewards both added it). Each line now goes on a tooltip once.

## 0.8.0

- **Upgrades everywhere, not just quest rewards:** hover any piece of gear (in your bags, the bank, a link) and its tooltip says "+ Upgrade? over your Flimsy Chain Bracers: +14 armor" when it would be one for the character you're playing, judged the same way as rewards (your spec, talents and the gear you have on). Gear you can't wear (wrong armor type, class or level) is never marked. With JunkMate, upgrades in your bags and bank get the same green **+** as on the reward window.

## 0.7.5

- **The reward line reads plainly:** "Worth most" only ever meant the price a vendor (or the auction house) pays, so it's now called that. The line puts the upgrade first and selling as a choice of its own, with every reward's price side by side: "Graystone Bracers looks like an upgrade (over your Flimsy Chain Bracers: +14 armor). If you'd rather sell one, Gardening Gloves sells for the most (23c; Graystone Bracers 15c)." When none is better than what you wear it says so, and when they all sell for the same, no coin is shown.

## 0.7.4

- **Your spec and talents count:** the talent tree with the most points (or the specialization the game reports) sets what the character wants: a Holy paladin's upgrade is Intellect, a Retribution one's Strength. Tanks (Protection, a reported tank spec) value Stamina and armor more, healers Spirit. The chat line says who it judged for: "Rewards for your Holy Paladin: ...". Before talents, the class and the gear worn decide.
- **Upgrades judged the same way for every class:** what a stat is worth now comes from the gear the character has on (wearing Strength, it wants Strength; wearing Intellect, it wants Intellect), so any class, spec or unusual build is judged by what it actually uses. The class is only a first guess while a character is still in starting gear.
- **Weapons:** damage per second counts (a lot for a fighter, less for a caster, a fair amount in the ranged slot, where a caster's wand goes). A two-hander is weighed against the weapon and shield or off-hand you'd take off, and an empty off hand only counts as free for a character that can wear two weapons.

## 0.7.3

- **Upgrades judged on what the item does for you:** the reward helper used to call anything with a higher item level an upgrade, so cloth with Intellect could be marked for a warrior over the mail it wears. Now it weighs armor plus the stats your class uses (Strength and Stamina for a warrior, Intellect and Spirit for a mage, and so on) against what you have on in that slot. The tooltip and the chat line say why: "over your Wrist Wraps: +1 armor, +1 Intellect", or "nothing worn there". Item level only decides when the game gives no stats.

## 0.7.2

- **Reward marks no longer cover the item names:** "Upgrade?" and "Worth most" were written across the reward buttons, which are narrow on a handheld, so they ran over the names. Now each choice gets a small badge on its icon (a green **+** for a likely upgrade, a gold **coin** for the one worth most), and the words, with the item levels, are in the item's tooltip. The line in chat says what the badges mean.

## 0.7.1

- **Every failure goes in the error log:** when a part of SwiftQuest runs into trouble and carries on (the ones it used to catch quietly), that's now noted in the error log too, with which part it was, as well as Lua errors. `/swiftquest errors` shows them; with your saved data shared, they can be read from either device.

## 0.7.0

- **Found a bug? Copy it:** when SwiftQuest hits a Lua error it now notes it (the last 25, repeats counted rather than repeated) and says so in chat once. `/swiftquest errors` lists them, `/swiftquest errors copy` opens them ready to copy into a comment on CurseForge or an issue on GitHub, and `/swiftquest errors clear` empties the log. The game's own error handling is unchanged.

## 0.6.2

- The reward helper finds JunkMate's auction prices even on the odd login where Forever gives an empty realm name (the same realm rule as JunkMate, AuctionMate and AltGlance).

## 0.6.1

- Works on non-English game clients too: group, dungeon, raid, PvP and elite quests are now recognized by the game's own quest type, not only by the English word in their tag, so "Skip group quests" works in any language. Nothing changes on an English client.

## 0.6.0

- **Stops near a full quest log:** with only two places left in your quest log, SwiftQuest stops accepting new quests (and says so once), so there's room for the ones you pick yourself. It still hands quests in, which makes room again, and then carries on. Untick "Keep two places free in the quest log" in the options, or `/swiftquest room`.

## 0.5.0

- **New: the reward helper.** When a quest offers a choice of rewards, SwiftQuest still never picks one, but it marks them on the reward window: **Upgrade?** on gear you can wear with a higher item level than what you have on there (or for an empty slot), and **Worth most** on the one that sells for the most (at a vendor, or at the auction house after its cut when JunkMate knows a price). One line in chat says the same with the numbers. Item level is a rough guide (stats matter too), hence the question mark.
- On by default; untick "Mark the best rewards" in the options, or `/swiftquest rewards`.

## 0.4.0

- **Fixed: low-level and repeatable quests were accepted** when a quest giver with just one quest opened it straight away (no list). The same checks now apply there.
- **Leaves group, dungeon, raid and elite quests to you** (new, on by default), so your quest log doesn't fill with quests you won't do solo. Switch it off in the options or with `/swiftquest group`.
- **Full bags at a turn-in:** if your bags have no room for the reward, SwiftQuest no longer tries (the game would only fail it). With JunkMate installed, JunkMate offers to make room; otherwise one chat line says how many slots you need.
- **Pause key:** Key Bindings > AddOns > SwiftQuest > "Pause or resume SwiftQuest" (a controller button works; holding Shift is awkward on a controller), or `/swiftquest pause`. Also a key to open the options.
- Listed in the game's own Options > AddOns. The options window remembers where you put it. A one-time line on first login says what SwiftQuest does. `/swiftquest debug` prints the version and settings for a bug report.

## 0.3.3

- **Controller:** when a fight starts, B goes straight back to its usual job, even with a SwiftQuest window open (it used to stay on closing the window until the fight ended). It closes the window again once the fight is over.

## 0.3.2

- **Controller:** the B button now closes SwiftQuest's window, like the X and Escape. While one is open, B closes it; once it is closed, B does whatever you have it set to again.

## 0.3.1

- First release on CurseForge. No changes to how the addon works.

## 0.3.0

- Reading quests aloud has been removed, with everything that came with it: the voices, the reading bar, the key bindings, the Listen button and the reading commands. SwiftQuest is back to accepting and handing in quests, and its saved reading settings are cleared away.

## 0.2.4

- "Read quests aloud" and "Wait for the reading before accepting" are now kept for each character, so a new character starts with them off. They were shared across the account, so turning reading on for one character turned it on for all. After updating, turn reading on again on each character you want it for. Voices, speed and volume are still shared.

## 0.2.3

- Fixed the real cause of quests being accepted before the reading ended: a safety timer left over from one sentence could cut the next one short. Each timer now belongs to its own piece of speech.
- The game's reports of when speech starts and ends turned out to be accurate, so they now drive the reading; the clock is only used if the game reports nothing, and slow speech is waited for.

## 0.2.2

- Fixed: with "Wait for the reading before accepting" on, quests were accepted while still being read. The game can report a piece of speech as finished when it has only passed it to Windows; such early reports are no longer believed, and only reports about SwiftQuest's own speech count.
- In that mode, choosing a quest from a conversation now waits for the greeting to be read too.
- `/swiftquest ttsdebug` shows the game's speech reports in chat.

## 0.2.1

- Voice names are shortened ("David" rather than "Microsoft David Desktop - English (United States)") so they fit in the options window.

## 0.2.0

- Reads quests aloud with the game's text to speech (off until you turn it on): the story and objectives when you pick a quest up, and what the quest giver says when you hand it in. The quest is still accepted at once and the reading carries on.
- A female voice for female quest givers and a male one for the rest, each chosen in the options, with speed and volume.
- "Wait for the reading before accepting", for hearing the story first.
- The quest giver's greeting is read before the quest.
- Gray and repeatable quests are not read while they are left to you.
- A bar with Skip and Stop while reading, key bindings for Stop, Skip and Replay, a Listen button in the quest log, and `/swiftquest read` for any quest in your log.
- Leaves the reading to Forever TTS if that addon is installed.

## 0.1.0

- First version.
