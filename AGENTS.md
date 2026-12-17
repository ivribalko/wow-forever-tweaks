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

- The tracker shows local quests by level and brings back hidden quests when you return.
- Enable **Available Quests** on the map to see zone levels, estimated quest counts, and nearby objectives.
- Find turn-ins, flight points, dungeon entrances, and raid entrances. Dim flight points are undiscovered.
- Click the eye beside **Quests** to search for groups in your zone.
- A gold coin marks the reward choices worth the most at a vendor.

### Bags, banks, and selling

- Equipped gear gets a favorite star. Change it for each copy under **Inventory → More**.
- Use **More** to mark items for automatic sale, disenchant gear, or decipher mage scrolls.
- A grey coin marks items that sell when you visit a vendor. Favorite stars take priority.
- With [Auctionator](https://www.curseforge.com/wow/addons/auctionator), eligible consumables and reagents can be marked automatically when auction prices are at most 120% of vendor value.
- Press **R3** to tidy bags or **Square** to deposit a stack in the open bank.
- Switch auction tabs with **L1/R1**. In Auctionator, select items with the D-pad and post with **Square**.

### Gear and professions

- Item tooltips show stack limits, totals across bags and banks, and which set pieces you own.
- Compare loot rolls and crafted items with equipped gear. Hover over nearby players to see their average item level.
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

Place the `ForeverTweaks` folder in `Interface/AddOns` and enable it in the character selection screen. Auctionator is optional.

**Before playing**, note that the addon edits action bars and macros, disables touchpad cursor control, and hides floating world text, including damage numbers. Some changes persist after disabling the addon.

See the [reference](Reference.md) for controls, settings, restoration instructions, known limitations, and troubleshooting. Some features still need in-game verification.

## Architecture

- [ForeverTweaks.toc](ForeverTweaks.toc) sets the load order. [ForeverTweaks.lua](ForeverTweaks.lua) handles shared interface behavior and login settings.
- Separate Lua modules handle the [Quick Wheels](GamepadQuickMenu.lua), [attack macros](AttackMacros.lua), [chat history](ChatHistory.lua), and other features.
- [Tools](tools/) includes the controller mapping restore utility. [Packaging settings](.pkgmeta) define the addon release contents.

## Maintenance and license

This is an owner-maintained project. External pull requests are not accepted.

The project is licensed under the [MIT License](LICENSE). World of Warcraft and third-party addon names belong to their respective owners. References to game-provided artwork and APIs do not grant rights to those external assets.

## Repository Rules

- Review gear and quest items by default. Skip keep recommendations. Report only actionable changes, such as moving an item from its current location, selling it, or turning it in. Specify the destination for moves. Compare the latest inventory and quest snapshots and check future, repeatable, and non-quest uses before recommending disposal. Missing quest links alone do not establish that an item is safe to destroy.

- For mage gear advice and BiS updates, search Wowhead Forever, WoW Forever Progress, Endgame Tools, Timesaver, and The Forever Era across Arcane, Fire, and Frost. Check raid and pre-raid tables, alternatives, set bonuses, and encounter notes. Search missing items by exact name and Forever ID, verify variants against client tooltips when available, and include strong picks supported by any one credible guide. Never recommend disenchanting solely because a label is absent.

- Do not add tests.

- Keep every feature in the grouped Features section in `AGENTS.md`, and update that section whenever features are added, changed, or removed so it always reflects the current state.
- Keep all debug logs and diagnostic-only code, event registrations, and SavedVariables declarations inside CurseForge alpha markers (`--@alpha@` / `--@end-alpha@` in Lua, `#@alpha@` / `#@end-alpha@` in TOC). Useful diagnostics may remain after troubleshooting; verify they are inactive in beta and release packages. Ordinary command responses and actionable user notices are not debug logs.
- Treat “my other addon” as a reference to [UITweaks](https://github.com/ivribalko/UITweaks).
- Require explicit manual confirmation before creating or amending commits and before pushing.
- Start commit messages with a lowercase past-tense verb.
- Keep secrets and personal configuration out of tracked files.
- Do not build, install, or launch applications for verification unless explicitly requested.
- Do not take screenshots without explicit approval.
- Keep the minimap button small and icon-only.
- Check the WoW UI source on GitHub in the `forever` branch before implementing or debugging game UI changes.
- If a fix fails on the first attempt, consult the relevant WoW UI source in the `forever` branch again before attempting another fix.
- Do not read secret aura IDs or mutate Blizzard aura queues from addon hooks; use the native automatic-tooltip setting.
- Never enable client taint logging (`taintLog`) for troubleshooting; it freezes or crashes the game. Use bounded SavedVariables diagnostics instead.

- Do not treat `securecallfunction` wrappers as a taint fix; identify and remove the taint source, and require in-game evidence before claiming resolution.

- Treat native WoW UI integration as a taint boundary: prefer addon-owned visuals and controls outside native state, pools, menus, and controller navigation; do not assume public APIs or secure hooks make an integration safe. Consult the [native UI taint guidance](Reference.md#native-wow-ui-integration-and-taint), preserve established isolation boundaries, and require in-game evidence before claiming a fix.
