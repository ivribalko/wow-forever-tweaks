# Forever Tweaks reference

See the [README](README.md) for features and everyday controls.

## Before you play

- **Macros** — Save a copy of any macro that deliberately casts a lower spell rank. The addon removes explicit ranks from recognized spells, including in account macros shared across characters.
- **Auto-selling** — Check grey coin markers before opening a vendor. Marks apply to individual gear copies and to all matching stacks of non-gear items, including variants. Change marks under **Inventory → More** or press **Triangle** in your bags at a vendor. Newly marked junk sells on your next visit. Manual choices persist even if auction prices change.
- **Quick Wheels** — Releasing Share activates the last highlighted slot even after the stick returns to center. During assignment, press Circle to cancel. **Leave Party** takes effect without confirmation.

## Restoring settings

Run `/ftattack restore` on each affected character **before disabling the addon**. It restores unedited attack shortcuts as spells. Activate other stance bars so they can be restored too. Generated macros remain in storage, and you’ll need your own copy to recover custom spell ranks. Use `/ftattack on` to resume conversion.

After disabling the addon, use the following commands to restore the usual client settings. Skip the second world text command if the client doesn’t recognize it.

| Setting | Command |
| --- | --- |
| Floating XP and damage numbers | `/console WorldTextScale 1` |
| Alternate world text scale | `/console WorldTextScale_v2 1` |
| Touchpad cursor | `/console GamePadTouchCursorEnable 1` |
| Automatic buff popups | `/console GamepadShowAutoAuraTooltip 1` |

For missing Share or touchpad clicks, see [controller mapping recovery](tools/CONTROLLERS.md).

## Reading the indicators

- **Missing bank items** — Open the bank and let the tabs load. Away from the bank, counts use the last scan. Equipped items count toward both set checkmarks and **Have/Stack** totals.
- **Gear and quest reviews** — Let the quest log load, refresh the bank, then reload or log out to save a snapshot. A missing quest link or BiS label alone is never a reason to discard an item.
- **Quest counts** — Each marked quest counts once per zone. Only unaccepted quests with usable start locations appear. Completed quests are excluded. Low-level tracking removes the lower cutoff. The upper limit stays two levels above you. Drop locations are representative. Seasonal events, professions, reputation, and server restrictions can affect availability.
- **Camp buffs** — Matching relies on English tooltip titles. Unrelated objects with the same name can show the same advice.

## Gear and quest reviews

Compare the latest inventory and quest snapshots. Give each item a specific action, such as selling it, turning it in, or moving it to a named destination. Skip items the player should keep. Before recommending disposal, check for future quests, repeatable quests, and uses outside questing.

For mage advice and BiS updates, search Wowhead Forever, WoW Forever Progress, Endgame Tools, Timesaver, and The Forever Era for Arcane, Fire, and Frost. Review pre-raid and raid picks, alternatives, set bonuses, and encounter notes. Include strong picks supported by any one credible guide.

Look up missing items by exact name and Forever item ID. Check variants against in-game tooltips when available. Never recommend disenchanting an item solely because it lacks a BiS label.

## Native WoW UI integration and taint

A protected call can fail long after an addon changes shared UI state. For example, a map error on close can originate while building the filter menu. Start with the [Forever UI source](https://github.com/Gethe/wow-ui-source/tree/forever) and trace the interaction from panel creation through focus changes and dismissal.

- For controller hints, use `InputIconTextureFrameTemplate` with `SetInputKey`. Keep its native 24 × 24 size and allow room for the shadow. The template adjusts for padding in newer icons and follows controller changes. Fitting the raw atlas to the frame can make the symbol look too small.
- Prefer independent controls that read visibility and position. Keep addon state out of native menus, pin pools, and controller navigation. Preserve existing separation from native controls. Public APIs and secure hooks can still affect shared state. Trace and remove the source of taint. A `securecallfunction` wrapper cannot repair tainted state.
- Use the native setting to control automatic aura tooltips. Never read secret aura IDs or modify Blizzard aura queues from addon hooks.
- Inspect saved diagnostics from a source or alpha build. Isolate one integration at a time and reload between checks. Use bounded SavedVariables captures. Client taint logging can freeze or crash the game.
- Check the first open, selection, cancellation, close, and return to gameplay. For maps, try closing directly and again after using the filter. For rewards, check visibility with fullscreen menus disabled.
- Verify clicks separately from protected calls. A menu can dismiss before a control receives mouse-up.

### Group finder

**Closing the group finder can leave controller inputs unresponsive.** With the addon’s group finder shortcuts enabled, the player lost the ability to jump after closing the panel. Losing movement controls in combat can prevent escape and get your character killed.

The game blocked `SetPreferredGamepadInteractTarget` while restoring action bar controls. The stack did not identify which customization caused the failure. Keep the minimap search buttons and controller shortcuts removed and use the native group finder.

## Checking map data

Match the client build, continent, and floor using the [map assignments](https://wago.tools/db2/UiMapAssignment?build=1.60.1.71346). The same map ID can have different bounds across versions. Keep positions measured in Forever as they are. For older percentages, recover the world position using the original bounds first.

For a full-map assignment, convert world coordinates using the destination bounds.

- Horizontal percentage = `100 * (Region_4 - worldY) / (Region_4 - Region_1)`
- Vertical percentage = `100 * (Region_3 - worldX) / (Region_3 - Region_0)`

Cross-check each gate in game or against a second source. Distinguish the outdoor approach from the inner portal and check the marker at zone, continent, and world scale.

### Sources

- Quest counts, pins, and tracker locations require the [QuestieDB Forever release](https://github.com/Questie/QuestieDB/releases/latest) supporting [API contract 6](https://github.com/Questie/QuestieDB/blob/v1.1.15/docs/api.md). The full Questie addon is unnecessary.
- Level estimates use [Eastern Kingdoms](https://classicdb.ch/?zones=0), [Kalimdor](https://classicdb.ch/?zones=1), [reported launch zone and quest ranges](https://outputlag.com/guides/wow-forever-new-zones-by-level/), [client Group Finder range](https://endgametools.com/en/wow-forever/news/wow-forever-new-zones-map). Prefer live client ranges.
- Check entrances against the [Forever dungeon-location reference](https://github.com/callie-g/HandyNotes_DungeonLocations-classic/blob/main/forever.lua), [Group Finder names](https://wago.tools/db2/GroupFinderActivity?build=1.60.1.71346), [launch raid entrance table](https://wowforeverraid.com/).
- Multiple gates and map corrections — [Stratholme’s two gates](https://mmonster.co/wow-forever/guides/dungeons/stratholme-service-gate), [Dire Maul](https://www.foreverwiki.net/dungeons/dire-maul/), [Scarlet Monastery](https://wowfwiki.com/wiki/Scarlet_Monastery), [Naxxramas entrance triggers](https://wago.tools/db2/AreaTrigger?build=1.60.1.71346), [Stockades portal](https://mmonster.co/wow-forever/guides/dungeons/the-stockade).
- Outdoor approaches — [Hall of Thanes](https://www.warcrafttavern.com/forever/guides/hall-of-thanes), [Excavation Site: Wetlands](https://www.warcrafttavern.com/forever/guides/excavation-site-wetlands/), [City of Dalaran](https://www.warcrafttavern.com/forever/guides/city-of-dalaran), [The Drowned City](https://www.warcrafttavern.com/forever/guides/the-drowned-city), [Alcaz Prison](https://www.warcrafttavern.com/forever/guides/alcaz-island-prison), [Blackmaw Hold](https://www.warcrafttavern.com/forever/guides/blackmaw-hold/).
- Approximate approaches — [Krol'dok Stronghold](https://consolepcgaming.com/wow-forever-kroldok-stronghold-entrance-guide/), [The Shaper's Terrace](https://mmonster.co/wow-forever/guides/dungeons/shapers-terrace).

## Releases

Run the [QuestieDB updater](tools/update-questiedb.py) from the repository root before release checks. It refreshes the bundled Forever package from the verified upstream archive and checks the local installation. Review changes under `vendor/QuestieDB` and include them in the release commit.

```sh
python3 tools/update-questiedb.py --release
```

Keep debug logs, diagnostic code, related event registrations, and diagnostic SavedVariables declarations inside CurseForge alpha markers. Useful diagnostics can stay there after troubleshooting. Keep ordinary command responses and actionable player notices available in all builds.

Use [tag-only packaging](https://support.curseforge.com/support/solutions/articles/9000197281) with `MAJOR.MINOR.PATCH` for releases, `MAJOR.MINOR.PATCH-beta.NUMBER` for betas, and tags containing `alpha` for diagnostic builds.

The [CurseForge packaging settings](.pkgmeta) move the tracked QuestieDB folder to the ZIP root. Verify that both addon folders contain their own manifests and that QuestieDB includes its license and source information.

Before a release, check the packaged version, Forever compatibility label, and exclusion of diagnostics from beta and release builds. A raw source archive retains diagnostics and the version placeholder.
