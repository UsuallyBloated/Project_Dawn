# Graphics Quality and Mist Playtest Checklist (2026-12-30)

Options, Graphics has a **Quality** row (Low, Medium, High), and the zone has mist: thick at dawn
and by night, none by noon. Client only: it needs a zip exported after this was merged, no server
restart. It waits until after the door.

| Level | What it is | Who starts there |
|---|---|---|
| Low | shorter, sharper sun shadows; lamps cast none | a machine whose graphics are built into the processor |
| Medium | the game as it was, with the mist | every graphics card |
| High | light thrown back by walls and ground, shade in corners | nobody until they choose it |

`debug.log` names the graphics card on its third line, and says `Graphics quality: ...` when the
zone loads and when the level changes.

## 1. The setting
- [ ] **Open Options, Graphics on your first login with the new zip** → Quality reads Medium on a card, Low on a laptop without one; hovering says what each is for. notes:
- [ ] **Choose Low, Apply; then High, Apply; then Medium, Apply** → the picture changes each time where you stand, with no relog. The first High may hold the picture for up to a second. notes:
- [ ] **Leave it at Low or High, quit, log in again** → it is as you left it. notes:
- [ ] **Read the top of `debug.log`** → your graphics card by name. notes:

## 2. Low
- [ ] **Walk the market and the deep wood at Low, then at Medium** → Low is smoother on a weak machine, and nothing is missing but the far shadows and the lamps'. notes:
- [ ] **Two seats at the same spot by night, one at Low and one at High, looking at the same creatures** → each sees them from as far off, through the same mist. notes:

## 3. High
- [ ] **The market at midday, then the inn and Brom's shop** → shaded sides are deeper and warmer, rooms have depth, and no room is too dark to walk in. notes:
- [ ] **Stand in a room at High with others and a pet** → everybody is lit as the room is, nobody glows and nobody leaves a shadow behind where they stood. notes:
- [ ] **Run from the town to the deep wood at High** → no stutter to speak of; light on far walls may settle a moment after you arrive. notes:
- [ ] **Look down a narrow lane at night at High** → no lamp's light on the outside of a wall it hangs within. notes:

## 4. The mist
- [ ] **Watch from before sunrise to mid-morning in the wood or on the lowlands** (the Test Panel sets the hour: 06:00 to 10:00 in winter) → mist lies in banks near the ground, the sun lights it as it comes up, and it is gone by about ten. notes:
- [ ] **The same place at noon** → clear. notes:
- [ ] **The quay and the market by night, from 21:00** → each street lamp has a soft glow round it; the far houses fade; you can still see what is ahead of you well enough to fight. notes:
- [ ] **The bay and a tarn by night and at dawn** → the mist lies on the water and meets the sky with no hard line. notes:
- [ ] **A Troll or a Gnome in the street by night** → the lamps' glow is no brighter than a Human sees it. notes:
- [ ] **Inside the inn and a shop by night and at dawn** → at most a faint haze round the lamps. notes:

## 5. Water, and what should be as it was
- [ ] **The bay, a river and a tarn at noon and at sunset, at each level** → the water looks the same at all three, and as it did before. notes:
- [ ] **Frame rate at Medium against the last zip** → about the same (the mist costs a little: about a tenth less on a chip built into the processor). notes:
- [ ] **Lamplight at Medium stays behind its walls** → as `lamp_walls_checklist.md` has it. notes:

## Notes / observations
-
