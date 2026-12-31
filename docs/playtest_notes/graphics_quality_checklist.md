# Graphics Quality, Mist and Nightfall Playtest Checklist (2026-12-30, section 6 added 12-31)

Options, Graphics has a **Quality** row (Low, Medium, High), and the zone has mist: thick at dawn
and by night, all but gone by noon. The street lamps, the lit windows and night vision come with the dark and
no longer at 19:00, and the hills throw their shadows. Client only: it needs a zip exported after this
was merged (2026-12-31), no server restart. It waits until after the door.

| Level | What it is | Who starts there |
|---|---|---|
| Low | shorter, coarser sun shadows; lamps cast none | a machine whose graphics are built into the processor |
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
- [ ] **The same two seats at dawn beside a bank of mist** → it lies in the same place on both screens and drifts the same way. notes:

## 3. High
- [ ] **The market at midday, then the inn and Brom's shop** → shaded sides are a little deeper and warmer, rooms have depth, and no room is too dark to walk in. notes:
- [ ] **The back lanes behind the market at eight in the morning, at noon and at midnight, at High and then at Medium** → what you can make out at one you can make out at the other. notes:
- [ ] **Open ground far from any lamp at midnight, at High and then at Medium** → as dark at one as at the other. notes:
- [ ] **Stand in a room at High with others and a pet** → everybody is lit as the room is, nobody glows and nobody leaves a shadow behind where they stood. notes:
- [ ] **Run from the town to the deep wood at High** → no stutter to speak of; light on far walls may settle a moment after you arrive. notes:
- [ ] **Look down a narrow lane at night at High** → no lamp's light on the outside of a wall it hangs within. notes:

## 4. The mist
- [ ] **Watch from before sunrise to mid-morning in the wood or on the lowlands** (the Test Panel sets the hour: 06:00 to noon) → mist lies in banks near the ground, the sun lights it as it comes up, and it thins as the sun climbs: gone by about ten for most of the year, by noon at the game's midwinter. notes:
- [ ] **The same place at noon** → clear, but for a trace of it at midwinter. notes:
- [ ] **The quay and the market by night, from 21:00** → each street lamp has a soft glow round it; the far houses fade; you can still see what is ahead of you well enough to fight. notes:
- [ ] **The bay and a tarn by night and at dawn** → the mist lies on the water and meets the sky with no hard line. notes:
- [ ] **A Troll or a Gnome in the street by night** → the lamps' glow is no brighter than a Human sees it. notes:
- [ ] **Inside the inn and a shop by night and at dawn** → at most a faint haze round the lamps. notes:

## 5. Water, and what should be as it was
- [ ] **The bay, a river and a tarn at noon and at sunset, at each level** → the water looks the same at all three, and as it did before. notes:
- [ ] **Frame rate at Medium against the last zip** → about the same (the mist costs a little, and the sun's crisper shadows give most of it back). notes:
- [ ] **Lamplight at Medium stays behind its walls** → as `lamp_walls_checklist.md` has it. notes:

## 6. Nightfall, and the shade of the hills
A game year is five real days, so the hour the sun sets moves from evening to evening: 16:34 at
midwinter, 19:25 at midsummer.
- [ ] **Stand on Coldrun's quay from sunset until the stars are out** → the windows and the street lamps come up as the light goes, and burn at full in the dark; the town is never dark and unlit, whatever the hour. notes:
- [ ] **A Troll, a Gnome or any race that sees in the dark, out of doors through sunset and through sunrise** → you go on seeing the ground about as well as in the last daylight; the picture never jumps, never brightens after sunset and never goes black. notes:
- [ ] **The clock at the top right through a sunset** → its sun becomes a moon as it gets dark. notes:
- [ ] **Two seats, one with its computer's date set two days on before the game starts (put it back afterwards), both out of doors through sunset** → it gets dark for both at the same moment. (Days and not months: a game year is five real days.) notes:
- [ ] **Early or late in the day, stand before a hill or a row of tall houses with the sun behind it** → the ground is in its shade right up to where you stand; walk out of the shade and the sun is on you. notes:
- [ ] **Shadows near you at noon and in the evening (people, trees, eaves)** → their edges are crisp; no speckle on walls and slopes, and no shadow stands off from the feet of what throws it. notes:

## Notes / observations
-
