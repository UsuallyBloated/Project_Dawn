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
| `QuestionWindow`, `ModalPrompt` (`scripts/question_window.gd`, `modal_prompt.gd`) | A question with two answers in the window frame (a title, the question, a smaller line, two buttons; the answer that changes nothing is always the right-hand one). On its own it is an ordinary window (a resurrection offer). Inside a `ModalPrompt` the screen behind dims and takes no clicks or keys until it is answered, and Escape answers no (dropping or destroying an item). The HUD holds one modal prompt; whoever asks finds it by its group. |
| `HudNotices` (`scripts/hud_notices.gd`), the `NoticePlate` variation | The stack of one-line plates above the hotbar that say what state the player is in, each with a status mark; the HUD tells it what is true. The plates take no clicks. |
| `BannerLabel`, `BannerNote`, `BannerRule` (`scripts/banner_rule.gd`) | Words over the world with no plate under them (the death view, a new level): the large line, the line under it, and the rule between (the kit's rune between two strokes), each with a dark edge. |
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

| Notices | The four lines that used to be labels placed by hand ("Flying 25 m/s", "Encumbered 71.5 / 62.0", "Resting", "Making camp: 27") are one stack of small plates above the hotbar, each with its mark. |
| Clock | A small plate at the top right: a sun by day, a moon by night, and the game's time. |
| Death view | The world drains of colour and darkens toward the edges while the HUD keeps its colour (a layer of its own under every other 2D piece, a shader that reads the world behind it); "You have died" under the skull mark, the rule, and a count down to the return to the bind point. |
| New level | "Level 15" in the large type over the rule and "You have gained a level", rising and fading. |
| Resurrection offer | A `QuestionWindow`: who offers, what accepting does and the share that comes back, Accept and Decline. Not modal; Escape does not answer it. |
| Drop and destroy questions | The engine's pop-up dialogs are gone. Both are asked through the HUD's `ModalPrompt`: "Drop 3 x Bread Loaf on the ground?" with "Anyone who finds it may pick it up." and Drop / Keep; "Destroy 3 x Bread Loaf?" with "It is gone for good." and Destroy / Keep (it said Delete). |
| Disconnect notice | The dim, and in its middle the window frame: the title on the rail, the reason, the relogin hint at 14 px (it was 12), Quit. |
| What rides the mouse | An item in hand and a carried skill are each a slot with the picture and the count, beside the pointer; they were names in 12 px text. |
| Launcher: log in, characters, new character | One framed panel at the right of the screen over the launcher's backdrop, its title naming the view. Log In: server, user name, hidden password, Log In and Register. Characters: a row per character (the class's emblem, the name, "Level 14 Dwarf Warrior", the zone when the server names one), the first already chosen; Play, Create, Delete, Log Out; a double click plays. New Character: the name, the race and the class as drop-downs, each with its own description under it and the class's emblem beside it. One status line under the views, in the warning colour when it is an error. The panel is one width on all three and one height on the two character views. |
| Chat window settings | One window for a chat window's name, what it shows (a tick per kind of line in three columns, Show all and Show none) and its look (how solid the window and its text are, the text's size, the channel its line starts on), with Apply. It replaces three of the engine's own dialogs (Rename, Filters, Display); the chat window's menu is New Window, Settings and Delete. The HUD owns it, so it stacks, raises and closes on Escape like any window. |
| Socials (macros) | The library as rows at the left (the label, the first line under it), the social being written at the right (its six-letter label and five lines), New and Delete under the list, Save, and when it was opened for a hotbar slot, "Put on Slot 3". It replaces the engine's own pop-up window. Delete asks first, since a deleted social comes off every slot that holds it. |
| Right-click menus | The chat window's and the hotbar slot's menus are in the kit's menu frame; their rule and their greyed items are in the kit's colours (the rule was the engine's tan line). |
| Lobby (Enter World) | The same backdrop and frame: the class's emblem in a well, the name, "Level 14 Dwarf Warrior", the status, Enter World (it takes the keyboard, so Enter goes in) and Quit. A refused or dropped connection is said in the warning colour with the live wait, and under it the word to start the game again. |

`tools/shot_windows.gd` gained `--target`, `--bars`, `--bags`, `--chat`, `--bank`,
`--character`, `--vendor`, `--reading`, `--hud`, `--tools` and `--overlays`, which shoot these
with sample contents and no server, and `--backdrop <png>`, which puts a picture of the game
where the world would be (the death view drains the world's colour, which a plain backdrop has
none of).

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

**What lies over the world.** The last pieces of the in-game HUD that were still labels and
engine pop-ups (the table's last eight rows). `tools/probe_overlays.gd` (73 checks) holds what
they do; `check_window_fit.gd` judges the question windows asking a long question, holds the
clock and the notices to its text-size and kit rules, and adds them and the hotbar's two bars to
APART with every notice showing; `check_window_click_blocking.gd` has a section for the modal
question (a click anywhere lands on its dim, never on the world; a window opened under it stays
beneath). Faults found on the way, all fixed:

- The banner cheered "LEVEL UP!" whenever the level changed, so a death that took a level away
  was followed by "LEVEL UP! Level 11". It shows for a level gained and for nothing else.
- The flight line stood at the top centre of the screen, across the top of the target frame.
- The weight warning was 11 px and stood under the player frame, where the hunger plate has been
  since the HUD's pieces were placed.
- The drop and destroy confirms were the engine's own dialogs: outside the HUD, in the engine's
  grey, and invisible to the check that tells a click on the UI from a click on the world, which
  is why a 400 ms guard had to stop the answering click from being read as a second drop. They
  are HUD pieces now, so the dim itself takes the click; the guard is kept as a second lock.
- The death screen was a red wash over everything, the chat and the windows included. The wash
  is under them now.

**The launcher.** The login screen, the character list, character creation and the lobby were the
last screens built in code with plain labels on a bare background. They are two scenes now
(`scenes/login.tscn`, `scenes/lobby.tscn`) on one backdrop piece (`scenes/launcher_backdrop.tscn`,
`LauncherBackdrop`): the painting of the game where the build has one
(`assets/ui/login/backdrop.png`, asked of Astra; a night sky with first light until it is there), a
scrim that darkens the panel's side, the game's logo at the top left (a painted wordmark replaces
it when the build has one) and the build's stamp at the bottom right of every launcher screen. The
launcher runs at its own scale in a 1280 by 720 window, so its canvas is 1200 by 675; the panels
are 500 wide and at most 552 tall there. `tools/probe_launcher.gd` (66 checks) plays a login
through with the messages a server would send; `tools/shot_windows.gd --login` takes the nine
pictures and prints whether each panel fits its canvas (only a windowed run has real text sizes).
What changed for a player, and the faults found:

- **Delete asks first.** The character list's Delete sent the delete on the one press. It asks
  through a `ModalPrompt` now ("Delete Brannock?", who it is, Delete / Keep; Escape is Keep).
- The first character is chosen when the list opens, so the usual case is one press of Play; the
  chosen character stays chosen when the list comes again (after a create or a delete).
- The race and class descriptions in `data/character_data.gd` have been unseen since the offline
  character screen went (2026-11-01). They are shown again; three carried a dash and now carry a
  colon. They are the old flavour lines and nobody has read them against the game as it is now.
- The name field's hint said "Letters only, no digits or spaces"; the server also takes an
  apostrophe and a backtick, and wants 2 to 24 characters. The hint says so.
- "Logout" is "Log Out", "Create Character" is "New Character", and the lobby's line is
  "Connected. Press Enter World to begin."
- The lobby had no way out but the window's X. It has Quit, which leaves as the game's own Quit
  does (the character has not entered the world from the lobby, and the server lets nothing act on
  one that has not: read in `tick/enemy_ai.rs`).
- A tool run that played a login through would have written the dev box's own remembered server
  and user name (`user://login.cfg`). It writes a scratch file instead, as the settings do.

**The last pop-ups, and three faults under them.** `tools/probe_menu_windows.gd` (42 checks) holds
the chat settings and socials windows; `shot_windows.gd --menus` pictures them and the two
right-click menus. `SettingsRows` (`scripts/settings_rows.gd`) is the one maker of a settings row
(a name and a drop-down, a slider with its value, a tick) for the Options window and the chat
settings alike. What turned up:

- **Every check and probe started the player's `debug.log` over.** A tool run loads the game's
  autoloads in the game's own `user://` folder, and `DebugLog` opens its file for writing when it
  loads; the log of the last play session on the machine was gone the moment any check ran. The
  hotbar and spell bar saved the same way: a probe that filled a slot and lived half a second
  wrote the file every new character on the machine is seeded from (none had, as it happens). One
  class, `ToolRun` (`scripts/tool_run.gd`), now says whether a run was started with a script of
  its own and where such a run may write (`user://x_tool_run.ext` beside `user://x.ext`); the
  settings, the remembered login, the hotbar and its socials, the spell bar and the debug log all
  ask it. `tools/probe_tool_run.gd` (8 checks) holds it.
- **A window measured while hidden could open off the screen.** A hidden window is never laid
  out, so a line that wraps is measured one word to a line; the window was fitted to that, centred
  on it at its first showing, and shrank to its true size a frame later without being centred
  again. The tradeskill window (rebuilt on 12-21) first opened with its title rail 30 px above the
  top of the screen; the new socials window would have opened 586 px above it. `DraggablePanel`
  now centres a window again while its first size settles and does not draw it until it has
  (three frames), and the fit check's new SCREEN rule fails if any window's first opening is not
  wholly on the screen: it fails on both with the fix taken out.
- The old macro editor's help named `/attack`, which is not a command; in choose mode the only way
  to put a social on the slot was a double click nothing mentioned. The help now says what is true
  (each line runs as if typed in the chat line; `%t` is the target's name, `%n` the character's
  own), and there is a button.
- A text field takes the first Escape for itself (it leaves the field); the second closes the
  window. That is the engine's own rule for every text field in the game, and the probe holds it.

**Glyphs.** Astra made 71 more marks (`astra/ui/glyphs`): ten empty-slot marks, eighteen class
emblems, thirty-seven status marks (pet commands, postures, food and water, quest states and the
like), the list row's hover, spin arrows, a resize grip and two mouse pointers.
`tools/install_glyphs.py` puts the ones that are part of the frame into the kit (so the UI colour
turns them) and the rest into `assets/ui/glyphs/`; `tools/check_glyphs.gd` holds a glyph for
every class and equipment slot. In use: the slot marks (Character and Inspect windows), the class
emblem on the Character window, the spin arrows, the list row's hover, the pointers, and the
status marks on the pet panel (its five commands), the hunger panel (bread and water), the group
panel (the leader's crown, the loot rule), the quest journal, the notices (flying, encumbered,
overloaded, sitting, camping), the clock (sun, moon), the death view (dead) and, since 12-22, the
resize grip (the debug console's corner).

**Screenshots without a window.** The screenshot tool needs a real window, and an ordinary run
opened one over whatever was on screen and took the keyboard. `tools/run_hidden.ps1` starts the
windowed Godot hidden: the picture is drawn at full size and nothing appears. Every screenshot run
goes through it now.

**The launcher's painting and name (2026-12-22).** Astra painted what stands behind the launcher:
Coldrun before dawn from out on the water (the keep on its rock with a cyan beacon, the walled
town, the mole's light, the Abstention at the pier, the stilt houses, the first band of dawn), and
the game's name in cold iron with the kit's star in the O and a gold dawn flare. Its sandbox
refused it the copy of its own two paintings into its folder (the only time this has happened; it
was the second of two runs going at once, which may be why), so the run stopped there and the
sizing was done here: the backdrop at the size it was painted (1672 x 941), the name cut to its
letters and scaled to 1400 wide, both in `astra/ui/login/` and `assets/ui/login/`. The backdrop
piece draws the name 380 px wide; the panel stands 40 px from the right edge (was 64) so both
stilt houses are clear of it. The login brief had the panel at "62% to 96%" of the width; measured
from the scene it is 55% to 97%, and the brief was corrected before the run.

**A review of the night's code, and what it found (2026-12-22).** The launcher and the two new HUD
windows were read by three reviewers (the launcher's flow; the settings and Socials windows; the
shared machinery), each followed by a second reader whose job was to refute the first: seventeen
findings, all upheld, all fixed, each with a probe check.
- Launcher: Play stayed off for good after a connection dropped while a world token was awaited;
  the Delete question stayed up over the login view when the connection dropped, taking every key;
  after a character was created the list kept the one chosen before, so one press of Play entered
  the wrong character (the server's answer names the new one, and it is now the chosen one); the
  world token was handed over with whatever row was chosen when it arrived, not the one Play was
  pressed on; a second press of Create sent a second request; a login whose socket closed
  unanswered left "Connecting..." up for good; a Server field edited while a socket to another
  server was open sent the name and password to the old server (and a peer still closing could not
  connect again: `AuthClient.connect_to` takes a fresh one); and the character list had lost the
  keyboard (Up, Down and Enter work again: `UIRowList.keyboard`, off everywhere else, since in the
  world the arrow keys are the player's).
- Chat settings: a size typed and not entered was ignored by Apply; a name longer than the field
  (from an older layout) was cut by any Apply; "Applied." stayed up after a later change.
- Socials: a long first line made its row, the list and the window as wide as the line (the row
  shows the line's start now); Put on Slot threw away a change typed and not saved; it wrote to
  the hotbar page showing at the press, not the page the window was opened from (the button names
  the page when they differ); the line under the title did not follow the chosen row.
- Every text field in the world: after Enter or Escape a field kept the keyboard, and the body
  takes no movement keys while a text field has it, so the player stood rooted until they clicked
  elsewhere. The HUD now has a finished field let go (`hud.gd`, one rule for every field).
- A window closed again before its first size had settled kept the place worked out from the
  unsettled size; the next showing centres it afresh.
The reviewers found nothing wrong in the tool-run rule.

**The GM Test Panel (2026-12-22).** The panel was a strip 240 px wide of hand-made tan boxes with
text down to 10 px, six sections that folded and scrolled in a 480 px window. It is a window of
the kit now (`scenes/test_panel_window.tscn`, `scripts/test_panel_window.gd`), a tab per kind of
tool and nothing to scroll: Self (health, fling, fly, the obstacle view, XP, coin, the test
quest), Items, World (the clock and the spawns), Combat and Factions. `scripts/test_panel.gd`
still says what every button does, and every action is as it was; one row builder makes every
row of buttons. Every button the old panel had is still there by its words, except that the five
flight buttons are a row captioned "Fly m/s" reading 10, 25, 50, 100 and Land. The four buttons
that take something away (Trigger Death, Clear Money, Despawn All Enemies, Take 20 dmg) are
written in the kit's warning colour. The window first stands at the right of the screen, clear
of the spell bar and the clock; its close button hides the panel and says `/testpanel` brings it
back.
- Items: the picker is the kit's own list (`UIRowList`), four whole rows with each item's picture
  and kind (the engine's list drew a cut row over its own frame). A right click on a row asks for
  that item, as a right click takes one from a corpse.
- The chat said "Granted 5x Bread Loaf." the moment the request left, whatever the server then
  did, and said it even with no connection. It says what was asked ("Asked the server for 5x Bread
  Loaf."), and with no connection says only that. Crafting Materials used to print "not connected"
  thirty-four times, once a stack; it says it once.
- The Named drop-down reads the names the game uses (Rotfang), not the table's keys.
- `tools/probe_test_panel.gd` (70 checks; seven fail with three faults planted) and
  `shot_windows.gd --gm`. `check_window_fit.gd` now judges the Test Panel, and **every page of
  every tabbed window** (it used to judge only the page a window opens on): 26 windows and 11
  more pages, all clean; a fault planted on a hidden page fails it. The geometry probe records
  only the first three rows of a list: with the picker a real list, the fixture would otherwise
  have grown by 1,800 lines and changed with every item added to the game.

**The debug console (2026-12-22).** The console was a box 960 by 540 drawn in code at a fixed
spot, with 11 px text, that could not be moved or sized and closed on Escape before anything else
did (a live cast, a window above it). It is a window of the kit (`scenes/debug_console.tscn`): it
drags by its header, takes a new size from its edges or the grip in its corner, comes to the
front on a click, and Escape closes it by the HUD's one rule (a carried skill, then a cast, then
the window on top). The log is 14 px in a well; an error, a fight line and a plain line take the
kit's colours and a warning keeps one amber whatever colour the UI is turned to. Backtick and
`/console` show and hide it as before.
- `ResizeGrip` (`scripts/resize_grip.gd`) is the kit's grip put to use at last: a piece a window
  drops into its bottom row, which sizes the `DraggablePanel` it is in from that corner. The chat
  windows can take one when they are next touched.
- Found on the way, in every window that can be resized: sized from its left or top edge past
  its least size, a window stopped shrinking and went on moving, so it slid across the screen
  (300 px in the probe). `DraggablePanel` now stops at what the window holds, with the far edge
  where it was.
- `tools/probe_debug_console.gd` (28 checks; five fail with three faults planted). The click
  check scans the console like any window; its special cases are gone.

**A review of the windows built before 12-22, and its fixes (2026-12-22).** Six read-only
reviewers went through the eighteen older window scripts in three groups, each finding then put
to a second reader to refute (24 findings, 23 held; notes kept in the session's scratch folder).
Not covered: the theme machinery (`rime_theme.gd`, `ui_theme.gd`, `icons.gd`, `glyphs.gd`). All 23
are fixed, each with a probe check that fails when the fix is taken out (30 faults planted, each
caught).
- **The keyboard is the player's** (`hud.gd`, two rules for every control in the world's
  viewport, whichever layer it is on). A button, tick box, slider or drop-down that was clicked
  kept the focus, and Space (Jump) or Enter then pressed it again: the merchant's Buy bought
  another, the journal's Abandon dropped the quest chosen next, a loot window's Take took the
  next row, a trade's Accept accepted an offer the partner had since changed. Such a control
  now lets go when the click that focused it is over (not sooner: a button gives up its press
  when it loses the focus), and at once when it was handed the focus without a click; a
  drop-down lets go when its menu closes. Second rule: a number typed into a box and not entered
  is taken when anything else is pressed. The bank's Deposit, Withdraw and Exchange take no
  focus, so the box never knew it was done with: Exchange sent the 100 the box held while it
  read 5000. (The box itself takes a typed number a frame late, so the rule applies it on the
  press.) Found while proving these, a third of the same family: a press on a number box's
  arrow hands the box's field the focus as if it were being typed in, and the body takes no
  movement keys while a text field has it, so after an arrow the player stood rooted; the field
  lets go when the arrow is let go, and an arrow pressed after a number was typed steps from the
  number typed. `tools/probe_keyboard_rules.gd`, 26 checks.
- **A chosen row is the thing chosen, not its place.** The merchant's Sell list and a loot
  window kept the chosen row by its number through a rebuild, so lifting an item into the hand,
  or another player taking a stack, moved the choice to a different item and Sell or Take acted
  on that one. Both find the chosen stack again, and choose nothing when it is gone.
- **A question about the held item is for that item.** Drop and Destroy named the stack in hand
  when asked and acted on whatever the hand held when answered. Both are asked through
  `Inventory.ask_about_held`: the question comes down the moment the hand no longer holds what
  it named, and a Yes that arrives anyway does nothing.
- **The trash cell is pressed like any cell.** The inventory tested the cell's rectangle from its
  own `_input`, so a click on a window lying over the cell asked to destroy the held item, and
  a click there while a question was up was swallowed. It is the cell's own press now; the
  rectangle tests and the search for the Character window are gone.
- **The question and the disconnect notice have layers of their own** (50 and 60: over the HUD,
  the loot windows' layer 5 and the Test Panel's 10, under the held item's 100). A loot window
  used to lie over the Drop question. The tools that looked for the two among the HUD's children
  look one level down.
- **The target frame goes when its target leaves the world.** A despawn only frees the node and
  nothing cleared the target, so the frame kept the name and bars of something gone. `Combat`
  clears the target when its node leaves the tree, and no longer takes a freed target for "no
  target already". `Targeting` keeps the id of a target that despawned for a second, so a charm's
  replacement that arrives a frame after the despawn still takes the target.
- Smaller: targeting a pet left the last target's "target's target" row up (it then showed the
  player's own health); the target's buff icons were made again every frame, so none lived long
  enough to show its tooltip (they keep their places and take their times now); the pet plate
  jumped back under the group plate at every change to the group, even after the player had
  dragged it (`DraggablePanel.moved_by_player`); Follow stayed on the group plate after it was
  pressed, and a second press invited the player's target; a hotbar slot kept the last cooldown
  shade through a page turn, and an emptied gem kept its shade; a spell memorized into the gem
  that already held it left the gem half faded; a tooltip clamped to the screen's edge lay over
  the slot it described and took the mouse from it (tooltips never take the mouse now, and go to
  the slot's other side); a staged spell's row lost its light on a change of tab, and the click
  meant to choose it un-staged it; the book's hint did not follow the player sitting or
  standing; a key being waited for in Options was still waited for after a click elsewhere, and
  the next key typed anywhere was bound and saved; Armor on the Stats page did not follow the
  armor skills.
- New probes `probe_keyboard_rules.gd`, `probe_hotbar_slots.gd` and `probe_target_leaves.gd`
  (the real `Combat` and `Targeting`: a target that leaves, and a charm's replacement in the
  same frame, a frame late, and the three cases where it must not take the target); new checks in
  `probe_overlays.gd`, `probe_reading_windows.gd`, `probe_utility_windows.gd`,
  `probe_hud_pieces.gd`, `probe_character_window.gd` and `probe_held_item_bank_vendor.gd`. The playtest sheet gained
  sections 17 and 18 (102 rows).
- Seen then and fixed after (the next paragraph): a spell gem's tooltip was as wide as its
  longest line (815 px for one long description).

**The theme code read, and tooltips that wrap (2026-12-22, early morning).** The one part no
review had read, `rime_theme.gd`, `ui_theme.gd`, `icons.gd` and `glyphs.gd`, was read through by
one reader (no second opinion, so a weaker pass than the two reviews). Nothing was found wrong
in what the code does. Fixed: comments in `ui_theme.gd` that still described brass and wood, and
one in `rime_theme.gd` that sat under the wrong function. Found and left for the user's word,
since deleting is theirs to call: twenty names in `UITheme` that nothing reads any more (a
whole-word search of `scripts`, `autoloads`, `tools`, `scenes`, `data`, `addons` and `assets`
finds each only inside `ui_theme.gd`): the functions `make_stylebox`, `make_button` and
`set_all_margins`, and the colours `C_BORDER`, `C_SCREEN_BG`, `C_PANEL_BG`, `C_SLOT_BG`,
`C_TOOLTIP`, `C_SELECTED`, `C_BTN_NORM`, `C_BTN_HOVER`, `C_BTN_LOCKED_BG`,
`C_BTN_LOCKED_BORDER`, `C_BTN_LOCKED_TEXT`, `C_CONFIRM_BG`, `C_CONFIRM_BG_HOVER`,
`C_CONFIRM_BG_DISABLED`, `C_CONFIRM_BORDER_DISABLED`, `C_COINS` and `C_BAR_BG`.

Tooltips had two faults. The hotbar placed its own tooltip and never wrapped it (a gem with a
long description gave one line 815 px wide). The windows' tooltips were wrapped by the label
itself, and a label that wraps its own text learns its height a frame after its width, while a
tooltip is sized and placed the moment it is shown: measured in a hidden-window run, the first
long tooltip after a short one stood 593 px tall for words that need 154, with empty space under
them, until it was shown a second time. Now one helper, `DraggablePanel.wrap_tooltip`, puts the
breaks into the text itself, between words, at `TOOLTIP_WRAP_WIDTH` (320 px);
`show_tooltip_beside` (every window) and the hotbar both call it, and no label wraps its own
text. Measured after: 352 by 154 at once on both paths; a short tooltip is still as narrow as
its words; a single word wider than the limit keeps a line to itself. `probe_hotbar_slots.gd`
gained three checks (16): a long description is wrapped with no line over the limit, no word is
lost at a break, and a long tooltip after a short one is, the moment it is shown, the size it
settles at. Three planted faults (the hotbar not wrapping, the label left to wrap itself, a break
dropping its word) each failed one. Two pictures looked at (a hotbar slot's tooltip and a
gem's). The playtest sheet gained two rows (104).

## 6. Verification

After each window: all client checks (30 with the icon, glyph and window fit checks) and all
probes (59 by the end: the chat line, Character window, reading windows, HUD pieces, utility
windows, overlays, launcher, menu windows and tool run probes, and the three the second review
added) green against
`F:\Projects\server`; `tools/fixtures/window_geometry.txt` re-recorded on purpose each time (the
layout changed by design); the pictures looked at.

**A scratch export (2026-12-22, `67e61df`).** The UI reads three `.json` files when it starts
(`data/rime_kit.json`, `data/icons.json`, `data/glyphs.json`), and no build of this project had
ever read a `.json` of its own at run time before the kit, so the branch was exported once to a
scratch folder (a release export, stamped `67e61df`, never for sending; the working tree was not
touched and the files were deleted after). The three files are in the pack, with the kit's
pictures, the 372 icons, the glyphs, the font and the theme. Run from inside the export, all
passing: a plain headless boot to the login screen with no error, `check_wire_layer.gd`,
`probe_hotbar_slots.gd` (16), `probe_keyboard_rules.gd` (26), `probe_launcher.gd` (82),
`probe_overlays.gd` (75) and `check_window_fit.gd`. The plain boot is a game start, so it began
this machine's `debug.log` again, as any launch does; the probes, run with `-s`, write
`ToolRun`'s own files.

## 7. Not done yet

A drop-down's own list
still marks the chosen item with the engine's round dot (the kit has no such piece). The playtest
sheet is `docs/playtest_notes/ui_rime_checklist.md` (109 rows, the whole set, written 12-22). Every
window has had a review pass and its fixes; the theme machinery (`rime_theme.gd`,
`ui_theme.gd`, `icons.gd`, `glyphs.gd`) has had one reader and no second. (2026-12-22: the
twenty unused `UITheme` names were deleted on the user's word, section 9; the class emblem
grid, the chat grip and the inventory inside the Character window, which this list used to
name, are built: section 10.)

## 8. Astra, the same night: the closed roads (not in the game)

Kept here because no other note has it. While the UI was rebuilt, Astra worked on piece 47 of
`docs/design/world_art_list.md` (the three closed roads) in
`Project_Dawn_Source/astra/closed_roads/`: the east road's rockslide and the north road's fallen
trees. *(Corrected 2026-12-22: this line said the gnolls' barricade at the south door was not made.
It was, in the first round, with the beach wreck, `export/jaw_*.glb` and `eye_bow.glb`, and both
matched their paintings; the user has not judged them. The row is not ticked because none of the
four is in the game.)*

- **v2 and v3** kept the game's old collision outlines ("no solids moved") and stayed boxy: the
  outlines were the placeholder boxes, so anything built to them is a box with a skin.
- **v4** dropped that, on the user's rule of 12-21 (Astra designs from scratch; a concept painting
  first; the game is fitted to the design): `build_closed_roads.py` rebuilt both masses from the
  concepts and hands back new outlines, `export/solids_v4.json` (771 solids east, 460 north).
  Triangles near and far: 12,962 and 1,554 east, 12,672 and 1,624 north. It is the first pass
  that matches its concept (a ragged star of roots over a fallen trunk; a slope of angular
  slabs). Pictures: `F:\Projects\terrain_sample_renders\closed_roads\` (the `v4` files and
  `closed_roads_concept_v3_v4.png`).
- **Not in the game, and not started:** new outlines mean a new obstacle file on both sides,
  the server's proofs run again (the doors stand where the zone ends: nobody walks or climbs out
  over them), a raised minimum client, a zip and a redeploy. Astra's own note: climbing and the
  joins with the ground are untested in game. It waits on the user's word that v4 is liked.
- Astra's allowance when the runs stopped: 84% of the week used (it resets Saturday 2026-12-26,
  15:45 MST), 52% of the five-hour window. A from-scratch model run cost about 3% of the week,
  so no more were started without the user's word.

## 9. Merged, pushed and exported (2026-12-22, morning)

The user, on the morning's report: "merge the UI and export the zip", and on its six questions:
closed roads v4 with the launcher's painting, the old stone landmarks v4 and the three terrain
proposals "Show me" (35 pictures sent, nothing decided yet); the twenty unused `UITheme` names
"Ok" (deleted); the three optional pieces (a class emblem grid on New Character, a grip on the
chat windows, the inventory inside the Character window) "yes" (not built yet); Astra's
remaining allowance "Not until we know what we are making" (no runs).

- **The twenty names are gone** (`5b42839`): `make_stylebox`, `make_button`, `set_all_margins`
  and the seventeen colours listed at the end of section 5. `ui_theme.gd` is 168 lines (it was
  249). The whole-word search was run again first (each name found only inside the file), and
  all 30 checks and 59 probes pass after it.
- **The notes inside the zip** (the same commit): `README_FOR_TESTERS.md` opens with the new-look
  build (the P key gone, the new button names, UI Colour); `CHECKLIST_FOR_TESTERS.md` names the
  buttons as they now read (a loot window's Take all, where it said Loot All; the group plate's
  "Group: invited" and Follow; "You have died") and has six rows for the new windows (29c to
  29h). Each label was read from the scripts first.
- **The merge:** the deploy branch fast-forwarded to `feat/ui-rime` in the main checkout
  (`b2a46eb` to `5b42839`, 1,260 files). There: an import (its first pass logs 211 errors, the
  project theme loading before its pictures had been imported; a second import logs none), then
  all 30 checks against the deploy server (`2c2af02`) and all 59 probes, none failing. Pushed by
  name.
- **The export** from the main checkout (clean, pushed and imported): `--export-release`,
  `[BuildStamp] stamped 5b42839 (2026-12-22T14:02:28)`, no dirty or debug mark, the DLL unchanged
  (`76602e72`). `builds/ProjectDawn-alpha-5b42839.zip` (122,734,667 bytes: the exe, the console
  exe, the DLL, the README and the testers' checklist) replaces `b33c792`.
- **From inside the unpacked zip:** `check_wire_layer`, `probe_launcher` (82),
  `probe_keyboard_rules` (26), `probe_overlays` (75), `probe_hotbar_slots` (16),
  `check_window_fit`, `probe_character_window` (27), `check_window_click_blocking`, `probe_town`,
  `probe_zone_world_loads`, `check_zone_scenery` and `probe_creature_models` all pass. Two plain
  boots to the login screen with no error line: one as a new player (no saved files), one with
  a copy of this machine's saved settings, hotbars and spell bars. Both ran with `APPDATA`
  pointed at a scratch folder, which moves `user://` for that one process, so the player's own
  `debug.log` was not touched (its time and size were the same before and after).
- **Client only:** no server change, nothing on the wire, the minimum client unchanged (0.9.3),
  no redeploy of its own. It needs the server at `2c2af02`, as `b33c792` did (that redeploy is
  the user's; the host did not answer over SSH this morning, so which build it runs was not
  read). A `b33c792` zip still logs in and draws the old UI.
- **Not done:** the three pieces the user said yes to; a second reader for the theme code, for
  the second review's fixes (`a6a3df0`) and for the tooltip change (`67e61df`), which were
  checked by probes and planted faults only; `ui_rime_checklist.md` (104 rows) is unrun.

## 10. The three pieces the user said yes to (2026-12-22, morning)

All three are on `feat/ui-rime`, client only, local: not merged, pushed or exported. No server
change, nothing on the wire, no minimum client raise. The `5b42839` zip does not have them.

### 10.1 A grip on the chat windows (`d31892f`)

A chat window could be sized only by its edges, which nothing shows. A `ResizeGrip` (the three
strokes the debug console has) now sits at the right end of each chat window's entry row and
sizes the window from its bottom right corner, down to what its tabs and entry need. It takes
its own press, so a press on it does not open the line for typing. `probe_chat_line.gd` (29
checks) drags it both ways with real mouse events. The layout record was re-recorded on
purpose: the line is 20 px narrower and the grip is new, nothing else moved.

**A chat window's size was saved only on a clean quit (older than the branch; fixed in
`54022e3`).** A dragged window's place was saved when the mouse let go; a sized window's
size was not, by edge or by grip, so it lasted only until the game was closed by its window's
X. `ChatWindow` now reports the end of a resize (`resize_ended`) and the manager saves the
layout then. Only a resize that changed the window is reported (a plain click on an edge or on
the grip begins and ends one too, and would have written the settings file each time). Three
more checks in `probe_chat_line.gd` (32); three planted faults each caught.

### 10.2 A class emblem grid on New Character (`d31892f`)

The class was a drop-down of eighteen names with one small emblem beside it. It is now the
eighteen emblems as a grid, nine across and two down (`UISlot` cells of 44 px): a click chooses
a class, the chosen cell is lit, its name stands beside "Class" and its description under the
grid, and the mouse over a cell names it. With the grid clicked the arrow keys walk it and the
class follows; Enter there creates the character. What is sent to the server is built in one
place (`login.gd` `create_request`) from the cell that is lit, so the lit class and the class
asked for cannot differ. `probe_launcher.gd` clicks every cell and walks the grid.
The server decides what a character may be, as before (`CREATION_RACES`, `PLAYABLE_CLASSES`).

**Tab changed the class (found reading it again the same morning, fixed in `f080a48`).** A
cell takes the class when it takes the keyboard, and Tab went cell by cell, so tabbing on from a
chosen class to Create left the LAST class chosen, and Shift+Tab back to the name left the
first. The lit cell said so, but nobody tabbing to a button looks back at the grid. The grid is
one stop for Tab now, as a group of radio buttons is: Tab from any cell goes to Create and
Shift+Tab to the race, and Tab into the grid from either side lands on the class already
chosen. The arrows come in the same way: Down from the race and Up from Create or Cancel land
on the chosen class, where they used to land on whichever cell stood nearest (Up from Create
chose the Paladin). Five more checks in `probe_launcher.gd` (93), held on the top row's last
cell so the nearest cell to a button is another class; with the fixes taken out the probe reads
the class as Blood Mage after one Tab and Paladin after Up from Create.

### 10.3 The inventory inside the Character window (`01ee768`)

The user asked for this three times (2026-05-02, 05-05 and 12-22). The inventory window is gone;
what it held is the right-hand column of the Character window (`scripts/inventory_panel.gd`,
`scenes/inventory_panel.tscn`, class `InventoryPanel`): a caption, the eight base slots two
across, the purse as a column of four coins, Stack all and the trash can. The window is 611 by
682 (it was 452 by 682; the height did not change).

- **One window, two keys.** `C` and `I` both open and close it (`hud.gd`); the HUD has no
  inventory window of its own. In Options, Keybinds, the rows read Character Window and
  Inventory.
- **Nothing about a move changed.** The column's click rules are the old window's, line for
  line: a left click lifts into the server's cursor slot or places from it, a right click uses,
  equips, opens a bag or (bank open) deposits, and the trash can asks about the held stack
  through `Inventory.ask_about_held`. The client still changes nothing by itself.
- **The window hands itself to the column once** (`InventoryPanel.attach`): a slot's tooltip is
  the window's own, a bag opens beside the window, and closing the window closes the bags. A
  component cannot add the tooltip to its window from its own `_ready` (the engine refuses a
  child added to a parent that is still setting up), which is why the window does it.
- **A bag opens on the screen whichever edge the window stands at.** It opens at the window's
  right, at its left where the screen ends, and is kept on the screen when there is room on
  neither side (`_bag_place`). The old rule was "at the right, always", so a bag opened past
  the screen's edge when the inventory stood at the right: a right click that seemed to do
  nothing. Older than the branch, and likelier now that the window is wide.
- **`CoinRow` can stand as a column** (`stack_vertically`); it extends `BoxContainer` now (an
  `HBoxContainer` cannot be turned).

Held by `probe_character_window.gd` (50 checks, 27 before): one inventory column and it is this
window's, `I` closes and opens the window, a carried stack shows with its count, the purse
follows the wallet and is a column, the mouse over an item shows the window's tooltip on the
screen and it goes when the mouse leaves, a right click on a bag opens it beside the window with
its slot lit, closing the window closes the bag, a bag opens at the left with the window at the
right edge and on the screen with room on neither side, an emptied slot's bag window goes, and
every piece of the column lies inside the window. Eleven faults planted one at a time are each
caught (the window never handing itself over; the `I` key dead; a bag always at the right; no
clamp; bags left open; the purse a row; a slot not refreshed; an open bag's slot unlit; the
tooltip left up; the purse not following; a second window in the HUD).

The layout record was re-recorded on purpose: the inventory window's 136 lines are gone, the
Character window's lines moved under the new column box, and one row of the keybind list is
narrower. All 30 checks and 59 probes pass on the branch.

### 10.4 Found on the way

- A first label for the `I` key's row ("Inventory (Character Window)") made the keybind list 89
  px wider; the layout record showed it. It reads "Inventory".
- `shot_windows.gd --character` named a node path that the new column box moved and threw a
  script error; fixed, and its three windows stand closer so they fit the screen. Its
  all-windows picture had the quest journal lying on the wider Character window; the windows
  are placed clear of it.
- A probe that types a variable as a class which uses the autoloads (`BagWindow`) logs a
  compile error before the autoloads exist and then runs anyway; the probe's variables are
  untyped.

### 10.5 A second reader that read nothing, and my own second read

A read-only review by other agents (three reviewers, a verifier each: the combined window; the
grid and the grip; the two fix commits `a6a3df0` and `67e61df`, which have never had a second
reader) was started at 08:00 and **read nothing**: all three reviewers stopped at once on the
plan's five-hour usage limit, having spent about 0.9 million tokens loading their instructions.
Two mistakes of mine: the limit reset at 08:10, not 08:00 as I had assumed, and the agents were
of the kind that loads the whole of `CLAUDE.md` (652 KB) before reading a line (the review of
the night before used the kind that does not, and cost the same for six agents and seventeen
real findings). It was not started again; that is the user's call.

So the second read of the three new pieces was my own, which is not an independent one. It
found five things, all fixed with a check each and a planted fault each:

| Found | Where | Fix |
|---|---|---|
| Tab walked the class grid cell by cell and changed the class on the way to Create | `login.gd` | `f080a48` |
| An arrow key coming into the grid chose the cell nearest (Up from Create: the Paladin) | `login.gd` | `6394214` |
| A chat window's new size was saved only on a clean quit | `chat_window.gd`, `chat_window_manager.gd` | `54022e3` |
| A plain click on a chat window's edge or grip would have written the settings file | `chat_window.gd` | `6394214` |
| A bag opened past the screen's edge with the window at the right | `inventory_panel.gd` | `01ee768` |

The old inventory window's script was compared with the column's line by line (`git diff -M`):
the only differences are the ones section 10.3 lists. The merchant's Sell list was read again
for the rule that a chosen row is the stack chosen: it re-finds a stack by where it lies (place
and slot), which is unique. **Not read by anyone but their author:** the rest of `a6a3df0` and
`67e61df`, and the theme code.

### 10.6 Calls made, the user's to overrule

`C` and `I` both open the one window (the `I` key could have been dropped); the purse is a
column of four numbers with the coin's name on the mouse-over; the class grid is nine by two;
Enter on the grid creates the character; a bag opens at the right first and the left second.

## 11. Experience is never a number (2026-12-22, midday)

The user: "I don't want numbers assigned to the XP bar. Players won't see experience by number,
instead they will see "You gained experience." Or "You gained party experience."" An old comment
in `combat_log.gd` said the same ("no number per playtest feedback"), and the numbers had come
back since, so this time a check holds it.

| Where | Before | Now |
|---|---|---|
| Player frame | the bar and `251617 / 547000` | the bar alone, run out over the room the number had |
| Character window | the bar, a percent, and the count under the mouse | the bar alone, the same way |
| Chat, a kill | "You gained 263 experience!" / "You gained 263 party experience." | "You gained experience." / "You gained party experience." |
| Chat, a quest's reward | "You gained 300 quest experience!" | "You gained experience.", in a group too |
| Chat, a death | "You lost 89 experience points." | "You lost experience." |
| Floating text (Options, off by default) | "+263 XP" | "+XP" |

The quest line replaces a wording the user asked for in July ("You gained X quest experience!"):
two sentences are the whole set now, and a quest's reward is never called party experience. The
resurrection offer still names the share of the lost experience it gives back (it describes the
spell), and the GM Test Panel keeps its grant buttons. Client only: the server still sends the
amounts, which the bar needs, so a modified client could print them; that is not an exploit.

Held by `tools/check_experience_unnumbered.gd` (in `check_all.ps1`, now 31 checks): the server's
own message with numbers found nowhere else, alone, in a group, as a quest's reward in a group and
as a death, and every text in the client read for the amount, the total, what is left and the
percent. Seven faults planted one at a time are each caught. The layout record was re-recorded on
purpose: only the two XP rows and the columns beside them moved (the label column by a pixel).

**Known, older, left alone:** the wire does not say why experience came, so what a resurrection
gives back, or a GM's grant, reads "party" to a player in a group.

## 12. The three pieces and the experience lines merged, pushed and exported (2026-12-22, midday)

The user: "Make the change on the UI branch. If we need to merge and push again, that is fine."

- **The merge:** the deploy branch fast-forwarded to `feat/ui-rime` (`c6f160e` to `3b09f59`): the
  class emblem grid, the chat grip, the inventory inside the Character window (section 10) and the
  experience change (section 11). On the deploy checkout, after an import: all 31 checks against
  the deploy server (`2c2af02`) and all 59 probes, none failing. Pushed by name.
- **The export:** `--export-release`, `[BuildStamp] stamped 3b09f59 (2026-12-22T17:26:53)`, no
  dirty or debug mark, the DLL unchanged (`76602e72`). `builds/ProjectDawn-alpha-3b09f59.zip`
  (122,751,981 bytes) replaces `5b42839`.
- **From inside the unpacked zip:** `check_wire_layer`, `check_experience_unnumbered`,
  `check_window_fit`, `check_window_click_blocking`, `check_zone_scenery`, `probe_launcher`,
  `probe_keyboard_rules`, `probe_overlays`, `probe_character_window`, `probe_chat_line`,
  `probe_hotbar_slots`, `probe_town`, `probe_zone_world_loads` and `probe_creature_models` all
  pass; a plain boot as a new player reaches the login screen with no error line.
- **Client only:** no server change, nothing on the wire, the minimum client unchanged (0.9.3). It
  needs the server at `2c2af02`; the host did not answer over SSH again, so which build it runs
  was not read.
- **The zone questions:** the eight calls about the zone that wait on the user (the lie of the
  land, its size, the closed roads, the old stone landmarks, the camps, the launcher's painting,
  the sky, the weather), each with a pick and its pictures, are in one doc:
  https://claude.ai/artifact/2SPVZXGNPfpsvDjE4ias52
