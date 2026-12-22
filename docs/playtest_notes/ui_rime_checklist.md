# Rime Iron UI Playtest Checklist: 2026-12-22

Every screen and window of the game was rebuilt on one kit (Rime Iron, made by Astra): the
launcher, the HUD's standing pieces, every window, every pop-up, the GM Test Panel and the debug
console. Nothing about the rules of the game changed: the server is untouched, nothing new goes
over the wire, and every window still only shows what the server says. This sheet walks the whole
set once, looking for anything cut, hanging out of its window, unreadable, or behaving differently
from before.

**Build:** `builds/ProjectDawn-alpha-5b42839.zip` (merged, pushed and exported 2026-12-22; client
only: the R720 needs nothing beyond server `2c2af02`, and the `b33c792` zip still logs in and
shows the old UI). One seat, except
sections 10 and 11 (two seats) and section 15 (a GM account).

**Three pieces are newer than that zip** (built later on 2026-12-22 on `feat/ui-rime`, not merged
or exported yet): the class emblem grid on New Character (section 1's two emblem rows), the
grip on the chat windows (section 2's last row) and the inventory inside the Character window
(section 4's first five rows). On the `5b42839` zip those rows read differently: the class is a
drop-down, a chat window has no grip, and I opens an inventory window of its own. Run them on
the next zip.

Tip: the debug console (backtick) shows script errors a window might throw; a row that "does
nothing" plus a red line there is the real cause. Pictures of every window as built are in
`F:\Projects\terrain_sample_renders\ui_rime\`.

## Setup
- [ ] Unzip the new build and start it. notes:
- [ ] Have a character of at least level 5 with a few items, some coin, a bag, and a spell or two (a GM account can use the Test Panel for all of it). notes:

> **Known gotcha:** at a UI scale above about 125% (Options, Interface) the buff row can reach
> the target frame. Each HUD piece drags; note it, it is not a failure of the row you are on.

## 1. The launcher
- [ ] **Start the game** → a painting of Coldrun before dawn fills the window, the game's name in cold iron at the top left, the build's stamp at the bottom right, and one framed panel at the right titled Log In. Nothing is cut at the window's edges. notes:
- [ ] **Press Log In with the password empty** → a line in the warning colour says what is missing; nothing is sent. notes:
- [ ] **Log in** → the panel becomes Characters: a row per character with its class emblem, name and "Level N Race Class"; the first is already chosen. notes:
- [ ] **Press Down, Up, then Enter** → the chosen row moves with the arrows, and Enter plays the chosen character. (Come back with Log Out for the next rows.) notes:
- [ ] **Double click a character** → it plays. notes:
- [ ] **Press Delete on a character you can spare** → a question dims the panel: "Delete NAME?" with Delete and Keep. Escape or Keep changes nothing; Delete removes the row. notes:
- [ ] **Press New Character** → the view has a name field with a hint (2 to 24 characters), a race drop-down with its description under it, and the eighteen class emblems as a grid of two rows with the chosen class's name beside "Class" and its description under the grid. notes:
- [ ] **Click a few emblems, then press the arrow keys** → the one clicked is lit (and only it), its name and description show, and hovering one names it; with the grid clicked, the arrows walk it and the class follows, and Tab leaves the grid for Create (Shift+Tab for the race) with the class unchanged. Create a character and it is the class that was lit. notes:
- [ ] **Create a character** → the list comes back with the NEW character chosen, so one press of Play enters as it (not as the one chosen before). notes:
- [ ] **Press Play** → the Enter World screen: the same painting, the class emblem, the name, "Level N Race Class" and "Connected. Press Enter World to begin."; Enter on the keyboard goes in. notes:
- [ ] **On the Enter World screen press Quit** (start the game again after) → the game closes; the character is not in the world. notes:

## 2. The HUD at rest
- [ ] **Enter the world and touch nothing** → down the left edge: the player frame (name and level; HP, mana and stamina, each a bar with its numbers; XP, a longer bar with no number), the hunger plate under it; the clock at the top right (a sun by day, a moon by night); two bars of slots at the bottom; the chat window. No piece lies on another. notes:
- [ ] **Drag each piece by its body** (the player frame, the hunger plate, the hotbars, the chat window; the clock does not move) → it moves and stays where it is put; none can be dragged off the screen. notes:
- [ ] **Hotbar** → every slot is a framed square with its key in a tab; a spell or skill on a slot shows its picture; the page row reads "Page 1 of 10" and its two buttons step the page. notes:
- [ ] **Target a creature, then fight it** → the target frame shows its name, level and a hit point bar; once it has a target of its own (you), that target is a row at the frame's foot. The frame is exactly as big as what it shows. notes:
- [ ] **Kill a creature alone** → the chat says "You gained experience." with no number, and the XP bar moves in the player frame and in the Character window (C), with no number or percent beside either, nor with the mouse over them. notes:
- [ ] **Turn in a quest** → "You gained experience.", the same line, in a group too. notes:
- [ ] **Die once** (a level a creature can take it from) → "You lost experience.", no number, and both bars drop. notes:
- [ ] **Cast a buff on yourself** → an icon with the spell's picture appears beside the player frame with its time under it (minutes from a minute up); the mouse over it names it. notes:
- [ ] **Cast a spell with a cast time** → a small plate a little below the middle of the screen names the spell over a filling bar, and goes when the cast ends. notes:
- [ ] **Press Enter, type a line, press Enter** → the chat entry at the foot of the chat window takes the keyboard with the channel shown beside it; the line is said. Then W, A, S, D move the character at once (the field has let go of the keyboard). notes:
- [ ] **Press / (slash)** → the entry opens with the slash typed. Escape leaves it and the movement keys work again. notes:
- [ ] **Scroll the chat back and drag its edge** → a real scroll bar; the window takes a new size and long lines wrap to it. notes:
- [ ] **Drag the three strokes at the right end of the chat entry** → the window grows and shrinks from its bottom right corner, never smaller than its tabs and entry need; a press on the strokes does not open the line for typing. Close the game with the window's X and start it again: the chat window is the size it was left. notes:

## 3. The UI's colour
- [ ] **Escape, Options, Interface, UI Colour: pick a green** → every window, plate, button and tab turns green at once; the HP, mana, stamina and XP bars, the coins and the warning red keep their own colours; text stays readable. notes:
- [ ] **Open three windows of different kinds** (character, spell book, quest journal) → all in the new colour, each fading from a lighter shade at the top to a deeper one at the foot. notes:
- [ ] **Quit and start the game again** → the launcher and the game are still in the chosen colour. notes:
- [ ] **Press Reset beside the colour** → the UI is Rime Iron's own blue again. notes:

## 4. The Character window: who you are, what you wear, what you carry
- [ ] **Press I** → the Character window opens (there is no separate inventory window): the character on the left, a rule, and on the right a column headed Inventory with eight slots (pictures and counts), the purse as four coins one under another with their numbers, Stack all and the trash can. Nothing is cut and nothing hangs out of the window. notes:
- [ ] **Press I again, then C, then C again** → I closes the window, C opens the same window, C closes it: one window, two keys. In Options, Keybinds, the two rows read Character Window and Inventory. notes:
- [ ] **Right click a bag** → its window opens beside the Character window, at its right, and the bag's slot is lit while it is open. A second right click closes it. notes:
- [ ] **Drag the Character window to the right edge of the screen and right click a bag you have not opened yet** → the bag opens at the window's left, wholly on the screen. notes:
- [ ] **With a bag open, close the Character window (its key, its close button or Escape)** → the bag closes with it; opening the window again does not bring the bag back until it is right clicked. notes:
- [ ] **Left click an item** → it rides the mouse as a slot with its picture and count. Click an empty slot → it is placed. notes:
- [ ] **Hold the mouse over an item** → its tooltip appears beside the slot, wholly on the screen, also for a slot at the window's right edge. notes:
- [ ] **With an item in hand, click the world** → the screen dims and a question asks whether to drop the item (named, with how many) on the ground, with "Anyone who finds it may pick it up." and Drop / Keep. A click outside the question does nothing. Keep (or Escape) keeps the item in hand. notes:
- [ ] **With an item in hand, click the trash can** → a question names the item and how many, with "It is gone for good." and Destroy / Keep. Keep keeps it. notes:
- [ ] **Look at the window's left side** → name, race, class and level; five equipment slots down each side of a well holding the class's emblem and four bars; an empty slot wears a faint mark of what goes there. notes:
- [ ] **Click the Stats, Skills and Factions tabs** → Stats in two striped columns; a row per skill the class trains with a bar toward its cap; the alignment and every faction the server has told of. The window does not change size between pages. notes:
- [ ] **Press P** → nothing (the separate Paperdoll window is gone; its slots are on the Character window). notes:

## 5. The bank
- [ ] **Right click Thalia Mourne and open the bank** → her name on the window; two tabs, Coins and Items. notes:
- [ ] **Coins page** → both purses shown as coins; type an amount beside a coin and press Deposit, then Withdraw; a right click on a coin in a purse moves that whole stack across; the exchange is one row. notes:
- [ ] **Items page** → a choice of which vault a deposit goes to, then both vaults as slots with pictures; put an item in and take it out. notes:
- [ ] **Right click a bag kept in the vault** → its window opens and its slot is lit. notes:

## 6. The merchant
- [ ] **Right click a merchant and trade** → the merchant's name and trade; Buy and Sell as tabs over one list; each row a picture, a name and the price of one; a row you cannot afford is faint. notes:
- [ ] **Choose a row, set how many, buy** → the line under the list says what was ASKED ("Asked the merchant for ..."), the purse (coins) changes when the server answers. notes:
- [ ] **Sell tab: sell something** → the same, for what you carry. notes:

## 7. Spells, quests and talk
- [ ] **Press B** → the spell book opens on Spells (Skills is a second tab for a class with both); a row per spell with its picture and cost; the chosen one's page under the list (school, cast time, what it does, mana, range, recast); a line at the foot says what a click does next. notes:
- [ ] **Sit and memorize a spell into a gem; put a skill on a hotbar slot** → both as before; the gem and the slot show the picture. notes:
- [ ] **Press J** → Active and Completed as tabs; a row per quest with a mark for its state, its zone under the name, "Ready" at the right when it can be handed in; the chosen quest's text and objectives as ticked or unticked boxes; Abandon. notes:
- [ ] **Talk to an NPC** → the speaker's name on the title rail and their trade under it; the speech in a panel as tall as its text; the responses as numbered buttons. notes:
- [ ] **Read the notice board and a signpost in Coldrun** → every page fits its panel (a long page scrolls); nothing is cut mid-line. notes:

## 8. Loot, death and a new level
- [ ] **Kill something and right click the body** → whose remains they are, the coins as coins, a row per stack with its picture; a right click on a row or Take takes it; Take all. notes:
- [ ] **Gain a level** → "Level N" in large type over a rule and "You have gained a level", rising and fading over the world. notes:
- [ ] **Die** → the WORLD drains of colour and darkens at its edges while the HUD and the chat keep their colour; a skull, "You have died", and a count down to the return to the bind point. notes:
- [ ] **If the death took a level** → no banner cheers it. notes:
- [ ] **Loot your own corpse** → the same loot window. notes:

## 9. The notices above the hotbar
- [ ] **Sit** → a small plate above the hotbar says "Resting" with a mark. Stand → it goes. notes:
- [ ] **/camp** → "Making camp: N" counts down on a plate. Move → it goes. notes:
- [ ] **Carry more than you can** (a GM: 1,000 Copper a few times) → "Encumbered X / Y" on a plate; at twice what you can carry it reads "Overloaded X / Y" in red. notes:
- [ ] **With two notices up at once** → they stack, neither on the other nor on the hotbar. notes:

## 10. Group, pet and inspect (two seats)
- [ ] **Invite the other seat and form a group** → the group plate: "Group", the loot rule as a mark, a row per member with a crown on the leader, the level and class ("12 WAR") and three slim bars; Invite and Leave. notes:
- [ ] **Kill a creature while grouped, both within 200 m of it** → each of you reads "You gained party experience.", with no number, and each XP bar moves. notes:
- [ ] **Summon or own a pet** → a plate under the group's: the pet's name and level, a hit point bar, and five commands as marked buttons whose words show under the mouse. Each command works. notes:
- [ ] **Right click the other player (within 20 m)** → the Inspect window: their name and ten slots laid out as on the Character window, each naming what it holds; a piece's tooltip under the mouse. notes:
- [ ] **/track** → a list of what is alive within 60 m, nearest first (name, level, metres), refreshed every two seconds, opening against the screen's right edge. notes:

## 11. Trade and a resurrection (two seats)
- [ ] **Hold an item and click the other player** → the trade window: who it is with; eight slots a side with pictures; a word per side saying whether that side has accepted; your coins as four amounts, theirs as a purse; Accept and Cancel. A completed trade moves the goods. notes:
- [ ] **One seat dies; a Cleric or Paladin casts a resurrection on the corpse** → the dead seat gets a window saying who offers, what accepting does and the share that comes back, with Accept and Decline. Escape does NOT answer it. notes:

## 12. Tradeskills and options
- [ ] **Press K the first time after starting** → the tradeskill window opens wholly on the screen (its title rail is not above the top edge): the skill as a drop-down with its bar, recipes as rows, the chosen recipe's page. Combine answers "Crafting isn't available online yet." notes:
- [ ] **Escape with no window open** → Options: Graphics, Audio, Interface and Keybinds as tabs over Report a Bug, Quit Game and Apply. Drag it by its title; click it when another window is over it and it comes to the front. notes:
- [ ] **Keybinds: bind a key, close the window WITHOUT Apply, quit and start again** → the new key is still bound. notes:
- [ ] **Change a slider without Apply, close and reopen Options** → the page shows what is in force, not the change that was never applied. notes:

## 13. Chat settings and socials
- [ ] **Right click a chat window** → a menu in the kit's frame: New Window, Settings, Delete (Delete is grey while there is one window). notes:
- [ ] **Settings** → one window: the chat window's name, a tick per kind of line in three columns with Show all and Show none, how solid the window and its text are, the text's size, the channel its line starts on. Nothing changes until Apply; Apply says "Applied.", which clears at the next change. notes:
- [ ] **Type a text size and press Apply without Enter** → the typed size is taken. notes:
- [ ] **Right click a hotbar slot, Assign Social...** → the Socials window: the library as rows at the left (label, first line), the one being written at the right (a label of up to six letters, five lines), New, Delete, Save, and "Put on Slot N". notes:
- [ ] **Write a social with `/say hello %t`, Save, Put on Slot** → the slot shows it; pressing the slot says the line with your target's name. notes:
- [ ] **Delete a social that is on a slot** → a question first ("It comes off every slot that holds it."); Delete clears the slot too. notes:

## 14. Losing the connection
- [ ] **Have the server stopped while you are in the world (or pull the network cable for a minute)** → the screen dims and a framed window says Disconnected with the reason and how to come back, and Quit. Keys do nothing behind it. notes:

## 15. GM tools (a GM account)
- [ ] **/testpanel** → a window titled Test Panel at the right of the screen with five tabs: Self, Items, World, Combat, Factions. It drags; its close button hides it and the chat says /testpanel brings it back. notes:
- [ ] **Self: Full Heal, Grant 250 XP, Level Up, 1,000 Copper** → each works as before. Trigger Death, Clear Money, Despawn All Enemies and Take 20 dmg are written in red. notes:
- [ ] **Items: type "bread" in the search** → the list narrows to the names that hold it, each row with the item's picture and kind, the first chosen. Give Selected Item gives it at the quantity set; a right click on any row gives that row's item. The chat says "Asked the server for Nx ITEM." and the item arrives. notes:
- [ ] **World: tick Pause Cycle, press Noon, move the slider** → the sky follows and holds; untick it and within a minute the sky is back on the server's hour. Spawn Normal and Spawn Named spawn what the drop-downs name (the named ones by their real names). notes:
- [ ] **Factions: move a slider and press Set** → the line under the faction's name changes to the server's new standing; the number beside the slider is where the slider is. notes:
- [ ] **Backtick (`)** → the debug console opens as a window: it drags by its title, its edges and the three strokes in its bottom right corner resize it, and it never gets smaller than its contents. Lines are white, a fight line blue, a warning amber, an error red. notes:
- [ ] **With the console open, open the Character window over it and press Escape twice** → the first closes the Character window, the second the console. notes:

## 16. Regression: clicks, stacking and Escape
- [ ] **Open the bank and the quest journal so they overlap; click each in turn** → the one clicked comes to the front and takes the clicks on the overlap. notes:
- [ ] **Click a window's empty background while holding an item** → nothing drops; the click stays on the window. notes:
- [ ] **Left click the world, right drag the camera, right click an NPC** → targeting, the camera and talking work as before; a left drag that starts on a HUD piece moves the piece. notes:
- [ ] **Escape, repeatedly, with a skill carried, a cast running and two windows open** → the carried skill is put down first, then the cast stops, then the windows close from the top one down, then Options opens. notes:
- [ ] **Play a normal ten minutes** (fight, loot, sell, bank) → nothing is cut, overlapping or unreadable that this sheet did not ask about. notes:

## 17. The keyboard stays yours
Space is Jump and Enter opens the chat line. A button that had been clicked used to keep the
keyboard, so either key pressed it again.
- [ ] **At the merchant buy one loaf with the Buy button, then press Space** → you jump; nothing more is bought. The same after Sell, the journal's Abandon, a loot window's Take and a trade's Accept. notes:
- [ ] **Click any button, tick box, slider or drop-down in any window, then press W** → you walk: nothing but a text field holds the keyboard, and a text field gives it back on Enter or Escape. notes:
- [ ] **At the bank type 5 into the deposit box and click Deposit without pressing Enter** → 5 are deposited (it used to send the number the box held before). The same for Withdraw, Exchange and the merchant's quantity. notes:
- [ ] **Click the up arrow of a number box (the merchant's quantity, a bank amount), then press W** → the number goes up by one and you walk; the box does not hold the keyboard. notes:
- [ ] **In Options, Keybinds: click a key button so it reads "Press a key", then click another page or anywhere else** → the wait ends and the button shows its key again; the next key you type binds nothing. notes:

## 18. Fixes from the second review
- [ ] **On the Sell tab choose a stack, then lift a different item out of your bags into your hand** → the stack you chose is still the one lit, a row lower, and Sell sells it. Lift the chosen stack itself and nothing is chosen. notes:
- [ ] **Two players loot one body: choose the last row, and have the other take the first** (two seats) → your item stays chosen as the rows move up; if the other takes it, nothing is chosen and Take is grey. notes:
- [ ] **Hold an item, drag the bank over the trash can (the foot of the Character window's inventory column) and click the bank there** → the bank takes the click and no Destroy question comes. With nothing over it, a click on the trash cell asks. notes:
- [ ] **With a loot window open, hold an item and click the ground** → the Drop question is in front of the loot window, and the loot window is dimmed with the rest. notes:
- [ ] **Target a creature and wait for it to go** (kill it and let the body go, or a GM's Despawn All Enemies) → the target frame goes with it. notes:
- [ ] **Target a player who has you targeted, then target a pet** (two seats) → the small row for the target's own target goes; it does not stay and show your own health. notes:
- [ ] **Hover a buff icon in the target frame of a buffed player or pet** → after a moment its tooltip shows the buff's whole name. notes:
- [ ] **Drag the pet plate somewhere, then have someone join or leave your group** → the pet plate stays where you put it. notes:
- [ ] **Accept a group invitation with Follow** → the button goes back to Invite at once. notes:
- [ ] **Use a skill with a cooldown and turn the hotbar's page while it runs** → the slot on the other page has no shade; turn back and the shade is there with the time left. notes:
- [ ] **Drag the hotbar to the top of the screen and hover a slot; drag the spell gems to the left edge and hover a gem** → the tooltip is under the slot, or to the gem's right, never over it. notes:
- [ ] **Seated, memorize a spell into the gem that already holds it** → when it finishes the gem is drawn whole, not half faded. notes:
- [ ] **Seated, click a spell in the book, then the Skills tab, then Spells again** → the staged spell's row is still lit. Stand with the book open and the hint says to sit down; sit and it says what to click. notes:
- [ ] **Hover a hotbar slot or a spell gem whose spell has a long description** → the tooltip is a block of several short lines, about as wide as six slots, not one line across the screen. notes:
- [ ] **In the inventory column hover an item with a one-line tooltip, then at once one with a long description** → the second tooltip is just tall enough for its words: no empty space under them, the first time as well as the second. notes:

## Notes / observations
-
