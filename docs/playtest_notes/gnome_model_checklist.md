# Gnome Race Model Playtest Checklist — 2026-07-11

> **Triage 2026-10-12** (the planner's week-5 chore, done early): five rows retired (Solo / Test Room / editor import), twelve worth a re-run (the model is still shipped: assets/models/characters/gnome/gnome.glb); four of them need a second seat.
> Rows flipped to `[-]` below carry the verdict and the reason after their `notes:`; the
> rows still open are the re-run: 32, 33, 34, 35, 40, 41, 44, 45, 54, 55, 56, 57 (line numbers as of the triage).

> **Triage 2026-11-01: moved.** It belongs to the art pipeline: step 6 of the review loop in `docs/design/meshy_asset_pipeline.md` (the in-game sign-off; the Gnome rows of `docs/design/art_assets_checklist.md`), not a planner sitting. It is out of date: it describes the July blockout, and `gnome.glb` was replaced on 2026-10-15 (`48ff037`, with `MODEL_FACING_YAW = PI`, checked only by a headless probe). Rewrite it for the current model before anyone runs it; the remote-view rows overlap `remote_facing_checklist.md`.

> **Triage 2026-12-12 (the door plan).** 12 open rows retired below, each with its reason; no row of this sheet is left for the door.

Verifies the first per-race character model: a Gnome character should render as `gnome.glb`
instead of the default 2 m capsule, for the local player (no server needed) and for other
players who see a gnome (server needed). Cosmetic only — collision/camera/nameplates still
use the capsule.

**Build prerequisite:** client only — no server rebuild. Open the project in **Godot 4.4.1**
and let the import finish (`gnome.glb` re-imports on first open). Section 5 (remote view) also
needs the Rust server running + launcher mode.

Reference — what's under test:

| Thing | Expected | Where |
|---|---|---|
| Gnome model | short (~1.1 m) blocky figure, plain grey/white, **no animation** | in world, 3rd person |
| Other races | unchanged 2 m capsule | regression |
| Framework/reference nodes | hidden (no stray box/plane around the gnome) | `hide_nodes` in race_model.gd |

> **Expected rough edges (not bugs):** the model is an early blockout — no rig, no walk
> animation (it slides), no textures (default grey material). Camera sits a bit above the
> head because collision is still the 2 m human capsule. All known; see the session note.

## Setup
- [-] Open project in Godot 4.4.1; wait for import to finish (Output panel settles). notes: triage 2026-10-12: RETIRED, an editor import check.
- [-] Check the **Output / Debugger** panel is free of red script errors on load. notes: triage 2026-10-12: RETIRED, an editor import check.

## 1 — Local gnome appears (no server)
This is the core "i want to see" test. Uses the offline solo path, no server required.

- [-] Click **Solo** → character creation → pick race **Gnome**, any class → enter world. notes: triage 2026-10-12: RETIRED, Solo / Test Room; the project is multiplayer-only.
- [-] Scroll out to 3rd person → you are a **blocky gnome**, not a capsule. notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] Gnome is **short** (roughly waist-to-chest of a normal capsule), not 2 m tall. notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] **Feet sit on the ground** — not sunk into the floor, not floating above it. notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] **No stray box or flat plane** wrapping / next to the gnome (framework hidden). notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.

## 2 — Orientation
The one thing I couldn't verify headlessly. If it fails, it's a one-line fix (`yaw` → `PI`).

- [-] Hold **W** to run forward → the gnome's **front faces the way it moves** (not moonwalking / running backward). notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] Turn with the mouse (right-drag) → body turns naturally, no weird tilt/lean. notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.

## 3 — First-person hide
- [-] Scroll all the way **in** to first person → the gnome model **disappears** (camera isn't stuck inside/behind the body). notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] Scroll back out → model reappears. notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.

## 4 — Regression: other races unaffected
- [-] Back to lobby → **Solo** → create a **Human** (or any non-gnome) → enter world → still the normal **capsule**, no errors. notes: triage 2026-10-12: RETIRED, Solo / Test Room.
- [-] **Test Room** button (defaults to a Troll) → spawns the normal **capsule**, no errors in Output. notes: triage 2026-10-12: RETIRED, Solo / Test Room.

## 5 — Remote view (needs Rust server + launcher mode + 2 clients)
Confirms a gnome reads as a gnome to *other* players, via the server-authoritative path.

- [-] Start the Rust server; launch **two** clients in launcher mode, each logged into a **Gnome** character; both **Enter World**. notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] Client A looks at Client B → B renders as a **gnome model**, not a capsule. notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] Nameplate still floats above B and targeting still works (click to target). notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.
- [-] One gnome and one non-gnome character → each sees the other correctly (gnome model vs capsule). notes: triage 2026-12-12: RETIRED from the door plan: moved to the art pipeline 2026-11-01, and the Gnome is now built and animated by script on feat/gnome-animation, whose own sheet replaces these rows.

## Notes / observations
-
