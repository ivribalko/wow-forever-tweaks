# Forever Tweaks

Forever Tweaks is a World of Warcraft Forever addon for players who use a controller, a mouse, or both. It puts common actions within reach and helps you decide where to quest, which gear to keep, and what to sell.

## Highlights

- Use items, spells, and macros from three customizable Quick Wheels.
- See what’s left to do in each zone and find a group from the quest tracker.
- Protect favorite gear from accidental sales and disenchanting through the addon.
- Track threat, enemy immunities, and active buffs without opening another panel.

## Features

### Controller shortcuts

- Hold **Share**, aim with the right stick, and release to use a slot. Switch wheels with **L1** or **R1**.
- Assign shortcuts from **Bind**. Use **Triangle** to move them and **Square** to remove them.
- Check tooltips, cooldowns, remaining uses, and reagent counts on the wheel. Choose equipment when applying an enchantment.
- The main wheel follows your tracked quest item. The left wheel includes **Leave Party**, which acts immediately. Mages start with travel spells on the right wheel.
- Turn with the camera while moving or using autorun. Controller menus show tooltips, and you can inspect buffs manually.

### Quests and travel

- With QuestieDB, the tracker follows local objectives and turn-ins by level and restores quests when you return.
- Outside combat, the tracker selects the nearest watched objective or turn-in and switches when another is over 20% closer. A manual selection lasts until completion or a zone change.
- Enable **Show Available Quests** to see the level range and quest count in the upper left of zone maps. Hover over a **!** to see quests sorted by type, then level and name.
- Maps show Normal, Escort, Timed, Elite, Dungeon, Raid, Class, and Legendary quests by default. **Include Other Quests** adds War Effort supplies and signets, invasions, Darkmoon Faire introductions, seasonal events, and donations. All PvP quests require this option, including dungeon and raid quests tagged PvP.
- The Elite icon recommends bringing a group. Group quests remain visible without a separate Group icon.
- Level brackets show quest type icons, including boots for escort quests and a blue **?** for repeatable quests. Hover over **Show Available Quests** or **Include Other Quests** for each icon key. Normal quests have no icon.
- Map markers, lists, and counts exclude accepted quests and locked follow-ups.
- Continent and zone maps show non-trivial quests up to two levels above you. Enable low-level quests to include trivial quests. Hover over a continent **!** to see the zone’s list.
- Find flight points, dungeon entrances, and raid entrances. Dim flight points are undiscovered.
- Click the eye beside **Quests** to search for groups in your zone.
- A gold coin marks the reward choices worth the most at a vendor.

### Bags, banks, and selling

- Equipped gear gets a favorite star. Change it for each copy under **Inventory → More**.
- Use **More** to mark sellable non-gear items for auto-sale. A yellow quest border or quest marker blocks the sale.
- Use **More** to disenchant gear or decipher mage scrolls.
- A grey coin marks items that sell when you visit a vendor. Favorite stars take priority.
- With [Auctionator](https://www.curseforge.com/wow/addons/auctionator), eligible consumables and reagents can be marked automatically when auction prices are at most 120% of vendor value.
- Press **R3** to tidy bags or **Square** to deposit a stack in the open bank.
- Switch auction tabs with **L1/R1**. In Auctionator, select items with the D-pad and post with **Square**.
- On 8-hour Auctionator listings, a hint suggests 24 hours and a higher unit price when the 24-hour deposit is at most 1 silver per stack and 1% of the buyout.

### Gear and professions

- Item tooltips show stack limits, totals across bags and banks, and which set pieces you own.
- Compare loot rolls and crafted items with equipped gear. Hover over nearby players in your faction to see their average item level.
- **BiS** marks gear worth considering for mages, including alternatives for all three specs.
- Check when Tailoring and Enchanting recipes change difficulty. Camp tooltips explain buff duration and conflicts.
- The addon saves gear, inventory, talents, and quest progress for later review.

### Combat and spells

- Watch the target portrait for threat, damage, misses, parries, and signs of immunity.
- Check buff timers on food, elixirs, and weapon oils in bags, on action bars, and on the wheels.
- Action bars show compact cooldowns. Spells and macros use the highest learned rank.
- Attack macros select a living enemy when needed and start autoattacks in combat. Use `/ftattack restore` to switch unedited generated actions back to spells.
- Start a macro with `/run FTmute(0.5)` to silence spoken and on-screen errors for half a second.

### Chat and interface

- Switch chat channels with **D-pad Up/Down** while keeping your draft. **Back** discards it.
- Chat expands while typing and fades when idle. Copy web links and follow group messages in the **Instance** tab.
- Reloading restores recent messages and whisper tabs. The addon stays quiet except for automatic sale notices.
- Track earned and rested XP around your level. Frames and action bars fade outside combat.
- The addon requests longer camera and nameplate ranges and hides beta feedback prompts.
- Reload below the minimap or hold both bumpers and triggers together.

## Getting started

Extract both `ForeverTweaks` and `QuestieDB` from the CurseForge release ZIP into `Interface/AddOns` and enable both at character selection.

Only the quest tracker, map quest icons, and quest counts need QuestieDB. Auctionator is optional.

When running from source, copy [QuestieDB](vendor/QuestieDB/) beside Forever Tweaks in `Interface/AddOns` or run the updater from the repository root. It uses the standard macOS Forever AddOns folder by default. Pass a different AddOns folder as the first argument if needed.

```sh
python3 tools/update-questiedb.py
```

**Before playing**, note that the addon edits action bars and macros, disables touchpad cursor control, and hides floating world text, including damage numbers. Some changes persist after disabling the addon.

See the [reference](Reference.md) for controls, settings, restoration instructions, known limitations, and troubleshooting.

## Architecture

- [ForeverTweaks.toc](ForeverTweaks.toc) sets the load order. [ForeverTweaks.lua](src/core/ForeverTweaks.lua) handles shared interface behavior and login settings.
- [Source files](src/) are grouped by feature, including the [Quick Wheels](src/controller/GamepadQuickMenu.lua), [attack macros](src/macros/AttackMacros.lua), and [chat history](src/chat/ChatHistory.lua).
- [Tools](tools/) includes the controller mapping restore utility. [Packaging settings](.pkgmeta) define the addon release contents.

## Maintenance and license

This is an owner-maintained project. External pull requests are not accepted.

Forever Tweaks is licensed under the [MIT License](LICENSE). Bundled [QuestieDB](vendor/QuestieDB/SOURCE.txt) retains its [own license terms](vendor/QuestieDB/LICENSE.md). World of Warcraft and third-party addon names belong to their respective owners. References to game-provided artwork and APIs do not grant rights to those external assets.

## Repository Rules

- When starting work, check the [latest stable QuestieDB Forever release](https://github.com/Questie/QuestieDB/releases/latest) against the [bundled version](vendor/QuestieDB/SOURCE.txt) if `.local/questiedb-checked` is missing or at least 48 hours old. Report available updates and touch the file after a successful check.
- Before every release, run `python3 tools/update-questiedb.py --release` before the [release checks](Reference.md#releases). Resolve update failures and include any QuestieDB changes in the release commit before tagging.
- Match the appearance and behavior of similar native UI elements, including spacing, typography, focus, and input handling.
- Place separate bottom helper panels to the right of the native prompts when space permits. Keep inventory **More** actions above or below the menu.
- Review gear and quest items by default. Report only actionable changes. Apply the [review criteria](Reference.md#gear-and-quest-reviews) to mage advice and BiS updates.
- Check the [Forever UI source](https://github.com/Gethe/wow-ui-source/tree/forever) before UI work and again if the first fix fails.
- Follow the [native UI guidance](Reference.md#native-wow-ui-integration-and-taint). Verify taint fixes in game before claiming success.
- Never enable `taintLog`. Keep [diagnostics](Reference.md#releases) bounded and limited to source and alpha builds.
