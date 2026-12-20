# Forever Tweaks

Forever Tweaks brings quality-of-life improvements to World of Warcraft Forever. Spend less time managing your quest tracker, digging through bags, and comparing gear.

## Highlights

- Customize three **Quick Wheels**.
- Find quests, flight points, and instance entrances on the map.
- Track nearby quest objectives.
- Compare gear and rewards.
- Protect favorites and automate sales.
- Use **Auctionator** prices to flag items for auto-sale.
- Automatically replace harmful spells on your action bars with attack macros.
- Track buffs and cooldowns.

## Features

### Find your next quest

- With QuestieDB, the tracker sorts local objectives and turn-ins by level and restores hidden quests when you return to a zone.
- Outside combat, the tracker selects the nearest watched objective or turn-in and switches when another is over 20% closer. Your selection lasts until completion or a zone change.
- If the active watched quest falls outside the visible list, it moves to the top outside combat until your selection changes.
- Select the eye beside **Quests** to find a group in your zone.

### Plan your route on the map

- Turn on **Show Available Quests** to see quest starts, zone level ranges, and quest counts. Hover over a **!** on a continent or zone map to browse quests by type, level, and name.
- See quests up to two levels above you. Enable low-level tracking to include trivial quests.
- Icons identify escort, timed, elite, dungeon, raid, class, and legendary quests. A blue **?** marks repeatable quests. Hover over either quest filter for its icon key.
- The map hides accepted quests, completed quests, locked follow-ups, and quests with a known minimum reputation you haven’t reached.
- Enable **Include Other Quests** for PvP, professions, reputation, seasonal events, invasions, War Effort supplies and signets, introductory quests, and donations.
- Show your faction’s **Flight Points**. Dim icons mark undiscovered stops.
- Enable **Dungeon Entrances** for dungeons and raids. Hover over an entrance for its name and available directions.

### Clear your bags and protect your gear

- Equipped gear gets a favorite star. Favorites block auto-sale, disenchanting, and scroll deciphering through the addon.
- At vendors, favorites appear dimmed with a bright star. Trying to sell one shows an error without a confirmation popup. Remove the star under **Inventory → More** before selling a favorite.
- Under **Inventory → More**, cycle through **Unmarked → Junk → Favorite → Unmarked**. A grey coin marks junk for your next vendor visit. Unsellable and quest-marked items skip Junk.
- Disenchant gear or decipher mage scrolls directly from **More**.
- Buybacks stay in your bags for the rest of that vendor visit.

### Compare prices with Auctionator

- Hide the selected item tooltip to see prices and respond to posting warnings with your controller.
- With [Auctionator](https://www.curseforge.com/wow/addons/auctionator), automatically mark eligible consumables and reagents for sale when the auction price is at most 120% of vendor value and both prices are under 1 gold per item. Chat shows newly marked items.
- On 8-hour listings, see a suggested higher price for 24 hours when the longer deposit costs at most 1 silver per stack and 1% of the buyout.

### Decide what to keep, craft, or sell

- Look for the gold coin on the reward choices worth the most at a vendor when turning in a quest.
- Compare loot rolls and crafted gear with what you have equipped. **BiS** highlights mage gear and alternatives for all three specs.
- Hover over nearby players in your faction to see their average equipped item level.
- Check tooltips for stack limits, totals across bags and banks, and set pieces you already own.
- Enable **Recipe Skill Thresholds** to see when Tailoring and Enchanting recipes change difficulty.
- Check camp tooltips for buff durations and conflicts.
- Review saved gear, inventory, talents, and quest progress later.

### Keep track of combat and buffs

- Compare your threat with the highest reported threat around the target’s level. Watch the target portrait for damage, misses, parries, and signs of immunity.
- Check food, elixir, and weapon oil timers in your bags and on action bars.
- See compact cooldowns on action bars.

### Automate spells and macros

- Keep action bar spells and recognized macro casts at the highest learned rank.
- Outside combat, the addon replaces eligible harmful spells on your action bars with attack macros.
- Attack macros select a living enemy when needed and start autoattacks in combat. Use `/ftattack restore` to return unedited generated actions to spells. Resume conversion with `/ftattack on`.
- Edit the shared **Target** macro to find a unit by name and mark it with a skull.
- Start a macro with `/run FTmute(0.5)` to silence spoken and on-screen errors for half a second.

### Follow chat with less clutter

- Follow group messages in the **Instance** tab and copy web links from chat.
- The input box grows as you type. Chat fades when idle, and hovering reveals hidden tabs. Recent messages and whisper tabs survive a reload.

### Keep the interface clear

- Track earned and rested XP around your level. Hover for exact progress and your rested bonus.
- Select **Show as Experience Bar** for a faction to replace the XP ring with reputation. Hover for your standing and progress, or clear the checkbox to return to XP.
- Frames, cast bars, and action bars fade outside combat.
- The addon requests longer camera and nameplate ranges and hides floating world text, beta feedback prompts, and quest surveys.
- Reload the interface from below the minimap.

## Controller features

### Quick Wheels

- Assign items, spells, and macros to three wheels per character. Check a slot’s tooltip before using it.
- Use your tracked quest item without searching your bags or updating a shortcut.
- Check cooldowns, buff timers, remaining uses, and reagent counts before choosing a slot.
- Choose gear to enchant directly from the wheel. Mages start with travel spells on the right wheel.
- **Leave Party** on the left wheel leaves the group immediately without confirmation.

### Movement and menus

- Turn with the camera while moving or using autorun.
- Read tooltips in controller menus and inspect buffs manually without automatic popups.
- Expand chat by focusing it with the controller.

## Controller controls

The addon disables touchpad cursor control.

| Action | Controls |
| --- | --- |
| Use a Quick Wheel slot | Hold **Share**, aim with the **right stick**, then release **Share** to use the last highlighted slot |
| Switch wheels or auction tabs | **L1/R1** on the wheel or at the auction house |
| Assign, move, or remove a shortcut | **Bind** to assign, **Triangle** to move, **Square** to remove |
| Cancel a wheel selection or assignment | **Circle** |
| Cycle item marks for one gear copy or all matching non-gear stacks | **Square** in **Inventory → More** |
| Disenchant gear or decipher a mage scroll | **Triangle** in **Inventory → More** when the action appears |
| Post an item in Auctionator | Select with the **D-pad**, then press **Square** |
| Accept or cancel an Auctionator posting warning | **Cross** to accept, **Circle** to cancel |
| Toggle selected item tooltips in Auctionator | **R3** on the **Selling** tab |
| Switch chat channels and keep your draft | **D-pad Up/Down** |
| Discard your draft | Use the game’s **Back** action in chat |
| Reload the interface | Hold both bumpers and both triggers together |

## Recommended companion

Try [Fullscreen Menus](https://www.curseforge.com/wow/addons/fullscreen-menus) for larger menus, gear previews, and controller shortcuts for managing bags and bank transfers. Both addons work independently.

## Getting started

Extract both `ForeverTweaks` and `QuestieDB` from the CurseForge release ZIP into `Interface/AddOns` and enable both at character selection.

Only the quest tracker, map quest icons, and quest counts need QuestieDB. Auctionator is optional.

When running from source, copy [QuestieDB](vendor/QuestieDB/) beside Forever Tweaks in `Interface/AddOns` or run the updater from the repository root. It uses the standard macOS Forever AddOns folder by default. Pass a different AddOns folder as the first argument if needed.

```sh
python3 tools/update-questiedb.py
```

**Before playing**, note that the addon edits action bars and macros and hides floating world text, including damage numbers. Some changes persist after disabling the addon.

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
- Keep controller shortcuts for bag and bank cleanup, deposits, withdrawals, and player trades in Fullscreen Menus. Keep **Inventory → More** and auction shortcuts in Forever Tweaks.
- Place separate bottom helper panels to the right of the native prompts when space permits. Keep inventory **More** actions above or below the menu.
- Review gear and quest items by default. Report only actionable changes. Apply the [review criteria](Reference.md#gear-and-quest-reviews) to mage advice and BiS updates.
- Check the [Forever UI source](https://github.com/Gethe/wow-ui-source/tree/forever) before UI work and again if the first fix fails.
- Follow the [native UI guidance](Reference.md#native-wow-ui-integration-and-taint). Verify taint fixes in game before claiming success.
- Never enable `taintLog`. Keep [diagnostics](Reference.md#releases) bounded and limited to source and alpha builds.
