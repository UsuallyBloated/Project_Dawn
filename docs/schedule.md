# Project Dawn: Schedule to a Playable Friends Build

**Target:** a small group of trusted friends can log in from their own homes, group up,
level, die, corpse-run, and quest for an evening without hitting a wall or breaking the game.

**Created:** 2026-07-16. **Target date: Friday 2027-01-15** (user, 2026-12-12, and 2026-12-28: "Friday jan 15th will be the door date"; it had been written as a Thursday; the week-by-week road is
`docs/schedule_detail.html`, the rows to play are `docs/playtest_notes/door_master_checklist.md`). Paused from
2026-11-19 to 2026-12-12 (the friends were busy that evening, so the door did not open). Before that 2026-11-19 (a Thursday), slipped from 2026-11-12 on
2026-11-13 (user call: the invites had not gone out, so the share links and the zip go out early
in the week and the last pre-door rows run on it; pure calendar, the build being the zip made on
11-11). *(Third slip: 2026-11-08 to 11-12 on 2026-11-05, the friends busy on the 8th; it carried
the November bump in front of the door, the user's call the same day: the hills, the facing and
the held-item cursor reach the friends on their first evening instead of after it. Second slip: 2026-10-05 to
11-08 on 2026-09-27, a week away from the desk; pure calendar, not scope: phase 4's content
landed COMPLETE and fully playtested four days inside its window, the three-hour bar stands,
and the gap was the window for the decided build queue (bags-on-cursor, dead-XP filter, pet
interim A, trade slice 1, the NaN Move guard) plus the small deferred playtest checks. First
slip: 2026-09-14 to 10-05 on 2026-09-09, the mechanical re-base of the then-unstarted content
window to Sep 10 through Oct 1.)*
**Working assumption:** ~30 hrs/week.

### The readable copy

`docs/schedule.html`, right next to this file, is a rendered version for reviewers who'd rather
not read raw markdown. Open it in any browser (double-click, or "Open with" a browser). It's a
standalone page with everything inlined, so it works offline and can be emailed as-is.

This markdown file is canonical; the HTML is a rendering of it. If they disagree, this one wins,
so update `schedule.html` in the same pass whenever you change the plan here.

**The week-by-week detail** (added 2026-10-05 at the planner's request): `docs/schedule_detail.html`
and its twin `docs/schedule_detail.md` lay out every checklist sitting, build step, redeploy,
decision and friend session between now and the target, week by week, with who does it, what it
needs and what it waits on. Both are generated from `docs/schedule_detail.toml` by
`tools/schedule_detail.py`; neither is edited by hand.

### How this doc is tracked (restructured 2026-09-09)

**This doc tracks phases. `CLAUDE.md`'s To-Do tracks items — and it is the ONLY live list.**
The 09-09 accuracy audit found the same facts living in three hand-synced homes (the To-Do,
this file's bullets, and the html's item lists), drifting every time despite the rules. The
fix is structural, not more discipline:

- **The per-phase bullet lists below are FROZEN as of 2026-09-09** — the plan as drafted and
  amended to that date, ✅ marks included as a historical snapshot. They are never edited
  again; per-item status after the freeze lives only in the To-Do.
- **§7 Status is the only live part of this doc**, one line per phase, no item enumeration.
  A row changes only when its phase's state changes.
- **The detail pages carry dates, never status.** `schedule_detail.md` / `.html` say what happens
  in which week, who does it, and what it waits on; every row names the checklist or To-Do entry
  where its status lives, so nothing is ticked there. They are regenerated, not hand-edited, in
  every session that changes a To-Do status or a checklist (Session workflow step 4 in
  `CLAUDE.md`): `python tools/schedule_detail.py`, then commit the plan file with both outputs and
  republish the page. The script refuses to write if a row points at a checklist or To-Do entry
  that no longer exists, and lists every open checklist that nothing schedules.
- Nothing gets ticked (in the To-Do) until a filled checklist in `docs/playtest_notes/` shows
  it passing. Built is not done.
- Time-boxed to the door (Friday 2027-01-15 since 2026-12-12; originally 09-14, then 10-05, then 11-08, then 11-12, then 11-19, then paused). When it lands, fold anything unfinished back into the
  To-Do and retire this doc rather than letting it rot.

Completed detail moves to `session_notes/`, the same as everything else.

> Scope note: "playable for friends" is not "public alpha." The difference is trust. Friends
> will not fuzz the wire protocol, so the exploit work here is about the gates a *curious*
> player trips and the ones that decide whether the server can be exposed at all. Public
> alpha is a separate, much longer target.

---

## 1. Where the estimates come from

These are not guesses. Every epic below is bounded by its own dated commits across both repos,
first commit to last, over the most recent month. Each is a cross-wire feature: server, client,
playtest, review pass.

| Epic | Dates | Calendar days |
|---|---|---|
| Group loot rights + coin drops | Jun 15 to Jun 17 | 3 |
| Banker NPC (2 slices) | Jun 17 to Jun 19 | 3 |
| Camp + linkdead (2 slices) | Jun 19 to Jun 20 | 2 |
| Corpse epic (slices 0 to 3 + orb unification) | Jun 22 to Jun 26 | 5 |
| EQ-authentic XP leveling overhaul | Jun 26 | 1 |
| Quest phase 1 (kill credit + server rewards) | Jul 6 to Jul 8 | 3 |
| Quest phase 2 (slices A, B, D) | Jul 9 to Jul 15 | 7 |

**Measured: 7 epics in 4.3 weeks (Jun 15 to Jul 15).** Typical span 3 days, longest 7.

Deliberately the recent stretch, not a ten-week average, because recent work predicts better.
Two large May efforts are excluded on purpose: the network foundation (tracks 1 to 22, May 5 to
May 28) was the initial build-out and is not steady-state work, and the currency/encumbrance
work (May 21 to Jun 13) interleaved with other tracks throughout, so it cannot be honestly
bounded and would only distort the average.

**Planning number used below: each phase bundles 1 to 2 epics into a 2-week window**, roughly
double the measured pace. The slack is intentional: the history also contains real gaps of 3 and
10 days (Jul 11 to Jul 14, and Jun 26 to Jul 6), and pretending those will not recur is how
schedules break.

---

## 2. The critical path

Only one chain actually has to happen in order. Everything else can move.

1. **Per-account `is_gm`** gates whether a shared server can run at all with your tools intact.
2. **Hosting** cannot safely happen until 1 is done.
3. **The first outside friend session** cannot happen until 2 is done.
4. **The fix list** is largely written by what 3 surfaces.
5. **Opening to the whole group** waits on 4.

Content authoring (Phase 4) is the one big block that runs *parallel* to this chain. It is
authoring, not engineering, and it does not depend on the server being exposed.

---

## 3. Phases

> **FROZEN 2026-09-09.** These sections are the plan as drafted and amended through that date;
> the ✅ marks are historical as of the freeze and nothing here updates again. Live per-item
> status: the `CLAUDE.md` To-Do. Live phase status: §7.

### Phase 0: Reconcile the picture (Jul 16 to Jul 17, ~1 day)

Cheap, and it means the rest of the schedule starts from something true.

> Most of this was already done by `31df439` (2026-07-16, "fix stale CLAUDE.md claims"), which
> corrected the wire protocol version (PD_W0014 to PD_W0024, ten versions behind), the autoload
> count, and the corpse epic's status, and closed the client-local-leveling drift note. What
> follows is the remainder it did not reach.

- Update CLAUDE.md: **quest phase 2 is done** (slices A, B, D). `31df439` did not touch this
      entry; `CLAUDE.md:270` still lists all six sub-items as open. Move the "what exists" note
      into `systems_overview.md`, per the session workflow.
- Annotate **three** stale playtest checklists so the next reader does not re-open closed work:
      `corpse_slice3_checklist.md` reads as failed but was playtested clean and committed
      2026-06-26 (verified); `quest_phase2_sliceB_checklist.md:35` is a failed row whose specific
      complaints (no Rotfang kill credit, golden orb) were closed by `5ae6808`, though its actual
      expectation (the Hunter's Medal item) needs a re-test, not a blind tick;
      `pet_pvp_inheritance_checklist.md:30-31` shows an Inferno failure that the same-day AOE fix
      probably closed (verify in source, do not assume: if real it is a live bug, not a stale doc).
- Raise `corpses::CORPSE_LINGER_SECS` off the 300s test value (`world/corpses.rs:25`).
      `31df439` already flagged this in the to-do as needing a production raise; the argument here
      is only about *when*. It is not a production-launch concern, it is a first-friend concern.
      See §5. **Note the trap:** a second, unrelated `CORPSE_LINGER_SECS` (`world/mod.rs:97`,
      `5.0`) controls dead-*enemy* despawn. Grepping the name returns both. Changing the wrong one
      breaks mob despawn and does nothing for corpses.
- **Fold this schedule's orphans into the To-Do.** Several things below have no To-Do entry at
      all today, so under the one-home rule they have nowhere to be ticked: per-account `is_gm`
      (Phase 1), the whole of hosting/deployment (Phase 2, which has no category in the To-Do at
      all), and four playtest bugs (Phase 3: bank items rendering blank, unclean-kill relogin, bags
      opening on left-click, named-mob enrage and guaranteed drops). Their absence is why the
      keystone was invisible in the first place.

**Done means:** the to-do list matches reality, and every item this schedule sequences has a
row there to be ticked.

---

### Phase 1: Close the exploit gate (Jul 20 to Jul 31, 2 weeks)

The phase that decides whether anyone can be invited. Findings numbered per
`docs/security/exploit_audit_2026-07-08.md`.

- **Per-account `is_gm`** *(keystone)*. ✅ Done + playtested 2026-07-19 (server `82f55a9`,
      `gm_access_checklist.md`). `accounts.is_gm` rides the signed world token into `PerConnection`,
      and dev commands gate on `conn.can_use_dev_cmds()` instead of the process-wide `PD_DEV_CMDS`.
      This is what lets you keep `/heal`, spawn-mob and Level Up on a server your friends play on.
- **Respawn dead-check** (finding 3, High). ✅ Done + playtested 2026-07-20 (server `0d908d1`,
      integration test `respawn_requires_being_dead`). Gated on `conn.death_processed`, so a living
      player's Respawn is a no-op rather than a free HP top-up.
- **Melee swing-rate limit** (finding 2, High). ✅ Done + playtested 2026-07-29 (server
      `335b5b1`, `swing_rate_limit_checklist.md`). Per-connection, per-hand minimum interval derived
      from the equipped weapon's delay, assuming max haste so hasted players never trip it. An
      adversarial pass folded in a HIGH bypass fix: an off-hand Attack with an empty slot 1 (a
      forged free fist-damage stream) is now rejected.
- **CastSpell class/level gate** (finding 4, Medium). ✅ Done + playtested 2026-07-22 (server
      `a96826d`). The cast resolver applies the resurrection arm's class/level check to every spell,
      before mana/cooldown/skill side effects. Zero misfires in the playtest log.
- **`Attack` weapon_path** (finding 5, Medium). ✅ Done + playtested 2026-07-23 (server `9089b4b`).
      The resolver reads the equipped weapon from the server's equipment map
      (`equipped_weapon_path`) instead of the wire field. Regression sweep passed.
- **Login rate limiting + auth timing equalization** (findings 6 and 9). ✅ Done + playtested
      2026-07-31 (server `a75d9d0` + follow-up fixes). Per-IP cap on Login **and** Register (5/60 s,
      separate budgets) + dummy-Argon2 timing equalization; throttles log at INFO.
- **Attack while seated.** ✅ Done + playtested 2026-07-20 (server `3bb9b6d` / client `9303682`).
      A swing now stands the attacker, and the seated regen bonus is suppressed in combat — it was
      indeed free in-combat regen, not an animation bug. (EQ-style seated *penalties*, bonus damage
      and crit vs a seated target, are follow-ups on the To-Do, not part of this gate.)

**Done means:** findings 2 through 6 and 9 are closed, `is_gm` is live, and the audit's threat
list has been re-run against the changed code.

**Risk:** low. These are small, well-understood server-side gates with a findings doc that
already names the file and line for each. `is_gm` is the only one that touches multiple layers.

---

### Phase 2: Host it, invite one person — ✅ COMPLETE (2026-08-11, 4 days late)

The riskiest estimate in this document, because it was the only phase with **no velocity data
behind it**. Nothing in ten weeks of history had been a deployment.

Planned Aug 3 to Aug 7; landed Aug 11. Four days over on a one-week phase, which is a good
result for the one estimate that was a guess.

All of it done:

- Deploy target stood up: a physical **Dell PowerEdge R720**, not a VPS. It arrived unable to
  boot (no RAID virtual disk existed), so the phase included building the machine from bare
  metal: RAID 10 + RAID 5 + hot spare, Ubuntu Server 26.04, key-only SSH, UFW default-deny,
  unattended security upgrades.
- Netcode private key handling: generated per-host, `chmod 600`, gitignored, never committed.
- Production env: `PD_DEV_CMDS` unset, `is_gm` on one account, **verified in production** with
  `GmGive applied` accepted while the boot line read `dev_cmds=false`.
- Client build against the real host; `README_FOR_TESTERS.md` rewritten from scratch (it had
  still claimed "No multiplayer").
- Bug-report button confirmed, and its dead Discord invite replaced with a permanent one.
- **One friend, one session** — done 2026-08-11.

**Access model changed from the plan.** Port forwarding was replaced with **Tailscale**, which
the server repo's own deployment guide already assumed. Nothing is exposed to the internet and
the cleartext `ws://` auth socket is encrypted in transit. Cost: every tester installs Tailscale
and accepts a node share.

**Done, as met:** the tester registered account 2 from her own machine, created a character,
killed a Plague Rat, grouped with the operator, and logged out clean, with no
`GM account connected` line against her session.

Beyond scope, because it would have been irresponsible to invite someone without it: nightly
backups to a second physical array, a weekly off-site copy to cloud storage, and a verified
restore.

Evidence: `docs/playtest_notes/first_external_tester_2026_08_11.md`. Operator docs:
`docs/deployment/`.

---

### Phase 3: Stop it eating their things (Aug 10 to Aug 21, 2 weeks)

Two categories: bugs that destroy or appear to destroy player property, and bugs that make a
new player think the game is broken. The first category is what loses you a tester permanently.

- **Deposited bank items render as empty slots.** ✅ Done + playtested 2026-08-17 (client
      `8ad7f39`, all 11 checklist rows). A deposited item visibly *vanished*; nothing was ever
      actually lost. **Not a refresh bug**, despite being tracked as one here for weeks: the
      repaint ran correctly every time and drew nothing, because a vault cell held only an icon
      and a stack-count label, `ItemData.icon` is null for all 172 items, and the count label is
      blank for a stack of 1. Fixed with the name-label fallback `inventory_window.gd` already
      had, which is why bags never showed it. Highest perceived severity on the list, and the
      whole of it was one absent `Label`.
- **Unclean-kill relogin was not refused** (`banker_slice2_checklist.md:54`). The tester
      killed their client and logged straight back in. The doc contradicts itself here and never
      reconciles. Security-adjacent: this guard is what blocks the Lineage II force-off pattern.
      Re-test first, it may not reproduce.
- **Atomic cross-store transfers** (finding 8). ✅ Done + playtested 2026-08-21. An item never
      simply changes, it *moves*, and every move spans two tables, so a crash between the two
      writes either lost the item or duplicated it. All five stores now write in one transaction,
      in both the periodic checkpoint and the disconnect flush. Death was the sharpest case: it
      wrote the corpse, then stripped the player in two further writes whose errors were
      discarded, so a crash mid-strip duplicated their coin. The strip now happens inside the
      corpse transaction.
- **Stack merges ignored the item's stack size.** ✅ Done + playtested 2026-08-21. Dragging one
      stack onto another merged with no cap, so a playtest built a 41-stack of bread whose limit
      was 10. The capacity helper already existed and had never been wired in.
- **Bags open on left-click instead of right-click.** ✅ Done + playtested 2026-08-18 (client
      `c3ef9f4`, all 14 checklist rows). Not stale pre-grammar bags: `_on_cell_input` called
      `_toggle_bag()` from the left-click path as well as the right-click one, so both buttons
      opened a bag and a bag could never be picked up at all. Left-click now lifts, right-click
      opens.
- **Inventory desyncs from the server and cannot recover until relog.** ✅ Done + playtested
      2026-08-20 (server `4f86796` + client `2310e8b`). Items appeared to stick or *vanish*;
      nothing was ever lost, but it read exactly like item loss. Three faults: the server said
      nothing when it refused a move, the client silently discarded bag updates it thought it had
      no home for, and — the origin, spotted by the tester — **Stack All rewrote the whole
      inventory locally** and told the server nothing. All three closed; the log now shows Stack
      All merging through the server and zero rejections across seven minutes of heavy dragging.
- **Named mobs lost enrage and guaranteed drops.** ✅ Done + playtested 2026-08-21. They turned
      out never to have been *placed* in the world at all — nothing anywhere tagged a spawn as a
      named mob, so even offline the only way to meet one was the debug panel. The server now owns
      their stats, enrage and drops; the log confirms 175 health rather than 50, harder hits below
      a fifth health, and the fang on every kill.
- **Tradeskills could destroy real items through slot desync.** ✅ Done + playtested 2026-08-24.
      Mining, crafting and skinning ran client-local but were reachable online; crafting deleted
      real ingredients from the client's mirror, so a later legitimate Sell/Destroy executed
      against a different real item. All three now refuse honestly online. Real server-side
      tradeskills are a later build.
- **The server refused actions without telling anyone.** ✅ Done + playtested 2026-08-24. Surfaced
      by a tester buying with full bags and watching the item "disappear". An audit found 62 silent
      rejection arms against 40 that answered: the server logged a refusal and moved on, so the
      client either kept a stale view or announced a success that never happened. 36 sites now
      report, and a cast rejected after its mana was taken gets the mana back. Anti-cheat and GM
      gates stay deliberately silent, since a reply there is an oracle.
- Whatever the Phase 2 session surfaces. **Leave room here.** It will find things.

**Done means:** nothing loses items, nothing appears to lose items, and a first-time player
does not hit an obvious "this is broken" moment in their first hour.

---

### Phase 4: An evening's worth of game (Aug 24 to Sep 11, 3 weeks, parallel-safe)

The mechanics are further along than the content. Four quests and one zone is maybe ninety
minutes before a friend runs dry. This phase is the difference between "I saw your game" and
"we played your game on Saturday."

- **Content: quests and mobs.** The quest system is fully server-authoritative now (journal
      persistence, NPC turn-in, item rewards, once-per-character dedup). It is authoring capacity
      that is missing, not engineering. This is the largest and most open-ended item here.
- **Respawn at bind / Soul Binder NPC.** ✅ Done + playtested 2026-08-13, pulled forward out of
      this phase because the first external tester hit an unwinnable death loop. Respawn is
      server-authoritative (bind point, else starter spawn, never the death site), Sister Maelis
      sets the bind, a death lock stops corpse-walking, and enemies break aggro on death. Root
      cause was not the missing bind: respawn simply never moved the player, and the server owns
      position.
- **Tune `CORPSE_LINGER_SECS` for production** properly (Phase 0 is the emergency raise; this
      is the considered value).
- **Minimal sound pass.** See §4: DECIDED 2026-10-05, the friends build ships silent.

**Done means:** two friends can group and play three hours without running out of things to do.

---

### Phase 5: Open the door (Fri Jan 15, 2027, set Dec 12; originally Sep 14, then Oct 5, then Nov 8, then Nov 12, then Nov 19, then paused)

- Full friend group.
- A real feedback loop: the playtest checklist format in `docs/playtest_notes/` already works
      well for this, and the per-row `notes:` hooks are what make a "didn't work" triage-able.

---

## 4. Open question (DECIDED 2026-10-05: the friends build ships silent)

**Decision (user, 2026-10-05):** "No time for sound files by Nov 8." The build ships with no
audio; sound stays its own epic on the To-Do afterward. The question as it stood, kept for
the record:

**Sound.** There is currently none: no combat, no spell, no ambient, no music. To a returning
developer this is invisible. To a friend logging in for the first time, total silence is one of
the loudest things about the build. But the to-do item as written ("combat/spell/ambient/music")
is a multi-week subsystem, not a polish task.

The middle path is a *minimal* pass: swing, hit, spell cast, death, and one ambient loop. Maybe
three days rather than three weeks. That is what Phase 4 assumes. If you would rather ship the
friends build silent and treat audio as its own epic afterward, Phase 4 shortens by roughly half
a week and the target date pulls in.

---

## 5. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| **Hosting (Phase 2) has no prior art in this project** | Slips the whole chain | Start it early and accept a rough first version. It is the only phase with no velocity data. |
| **`CORPSE_LINGER_SECS` is 300s** | Loses a tester permanently, on their first death | One-line fix, pulled forward into Phase 0. EQ used tens of minutes to days. At 5 minutes, a friend who dies in a dungeon and cannot run back in time loses their gear forever, on day one. |
| **Content (Phase 4) is open-ended** | Target date | It is the one phase that can run parallel to the critical path, so it absorbs slack from the others rather than adding to it. |
| **Historical gaps of 3 to 10 days** | ~1 week of drift per 6 | Already priced in: the 2-week phase windows are roughly double the measured epic pace. |
| **`world_two_clients.rs` integration tests are load-sensitive** | Noise in any server change | Known, documented in `server/docs/flaky_integration_tests.md`. The rule (corrected twice): a failure that reproduces in isolation is real; one that passes alone is load-sensitivity — and the clean-tree A/B is the final arbiter. |

---

## 6. Explicitly cut from this target

Naming these is the point of the exercise. All are real work; none of them decide whether four
friends can play on a Saturday.

**Systems:** bard song rework, two-handed cleave, mount system completion, faction system,
weather, water and swimming, doors and locks, guild system, LFG flag, dueling, auction/bazaar,
player inspect completion, language system wiring, EQ-style food/water regen gating.

**Death and corpse follow-ups:** res-sickness, corpse auto-re-equip on loot, per-creature corpse
models.

**Tradeskills:** consumables, bookbinding, clockwork engineering prestige.

**Content and art:** race expansion (Aerathi, Vesperin, Sylphari), remaining per-race models,
player portrait art, map/minimap, zone transition effects, UI theming pass.

**Quest polish:** the "slice C" item, refusing a too-low-level quest inside the NPC's dialogue
rather than via a chat line after the fact.

---

## 7. Status

| Phase | Window | Status |
|---|---|---|
| 0. Reconcile | Jul 16 to Jul 17 | **Done (2026-07-17)** — doc reconciliation complete; `CORPSE_LINGER_SECS` raised to 7 days (user-accepted, pure value change); duplicate-name trap resolved via rename |
| 1. Exploit gate | Jul 20 to Jul 31 | ✅ **COMPLETE (2026-07-31, on schedule)** — all seven gates done & playtested: keystone (`is_gm`), Respawn dead-check, attack-while-seated, cast class/level, `Attack` weapon_path, melee swing-rate limit, login rate-limit + auth-timing. Open caveat (not blocking): the swing-rate haste row is unit/design-covered but never eye-tested. |
| 2. Host + first friend | Aug 3 to Aug 7 | ✅ **COMPLETE (2026-08-11, 4 days late)** — hosted on a physical R720 over Tailscale (not a VPS, not port-forwarding); phase included building the machine from bare metal because it arrived unbootable. Closed on tester evidence: a second person, on her own machine, registered, made a character, killed something, grouped, and logged out clean. Backups nightly to a second array plus weekly off-site, restore verified. Two findings opened: the respawn death-loop and the login rate limiter forcing a duplicate account. |
| 3. Stop it eating things | Aug 10 to Aug 21, ran long | **In progress, wrapping up** — a handful of small items open; per-item detail lives in the To-Do. (Aug 28 to Sep 9 also absorbed the user-directed cursor-slot epic, slices 1 + 1.5, shipped and playtested.) |
| 4. An evening's worth | **Sep 10 to Oct 1** (re-based 09-09; originally Aug 24 to Sep 11) | ✅ **CONTENT COMPLETE (2026-09-27, 4 days inside the window)** — built 09-14 to 09-16, deployed with a fresh-world wipe 09-22, playtested end to end across five sittings: all 28 rows of `phase4_content_checklist.md` PASS, every design number verified to the digit in play. What remains of the phase is the acceptance measure itself — the two-friends/three-hours session — which is also Phase 5's opening act. |
| 5. Open the door | **Fri Jan 15, 2027** (set 12-12 by the user; paused 11-19 to 12-12, the friends busy on the 19th; before that 11-19, 11-12, 11-08, 10-05, originally 09-14) | In progress (12-12): the checklists triaged (63 sheets, 1,086 open rows: about 270 retired or merged, the rest compiled into `docs/playtest_notes/door_master_checklist.md`, 381 rows in sitting order), and a five-week road laid out in `docs/schedule_detail.html`: the build frozen after the terrain session's last deploy (Dec 18), the one-seat parts over the holidays, one final zip on Jan 5 carrying public hosting (invite codes, no Tailscale) and the Gnome animation, the two-seat part on it, a fresh-character check on Jan 12, the door on the 15th. Build work names its Claude model (Opus 5.5 by default, Fable 5.2 for the designs that are hard to get right; the page says why). The R720 runs server `31b9238` since 2026-12-13 02:09 UTC (the plan's first row, the start of the freeze); the zip to send is `495dd42`. **12-28:** testing before the door cut to one short sheet, `docs/playtest_notes/door_must_play_checklist.md` (62 rows, in place of about 1,200); building goes on until the door; the public server is IPv4 only. |
