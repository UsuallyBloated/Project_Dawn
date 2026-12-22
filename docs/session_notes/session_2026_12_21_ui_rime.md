# Session 2026-12-21: Rime Iron, the UI rebuilt from scratch

Branch `feat/ui-rime` (worktree `F:\Projects\Project_Dawn-ui`), client only, local: not merged,
pushed or exported. No server, wire or lockstep change.

The owner's direction: "we can keep using our theme as inspiration but it really does look like dog
shit. some buttons dont fit in the windows and generaly lacks depth. You can have it start from
scratch", then "Go with Rime Iron" (Astra's direction B of three), "yes, remove the old themes and
the picker", "go ahead and start rebuilding the windows", and mid-way: "can we make the Rime Iron
fade to a slightly darker or light blue? ... a color selector, a RGB wheel or something, that
allowed someone to change the color of their UI. Could we do that instead of building a new
instance for the UI for every single color?" Also the standing rule of the same day: more than
three of a kind means build the tool first.

## 1. The kit and the theme

- Astra's kit: 72 nine-slice pictures in `assets/ui/rime/` and their manifest `data/rime_kit.json`
  (margins, content margins, tile or stretch per edge, the palette by role, the bar colours, the
  font sizes). The font is Inter (`assets/ui/fonts/Inter.woff2`, SIL OFL).
- `scripts/rime_theme.gd` (`RimeTheme`) builds the Godot theme from the manifest: every stylebox
  is one rule, `kit_box`. `tools/author_rime_theme.gd` saves it as
  `assets/ui/themes/rime_iron.tres`, the project theme. `tools/check_ui_theme.gd` (in
  `check_all.ps1`) fails when the saved theme differs from a fresh build, when a kit picture is
  missing, when a script or scene names a variation the theme lacks, or when `UITheme`'s colours
  are off the manifest.
- The ten flat themes, their palette table, their author tool, their check, their probe and the
  theme picker are deleted.

## 2. One UI, any colour

- Options, Interface, "UI Colour": a colour wheel and Reset. `GameSettings.ui_color` keeps the
  choice. `RimeTheme.tinted` recolours the kit's pictures and palette in memory (hue turned,
  saturation and value scaled against the kit's own button colour; about 55 ms), the theme is
  built again from them and poured into the project theme, and `UITheme.apply_kit` moves the
  code's colour names. Nothing is stored but the colour.
- Kept as painted, whatever the colour: the HP, mana, stamina, XP, breath and group fills, the
  coins, the trash can and the warning and good colours.
- Every window's field fades from a lighter to a deeper shade of the UI colour
  (`DraggablePanel._draw`).
- `tools/probe_ui_color.gd` holds it.

## 3. The tools every window is built from

Built once, per the more-than-three rule; each is a theme variation or a small class, so each
follows the UI colour.

| Tool | What it is |
|---|---|
| `UITheme.style_bar` | A bar in the kit's track and fill (HP, mana, stamina, XP, cast). |
| `UISlot` (`scripts/ui_slot.gd`) | One square slot: frame, hover and lit frames, the picture inset 6 px, a key tab, a count, a cooldown shade with seconds, a rising fill, a locked state, an item stack with a rarity wash. |
| `WindowHeader` (`scripts/window_header.gd`) | The title rail with its rune and strokes, the title (never cut: the window is that much wider), the close button in the kit's corner. |
| `CoinRow` (`scripts/coin_row.gd`) | The purse: four coins and their counts, never reduced. |
| `DraggablePanel.fit_content`, `show_tooltip_beside` | A window sized to what it holds; a tooltip beside its slot and inside the screen. |
| `Icons` (`scripts/icons.gd`) | The picture for an item, spell, skill or buff by name. |

## 4. Icons

Astra made 372: 181 items, 159 spells, 32 skills (`astra/ui/icons`). `tools/install_icons.py`
copies them to `assets/ui/icons/` and writes `data/icons.json`, the one list that names an icon.
The item registry, `Spells` and `Skills` hand each picture on, so no item file, spell row or skill
row was edited, and a new set is one run of the installer. `tools/check_icons.gd` (in
`check_all.ps1`) fails on an item, spell or skill with no picture and on a picture nothing owns.
Until now no item, spell or skill had ever had an icon.

## 5. Windows rebuilt

| Window | What changed |
|---|---|
| Player frame | Rune, name and level; HP, mana, stamina and XP rows, each a caption, a bar and the value beside it. |
| Target frame | Name and level; the same rows (HP for a creature, three for a player); a cast row; the target's own target as a row at the foot, in place of the separate box at the screen's corner; buff icons in the kit's frame. The frame fits itself to what it shows. |
| Hotbar and spell bar | 52 px slots with pictures, key tabs, a page row ("Page 1 of 10") with fitted buttons. |
| Inventory and bags (vault bags too) | The title rail, a 4 by 2 grid of slots with pictures and counts, the purse as coins, Stack all and the trash can; an open bag's slot is lit. |

`tools/shot_windows.gd` gained `--target`, `--bars` and `--bags`, which shoot these with sample
contents and no server.

## 6. Verification

After each window: all client checks (28 with the icon check) and all 45 probes green against
`F:\Projects\server`; `tools/fixtures/window_geometry.txt` re-recorded on purpose each time (the
layout changed by design); the pictures looked at.

## 7. Not done yet

Chat, bank, paperdoll, character sheet, vendor, loot, trade, quest journal, spell book, options,
dialogue, group and pet panels, buff bars, cast and breath bars, hunger panel, track and inspect
windows, the disconnect notice, the Test Panel, the console, login and character creation. Buff
icons still show letters, not the spell pictures. No playtest sheet yet: it comes when the set is
whole.
