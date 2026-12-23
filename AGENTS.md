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

### Plan your route on the map

- Turn on **Show Available Quests** to see quest starts, zone level ranges, and quest counts. Hover over a quest pin on a continent or zone map to browse quests by type, level, and name.
- See quests up to two levels above you. Enable low-level tracking to include trivial quests.
- Icons identify escort, timed, elite, dungeon, raid, class, and legendary quests. A blue **?** marks repeatable quests. Mixed pins show both **!** and **?**. The **?** also appears on the first quest if the repeatable follow-up has the same name. Hover over either quest filter for its icon key.
- The map hides accepted quests, completed quests, locked follow-ups, and quests with a known minimum reputation you haven’t reached.
- Enable **Include Other Quests** for PvP (including Proving Grounds and all six Field of Honor quests), professions, reputation, seasonal events, invasions, War Effort supplies and signets, introductory quests, and donations.
- Show your faction’s **Flight Points**. Dim icons mark undiscovered stops. Hover for the stop name and discovery status.
- Enable **Dungeon Entrances** for dungeons and raids. Hover over an entrance for its name and available directions.

### Clear your bags and protect your gear

- Equipped gear gets a favorite star. Favorites block auto-sale, disenchanting, and scroll deciphering through the addon.
- At vendors, favorites appear dimmed with a bright star. Trying to sell one shows an error without a confirmation popup. Remove the star before selling a favorite.
- Press **Triangle** on a bag item at a vendor or **Square** under **Inventory → More** to cycle through **Unmarked → Junk → Favorite → Unmarked**. A grey coin marks junk for automatic sale at your next vendor visit. Unsellable and quest-marked items skip Junk.
- Disenchant gear or decipher mage scrolls directly from **More**.
- Mark individual gear copies or all matching stacks of other items. Manual choices take priority over auction prices.
- Favorite stars and junk coins appear in bags, bank tabs, and Auctionator’s **Selling** grid and selected item. Grouped listings show the mark for the first copy Auctionator selects.
- Buybacks stay in your bags for the rest of that vendor visit.

### Compare prices with Auctionator

- Switch auction tabs, browse the selling grid, hide item tooltips, post items, and respond to posting warnings with your controller.
- Pause on an item to look up its price. After a confirmed post, the controller selection advances to the next visible item when available.
- With [Auctionator](https://www.curseforge.com/wow/addons/auctionator), automatically mark eligible consumables and reagents for sale when the auction price is at most 120% of vendor value and both prices are under 1 gold per item. Chat shows newly marked items.
- On 8-hour listings, see a suggested higher price for 24 hours when the longer deposit costs at most 1 silver per stack and 1% of the buyout.

### Decide what to keep, craft, or sell

- Outside combat, the Equipment Manager restores the saved set list when switching input modes. With the right panel focused, press **Square** for **New Set** or **Cross** on a saved set for its actions.
- Look for the gold coin on the reward choices worth the most at a vendor when turning in a quest.
- Compare loot rolls and crafted gear with what you have equipped.
- **BiS** marks recommended mage gear and alternatives for all three specs. Look for it on your character, in bags and banks, and when looting, choosing rewards, shopping, trading, or checking mail.
- Hover over nearby players in your faction to see their average equipped item level.
- Check **Have/Stack** for your total across equipped gear, bags, personal bank, and account bank alongside the stack limit. Checkmarks identify set pieces you own, including equipped gear.
- Enable **Recipe Skill Thresholds** to see when Tailoring and Enchanting recipes turn yellow, green, and grey.
- Check camp tooltips for buff durations and conflicts.
- Review saved snapshots of gear, bags, bank tabs, talents, quest objectives, quest items, and completed quests offline.

### Keep track of combat and buffs

- As a mage, find the red-tinted **Mage Buffs** icons at the top center of the screen. The icons follow the Buffs panel’s size and spacing. Drag Mage Buffs in Edit Mode to save its position per character. Reminders hide in combat and while resting, mounted, or dead.
- The armor icon appears when you lack Frost, Ice, or Mage Armor. Hover to see which armor spells you know. The Intellect icon counts you and visible, living party members without Arcane Intellect or Arcane Brilliance. Hover for names and click to cast **Arcane Intellect** on one missing member in range, starting with yourself. In raids, it checks your subgroup.
- **Mage Buffs** also shows missing conjured water, food, and mana gems once you learn each spell. Any rank in your bags counts. Click a reminder to conjure the highest rank you know.
- The ring around the target’s level compares your threat with the highest reported threat, including pets. Its color changes as you approach or take aggro.
- Watch the target portrait for damage, healing, misses, blocks, resists, and parries.
- Check buff timers for food, elixirs, flasks, weapon oils, and reusable items like Arcane Censer on action bars and Quick Wheels. On Quick Wheels, a green fill drains as item buffs run out. Weapon oils use the longest remaining time seen this session.
- On the controller action bar, a green fill drains as timed buffs such as Ice Barrier run out. Conditional macros follow the spell shown on the button. An outline alone means the buff is active but its duration is unknown. A dim fill shows an estimated or last known timer, which can outlast the effect.
- See compact cooldowns on action bars, controller buttons, and flyouts.

### Automate spells and macros

- Keep action bar spells at the highest learned rank. The addon also removes explicit ranks from recognized spells in character and account macros, including cast sequences and tooltip commands.
- Outside combat, the addon replaces eligible harmful spells on your action bars with attack macros.
- Attack macros select a living enemy when needed and start autoattacks in combat. Use `/ftattack restore` to return unedited generated actions to spells. Resume conversion with `/ftattack on`.
- Edit the shared **Target** macro to find a unit by name and mark it with a skull.
- Start a macro with `/run FTmute(0.5)` to silence spoken and on-screen errors for half a second.

### Follow chat with less clutter

- Follow party, raid, and instance messages, including raid warnings, in the **Instance** tab. Hover over an item link or select it with the controller to highlight it and show its tooltip directly above the link. Click web addresses to copy them.
- The input box grows as you type. Chat fades when idle, and hovering reveals hidden tabs. Reloading restores whisper tabs and up to 120 recent messages per saved chat window.
- Focus chat with the controller to expand it. Use **L1/R1** to move between tabs while chat stays open. Outside combat, use **D-pad Left/Right** to switch channels without losing your draft and **Up/Down** to highlight item links in visible messages and read their tooltips. Look beside the chat prompts for D-pad hints. Use **Back** to discard your draft.

### Keep the interface clear

- Track earned and rested XP around your level. Hover for exact progress and your rested bonus.
- Select **Show as Experience Bar** for a faction to replace the XP ring with reputation. Hover for your standing and progress, or clear the checkbox to return to XP.
- Player and target frames, cast bars, the controller action bar, and cooldown displays fade outside combat.
- The addon requests longer camera and nameplate ranges and hides floating world text, beta feedback prompts, and quest surveys.
- In the centered row below the minimap, click the pocket watch beside Reload to edit **Tracked Buffs** in **Advanced Cooldown Settings** outside combat.
- Reload the interface from below the minimap or hold both controller bumpers and triggers together.

### Use Quick Wheels

- Assign, move, or remove items, spells, and macros across three eight-slot wheels per character. Edit shortcuts outside combat.
- Hold **Share** to use the wheels, including in combat. Outside combat, use `/ftquick` to open or close the wheel and click slots with the mouse.
- The bottom slot on the center wheel follows your tracked quest item. It updates outside combat.
- Check cooldowns, buff timers, remaining uses, and reagent counts. The selected slot’s tooltip stays visible when a player passes under the cursor.
- Choose gear to enchant directly from the wheel. Outside combat, the wheel uses the matching oil bottle with the fewest remaining charges first. Mages start with teleports and portals on the right wheel.
- **Leave Party** on the left wheel leaves the group immediately without confirmation.

### Move and navigate with a controller

- Turn with the camera while moving or using autorun.
- Read tooltips in controller menus and inspect buffs manually without automatic popups.
- The addon disables touchpad cursor control and faction colors on the controller. It sets the mouse and controller input overlap to zero.

## Controller controls

| Action | Controls |
| --- | --- |
| Use a Quick Wheel slot | Hold **Share**, aim with the **right stick**, then release **Share** to use the last highlighted slot |
| Switch wheels, auction tabs, or chat tabs | **L1/R1** on the wheel, at the auction house, or in chat |
| Assign, move, or remove a shortcut | **Bind** to assign, **Triangle** to move, **Square** to remove |
| Cancel a wheel selection or assignment | **Circle** |
| Cycle item marks for one gear copy or all matching non-gear stacks | **Triangle** in your bags at a vendor or **Square** in **Inventory → More** |
| Disenchant gear or decipher a mage scroll | **Triangle** in **Inventory → More** when the action appears |
| Create a gear set | **Square** with the Equipment Manager’s right panel focused outside combat |
| Post an item in Auctionator | Select with the **D-pad**, then press **Square** |
| Accept or cancel an Auctionator posting warning | **Cross** to accept, **Circle** to cancel |
| Toggle selected item tooltips in Auctionator | **R3** on the **Selling** tab |
| Switch chat channels and keep your draft | **D-pad Left/Right** |
| Inspect item links in visible chat messages | **D-pad Up/Down** with chat input focused outside combat |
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
- [Buff tracking](src/combat/BuffTracking.lua) contains the action bar and Quick Wheel buff overlays. Remove its entry from the TOC to disable them.
- [Tools](tools/) includes the controller mapping restore utility. [Packaging settings](.pkgmeta) define the addon release contents.

## Maintenance and license

This is an owner-maintained project. External pull requests are not accepted.

Forever Tweaks is licensed under the [MIT License](LICENSE). Bundled [QuestieDB](vendor/QuestieDB/SOURCE.txt) retains its [own license terms](vendor/QuestieDB/LICENSE.md). World of Warcraft and third-party addon names belong to their respective owners. References to game-provided artwork and APIs do not grant rights to those external assets.

## Repository Rules

- List every user-facing feature in the README’s grouped **Features** section. Update it whenever a feature is added, changed, or removed.
- When starting work, check the [latest stable QuestieDB Forever release](https://github.com/Questie/QuestieDB/releases/latest) against the [bundled version](vendor/QuestieDB/SOURCE.txt) if `.local/questiedb-checked` is missing or at least 48 hours old. Report available updates and touch the file after a successful check.
- Before every release, run `python3 tools/update-questiedb.py --release` before the [release checks](Reference.md#releases). Resolve update failures and include any QuestieDB changes in the release commit before tagging.
- Match the corresponding native UI artwork. Prefer rounded highlights, panels, and backgrounds over boxy overlays.
- Match the appearance and behavior of similar native UI elements, including spacing, typography, focus, and input handling.
- Keep controller shortcuts for bag and bank cleanup, deposits, withdrawals, and player trades in Fullscreen Menus. Keep **Inventory → More** and auction shortcuts in Forever Tweaks.
- When adding controller support, show each shortcut’s controller icon on its button or in a bottom helper panel.
- Place separate bottom helper panels to the right of the native prompts when space permits. Keep inventory **More** actions above or below the menu.
- Review gear and quest items by default. Report only actionable changes. Apply the [review criteria](Reference.md#gear-and-quest-reviews) to mage advice and BiS updates.
- Check the [Forever UI source](https://github.com/Gethe/wow-ui-source/tree/forever) before UI work and again if the first fix fails.
- Follow the [native UI guidance](Reference.md#native-wow-ui-integration-and-taint).
- Never enable `taintLog`. Keep [diagnostics](Reference.md#releases) bounded and limited to source and alpha builds.
