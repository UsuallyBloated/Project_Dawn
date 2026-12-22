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
| `TabRow`, `TabPages` (`scripts/tab_row.gd`, `tab_pages.gd`) | Equal-width tabs in the kit's plates; a container whose children are the pages, as wide and tall as its biggest page, so a window fitted to it never jumps when the page changes. |
| `UIRow`, `UIRowList` (`scripts/ui_row.gd`, `ui_row_list.gd`) | One list row for every list: a picture in a small frame, a name, a second line, a word at the right with an optional quieter word left of it, an optional bar; plain, striped, under the mouse, chosen. Every row is 46 px, with or without a second line. A reading row (a stat, a skill) is shorter and lets the window drag. The list scrolls, keeps room for its scroll bar, and holds one chosen row; a list set to `reading` is rows of the shorter kind and chooses nothing. |
| `Paperdoll` (`scripts/paperdoll.gd`) | The ten equipment slots' order (five down each side) and their names, for the Character window and the Inspect window alike. |
| `Glyphs` (`scripts/glyphs.gd`) and the theme's `SlotMark` icons | A class's emblem and a status mark by name; the mark an empty equipment slot wears (`UISlot.set_empty_mark`). |
| `BuffIcon` (`scripts/buff_icon.gd`) | One buff or debuff for every strip: the kit's buff frame with the spell's or skill's picture (a status mark for a state with no spell, initials for neither), the time left under it (minutes from a minute up), the name as the tooltip, a tint and a warning-coloured time for harm. |
| `HudPlate`, `BarePanel`; `DraggablePanel.draws_fade`, `resizable`, `fit_content(content, inset)` | The small pieces of the HUD: a lit plate for a bar or a short panel, no frame at all for a strip of icons; a piece can turn off the window fade and the edge resize, and fit its content with a smaller inset (`PLATE_INSET`) or none. |
| `UITheme.style_slim_bar`, `make_glyph_button` | A 13 px bar on the kit's thin track (a group member's); a small button that wears a mark at 22 px with its words as the tooltip (a pet command). |
| `DraggablePanel.fit_content` follows its content | Some controls only know their full size a frame after they are built, so a window fitted once could come out too small. The fit now listens to its content and is taken again when the window is shown; a window the player has dragged larger keeps their size. `centre_when_first_shown()` and `item_tooltip_text()` are there too. |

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

| Chat windows | The kit's chat frame, the window's name on a plate, tabs in the kit's plates, a real scroll bar, and the entry always drawn at the foot with the channel beside it (it takes the keyboard on Enter or `/`, and a click). A window saved for the old thin frame is grown once. |
| Bank | Title rail; the banker's name; two pages. Coins: both purses as coins (a right click on a coin moves that whole stack), one amount per coin with Deposit and Withdraw, and the exchange in one row. Items: where a deposit goes as two tabs, then both vaults as slots with pictures; a banked bag's slot is lit while its window is open. |
| Character (the character sheet and the paperdoll, now one window) | The name, race, class and level; the ten equipment slots either side of a well that holds the class emblem and HP, mana, stamina and XP bars; three pages: Stats (two striped columns), Skills (a row per skill the class trains, with a bar toward its cap) and Factions (the alignment, then every faction the server has told of, coloured by regard). The Paperdoll window, its scene, script and `P` key are gone. |
| Merchant | The merchant's name and trade; Buy and Sell as tabs over one list of rows (a picture, a name, the price of one; a row too dear to buy is faint); the chosen row's description; one line to deal on (how many, what it comes to, the button); the purse as coins; the line that says what was asked. The first user of `UIRowList`. |
| Cast bar, breath bar | A small lit plate each: the name (the spell, or the seconds of air) over the kit's own cast or breath fill. Where they stood, 64 px tall. |
| Buffs, and what holds the player back | Two strips of `BuffIcon`s with no frame, beside the player frame: buffs above, the spells that control (in the harm tint) under them. Each strip is exactly as big as its icons and hidden while it has none, so an empty strip takes no click meant for the world. |
| Hunger | A plate under the player frame and as wide: a bread mark and a water mark, each beside its bar; the bar's fill is green fed, amber hungry, red out. |
| Group | A plate: "Group" and the loot rule as a mark; a row per member with a crown on the leader, the level and class, and three slim bars; Invite and Leave. Alone it is the head and Invite. |
| Pet | A plate under the group's: the name and level, a hit point bar, and the five commands as marked buttons with their words as tooltips. |
| Spell book | Spells and Skills as tabs (only the kinds the class has; it opens on Spells), one list of rows with each one's picture and cost, and under it the chosen one: its picture, school and cast time, what it does, its mana, range and recast. A line at the foot says what a click does next (sit to memorize; click a gem; click a hotbar slot). |
| Quest journal | Active and Completed as tabs; a row per quest with a mark for its state, its zone under its name and "Ready" at the right; the chosen quest's text and objectives as ticked or unticked boxes; Abandon. |
| Loot | Whose remains they are, the coins as coins, a row per stack with its picture and count; a right click on a row, or Take, asks the server for it; Take all. |
| Trade | Who the trade is with; each side's eight slots with pictures and a word that says whether that side has accepted; your coins as four amounts beside their coins, theirs as a purse; Accept and Cancel. Still only a view of what the server says. |
| Dialogue (and every sign) | The speaker's name on the title rail and their trade under it; the speech in the kit's speech panel, as tall as its text up to 340 px and scrolled past that; the responses as numbered buttons. |
| Track | A list of what is alive within 60 m, nearest first: the name, the level and the metres, read again every two seconds, with a count under it. Rows are read, not chosen. It first opens against the screen's right edge. |
| Inspect | The other player's name and their ten slots laid out as on the Character window, each slot with what it is and the piece's name beside it, the piece's tooltip under the mouse. It is the same size whoever is looked at. A piece this build has no file for is named from its path. |
| Tradeskills | The tradeskill as a drop-down with the skill's bar and "12 / 200" beside it; the recipes as rows (what each makes, the skill it wants; faint when out of reach); the chosen recipe's page: what it makes, what it takes against what is carried (green or red), its tool, where it is made; Combine and the answer beside it. The page scrolls, so the window keeps its size. |
| Options | Four pages as tabs (Graphics, Audio, Interface, Keybinds) over Report a Bug, Quit Game and Apply. Keybinds is a scrolled list by kind, each action with a button showing its key; the button stays down while it waits for one. The colour picker's button is a framed swatch. |

`tools/shot_windows.gd` gained `--target`, `--bars`, `--bags`, `--chat`, `--bank`,
`--character`, `--vendor`, `--reading`, `--hud` and `--tools`, which shoot these with sample
contents and no server.

**The HUD starts with nothing on top of anything.** The old HUD's default spots overlapped, and had
since before this branch: the group panel and the pet panel lay on the player frame, the buff bar
lay across its lower half once the frame grew an XP row, and the debuff bar sat under the chat
window. `hud.gd` now places the standing pieces once the player frame has its size
(`_place_hud_pieces`): down the left edge the player frame, the hunger plate, the group and the
pet; to the player frame's right the buffs and under them the debuffs. The fit check's new APART
rule fails if any two of the nine standing pieces overlap at those spots on a 1920 by 1080
screen. At a UI scale above about 125% the buff row meets the target frame; each piece drags.
`tools/probe_hud_pieces.gd` (42 checks) holds what the pieces show.

**A check that nothing hangs out of a window.** The old UI's faults were buttons outside their
windows and words cut short, so `tools/check_window_fit.gd` (in `check_all.ps1`) now holds every
rebuilt window to four rules on the real HUD: the window is as big as what it holds needs and
everything in it lies inside it; no button is narrower than its words and no label cuts its text;
no text is under 14 px; no control wears a hand-made flat box in place of the theme's. Every
window of the HUD is on the frame now, so the check's list of windows still waiting is gone and
a window with no frame fails. `tools/probe_reading_windows.gd` (27 checks) holds what the five
reading windows do, and `tools/probe_utility_windows.gd` (54 checks) the track, inspect,
tradeskill and options windows. The faults these found, all fixed:

- The player frame was 4 px shorter than its four rows need (it was sized for three before the XP
  row); it is 174 px tall now.
- The speech panel's height was summed without the gap between lines, so the Watch's twelve-line
  notice opened three lines short with a scroll bar, while the fit tool, which read the same sum,
  said it fitted. The sum breaks the text as the label does and adds the gaps, and
  `tools/shot_dialogue.gd` now measures the text as laid out on screen: all ten sign pages fit.
- The spell book opened on Skills for a class with both, because the skill list happened to be
  filled first. It opens on Spells until the player clicks a tab, and that click is kept.
- The hunger panel had thrown a script error on every update since the bars moved to the kit's
  painted fills (it recoloured a flat box that was no longer there), so its bars never changed
  colour and the log filled. No probe covered it; `probe_hud_pieces.gd` does now.
- The Options window could not be dragged, and a click on it did not bring it to the front: its
  own key handler replaced the window's input handler outright (Godot 4 calls only the most
  derived one). It calls the window's first now, and the probe clicks it to the front.
- A key bound in Options took effect at once but was only saved by Apply, so a player who bound
  a key and closed the window lost it at the next launch. A key is saved when it is bound.
- Options kept a change that was never applied on its pages until the game closed, so the pages
  could show what was not in force. They show what is in force each time the window opens.
- A list row with a second line was 2 px taller than the list reckoned, so a list of eight such
  rows cut its eighth (the recipes showed it; the quest journal's rows are the same kind). Every
  row is 46 px.
- Every check and probe wrote the dev box's own `settings.cfg` when it saved (that is how a test
  run once grew a saved chat window). A run started with a script of its own now saves to
  `user://settings_tool_run.cfg` (`GameSettings.save_path()`); it still reads the player's file,
  and the probe checks the player's file is not written.

**Glyphs.** Astra made 71 more marks (`astra/ui/glyphs`): ten empty-slot marks, eighteen class
emblems, thirty-seven status marks (pet commands, postures, food and water, quest states and the
like), the list row's hover, spin arrows, a resize grip and two mouse pointers.
`tools/install_glyphs.py` puts the ones that are part of the frame into the kit (so the UI colour
turns them) and the rest into `assets/ui/glyphs/`; `tools/check_glyphs.gd` holds a glyph for
every class and equipment slot. In use: the slot marks (Character and Inspect windows), the class
emblem on the Character window, the spin arrows, the list row's hover, the pointers, and the
status marks on the pet panel (its five commands), the hunger panel (bread and water), the group
panel (the leader's crown, the loot rule) and the quest journal. Still to use: the resize grip.

**Screenshots without a window.** The screenshot tool needs a real window, and an ordinary run
opened one over whatever was on screen and took the keyboard. `tools/run_hidden.ps1` starts the
windowed Godot hidden: the picture is drawn at full size and nothing appears. Every screenshot run
goes through it now.

## 6. Verification

After each window: all client checks (30 with the icon, glyph and window fit checks) and all
probes (50 with the chat line, Character window, reading windows, HUD pieces and utility windows
probes) green against
`F:\Projects\server`; `tools/fixtures/window_geometry.txt` re-recorded on purpose each time (the
layout changed by design); the pictures looked at.

## 7. Not done yet

The disconnect notice, the death screen, the level-up popup, the HUD's code-built labels, pop-up
dialogs, the Test Panel, the console, login, the lobby and character creation. No playtest sheet
yet: it comes when the set is whole.
