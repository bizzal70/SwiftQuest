# SwiftQuest

Accepts quests and hands them in as soon as you talk to the quest giver. One addon, one repository: `bizzal70/SwiftQuest`.

## Workflow

- **No local `.git`.** GitHub holds all history. Publish with `tools\Publish.ps1 -Message "..."`, which uses a throwaway temp clone and runs the tests first.
- **Layout:** the addon's own files (`SwiftQuest.toc` and the Lua files) sit at the top of the project, because that is what the release packager expects. `tests/`, `tools/`, `media/` and `.github/` are development-only and are left out of the released zip by `.pkgmeta`.
- **Testing in game:** `tools\Link-Addon.ps1` junctions this folder into the client's `Interface\AddOns` as `SwiftQuest`. Edits are live after `/reload`; a new file or a TOC change needs a full client restart.
- **Client install:** `C:\Program Files (x86)\World of Warcraft\_forever_\` (`Wow.exe`, product `wowf`), the live client since launch (4 November 2026). The beta folder `_classic_beta_` was removed on 2026-11-02, and its saved data went with it.
- **Tests:** `python tests/run.py` runs the addon in real Lua 5.1 (the `lupa` pip package) against a fake WoW API in `tests/wow_stub.lua`, loading the files the TOC lists. The tests run before every publish and again on GitHub. They prove the addon's own logic only; whether the real client behaves like the stub can only be checked in game. Earlier bugs in sibling addons were wrong assumptions about the game that the fake shared, so anything that calls a game function runs under `pcall` and a surprise ends in a chat line, not an error box.
- **Releases:** a tag starting with `v` runs `.github/workflows/release.yml`, which uses the BigWigs packager (it recognises this client and builds `-forever.zip` as game version 1.60.1). CurseForge and Wago uploads are skipped until their project IDs are in the TOC and their tokens are in the repository secrets.
- **This repository may be made public.** Keep character names, account details and machine-specific paths out of it.

## How it works

- **0.4.0:** QUEST_DETAIL applies `Wanted(trivial, repeatable, group)` from `C_QuestLog.IsQuestTrivial / IsRepeatableQuest / GetQuestTagInfo(GetQuestID())` (tag name containing group/dungeon/raid/elite/pvp/heroic) or `GetSuggestedGroupNum() > 1`; all pcall'd, unknown = allowed. QUEST_COMPLETE checks `RoomForRewards` (free normal-bag slots vs rewards, counting stack room) and skips `GetQuestReward` when short (JunkMate's QUEST_COMPLETE offer takes over; without JunkMate one chat line). Pause: `ns.paused` (session), Bindings.xml SWIFTQUEST_PAUSE / SWIFTQUEST_OPTIONS. Settings canvas via `Settings.RegisterCanvasLayoutCategory` (pcall). One-time welcome (`db.welcomed`). Untested in game: the C_QuestLog calls on not-yet-accepted quests, and the Settings panel.

- Five events drive it: `GOSSIP_SHOW` (`C_GossipInfo.GetActiveQuests` / `GetAvailableQuests`, then `SelectActiveQuest` / `SelectAvailableQuest` by quest ID), `QUEST_GREETING` (`GetNumActiveQuests`, `GetActiveTitle`, `GetAvailableQuestInfo`, selected by index), `QUEST_DETAIL` (`AcceptQuest`, or `AcknowledgeAutoAcceptQuest` when `QuestGetAutoAccept` is true), `QUEST_PROGRESS` (`CompleteQuest` if `IsQuestCompletable` and `GetQuestMoneyToGet` is 0) and `QUEST_COMPLETE` (`GetQuestReward(1)` only when `GetNumQuestChoices` is 0 or 1).
- Finished quests are handed in before new ones are opened. One step is taken per event; the game's next event carries on from there.
- Shift held skips everything. Every handler runs under `pcall`; on the first failure it prints one line and stops acting for the session, because it presses buttons on the player's behalf.
- Not run in the real game when written (2026-10-13). Unverified: whether Forever lets an addon call the accept and complete functions without a click, and the field names in the gossip quest lists (`isComplete`, `isTrivial`, `repeatable`, `questID`).

## Other languages (0.6.1, 2026-11-28)

- `QuestKind` also calls a quest group when `tag.tagID` is in `GroupTagIDs()` (Enum.QuestTag Group/PvP/Raid/Dungeon/Heroic/Raid10/Raid25 when the client has them, else 1/41/62/81/85/88/89; original-game numbers, unverified on Forever) or `tag.isElite == true`. ADDED to the English `GROUP_WORDS` match, which stays, so English clients behave as before.

## Quest levels (0.11.0, 2026-12-10)

- `QuestLevels.lua`, `db.questLevels` (default on), `/swiftquest levels`, Options row. Read from Gethe/wow-ui-source branch `forever` (the client loads Mainline QuestMapFrame/QuestFrame/GossipFrame plus Camelot overrides). The quest log and objective tracker already show "[23+] Title" in the difficulty colour (Camelot `QuestUtilsOverrides.GetQuestTitlePrefix`), so only quest givers' lists get levels; the quest log hook (`QuestLogQuests_Update`) adds one only if the title lacks it.
- Hooks: `hooksecurefunc(GossipSharedAvailableQuestButtonMixin / GossipSharedActiveQuestButtonMixin, "Setup")` (Forever's button mixins call these by name; info.questLevel), `QuestFrameGreetingPanel:HookScript("OnShow")` + `hooksecurefunc("QuestFrameGreetingPanel_OnShow")` (pool `titleButtonPool`, `isActive`, `GetActiveLevel`/`GetAvailableLevel`, else `C_QuestLog.GetQuestDifficultyLevel`). Colour: `C_PlayerInfo.GetContentDifficultyQuestForPlayer` + `GetDifficultyColor`, else `GetQuestDifficultyColor`, else own rule. Elite: `C_QuestLog.IsEliteQuest`.
- Taint rules: only SetText on the game's font string; per-button state in a weak local table, never fields on game buttons; never calls the game's refresh functions; a longer title that wraps gets SetHeight (the game's own rule) out of combat only, else the game's text is put back; the quest log is never resized.

## Quest enemies (0.12.0, 2026-12-26)

- `QuestMobs.lua`, `db.questMobs` (default on), `/swiftquest marks`, Options row. On NAME_PLATE_UNIT_ADDED and (throttled 0.2 s) QUEST_LOG_UPDATE / UNIT_QUEST_LOG_CHANGED / QUEST_ACCEPTED / QUEST_REMOVED it reads `C_TooltipInfo.GetUnit(unit).lines` for type 8 (QuestObjective; Forever's TooltipDataRules uses `completed`), shows the first unfinished "x/y"; with no tooltip lines falls back to `C_QuestLog.UnitIsRelatedToActiveQuest` (mark, no number). Only attackable, living, non-player units. Own frame parented to `C_NamePlate.GetNamePlateForUnit(unit)` (GatherLog's glow method); nothing set on game frames. Forever's nameplates have no quest icons of their own (checked Blizzard_NamePlates on the forever branch). Needs `nameplateShowEnemies`; one chat tip a session when it's 0. Unverified in game: whether Forever's unit tooltip data has the objective lines.

## Quest log room (0.6.0, 2026-11-28)

- `ns.QuestLogFree()` = `C_QuestLog.GetMaxNumQuestsCanAccept()` (else MAX_QUESTS, else 20) minus the quest count (2nd return of `C_QuestLog.GetNumQuestLogEntries` or the old `GetNumQuestLogEntries`); nil when unknown. `ns.LogTooFull()` (db.keepLogRoom, default on) is true at 2 or fewer places and says so once until there's room; it gates accepting in GOSSIP_SHOW, QUEST_GREETING and QUEST_DETAIL, never hand-ins. `/swiftquest room`, Options row.

## Reward helper (0.5.0, 2026-11-28)

- `Rewards.lua`: on QUEST_COMPLETE with 2+ choices (independent of pause/Shift: it only marks), `ns.WeighRewards()` reads `GetQuestItemLink/Info("choice", i)` and `C_Item.GetItemInfo` (level 4th, equipLoc 9th, sell 11th); value = max(sell, JunkMateDB.auction[realm-faction].prices[id] x 0.95) x count; upgrade = usable gear whose item level beats the lowest worn in its slots (`GetInventoryItemLink`; an empty slot counts). Tags on `QuestInfoRewardsFrame.RewardButtons[i]` (or QuestInfoRewardsFrameQuestInfoItemN / QuestInfoItemN), cleared on QUEST_FINISHED; waits for GET_ITEM_INFO_RECEIVED when an item isn't loaded. Never calls GetQuestReward. `db.rewardHelper`, `/swiftquest rewards`, Options row.

## Client facts

Everything below, unless marked verified, comes from community sources during the beta (Warcraft Wiki, GitHub ports, fan guides), not from Blizzard docs. Builds change. Verify in game before relying on any of it.

- Local client was 1.60.1.70338 on 2026-10-11 (beta, `WowB.exe`); the live client is 1.60.1.70707 (2026-10-30, `_forever_\Wow.exe`). The TOC interface number for live is not yet confirmed; check `select(4, GetBuildInfo())` in game.
- TOC: `## Interface: 16001` (verified in game on build 70338).
- TOC flavor suffix is `_Forever.toc` or `_Camelot.toc`. The TOC `[Game]` variable expands to `Camelot`. Game type for `AllowLoadGameType` is `forever` / `camelot`.
- The client is Retail-based: Midnight 12.x API and UI architecture, not the Classic API. Port from Retail code.
- `WOW_PROJECT_ID` is `18` on build 70338 (verified in game 2026-10-11, along with interface 16001, by a starter addon since removed). Community guides written against earlier builds say it is 1 (`WOW_PROJECT_MAINLINE`); that is out of date, so Retail code gated on `WOW_PROJECT_ID == WOW_PROJECT_MAINLINE` will not run here. The name of the constant for 18 is not yet known. Prefer testing for the specific API you need over branching on either number.
- Lua 5.1: no `goto`, no `//`, no bitwise operators (use `bit.band` etc.), no `require`. The TOC is the module loader. Start files with `local addonName, ns = ...`.
- Removed globals: `GetItemInfo`, `GetSpellInfo`, `UnitAura`/`UnitBuff`/`UnitDebuff`, `GetTalentInfo`, `GetNumTalentTabs`, `CombatLogGetCurrentEventInfo`, `InterfaceOptionsFrame_OpenToCategory`. Use `C_Item`, `C_Spell`, `C_UnitAuras`, `C_Traits`, and the `Settings` API.
- `C_Spell.GetSpellInfo` returns a table. Item and spell data can be nil until cached.
- Registering an event that does not exist throws and aborts the file. Wrap speculative `RegisterEvent` calls in `pcall`.
- Secret values (Midnight combat restrictions) are active. In combat, `UnitHealth`, aura data, and some names and booleans can be secret: arithmetic, comparison, and printing fail. Guard with `issecretvalue`, and pass values straight to widgets (`StatusBar:SetValue`, `Cooldown:SetCooldownFromDurationObject`) instead of doing Lua math. Combat-log parsing is not available.
- Check `InCombatLockdown()` before touching protected frames and defer to `PLAYER_REGEN_ENABLED`.
- SavedVariables: initialise in `ADDON_LOADED`. Early beta builds reportedly wrote them but did not read them back; on build 70338 they are read back (confirmed in game 2026-10-11).
- Reading quests aloud (text to speech) was built in 0.2.0 to 0.2.4 and removed in 0.3.0 at the user's request. Do not add it back unless asked. What was learned about the game's speech API is in the 0.2.4 tag (Narrator.lua, CLAUDE.md).

## Controller B closes windows (2026-11-22)

- `ns.CloseWithPadB(window, name)` in PadClose.lua (first in the TOC): every window listed in `UISpecialFrames` also calls it. While the window is shown, `SetOverrideBinding(window, true, "PAD2", "CLICK <name>PadClose:LeftButton")` points the controller's B at an invisible, mouse-disabled button that hides it; `ClearOverrideBindings(window)` on hide. On PLAYER_REGEN_DISABLED (still allowed then) every override is cleared, so B is never borrowed in a fight; PLAYER_REGEN_ENABLED borrows it again for open windows. Any new window: add it to UISpecialFrames and call `ns.CloseWithPadB` right after. Not yet confirmed in game.

## Class quests (0.15.0)

- `ClassQuests.lua` is made by `tools/make_class_quests.py` from AllTheThings' WoW Forever database (MIT, the user's OK of 30 Dec 2026). Don't edit it by hand. The credit goes in the CurseForge description and README, not in the game.
- `Coming.lua` picks the next steps. `tests/test_coming.lua` plays all 90 class and race pairs to the end.
- `List.lua` is taken over from MacroKit's Look.lua; `DPad.lua` is the same file as MacroKit's.
