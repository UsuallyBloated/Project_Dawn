# Command Confirmations Playtest Checklist — 2026-11-18

> **Triage 2026-12-12 (the door plan).** 2 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag CC.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

The group, loot, auto-split and PvP commands used to print their success line the moment you
typed them, whatever the server then decided (`/kick Nobody` said "Kicked Nobody from the
group."). Now the client says nothing of its own and **the server says each line when it has
done the thing**. A command that did not work gets the server's refusal and no success line.

**Build prerequisite: both sides together.** A client export from `feat/command-confirm`
(or from the deploy branch once it is merged) AND the server redeployed from the same
branch. Both halves are merged with the vault grammar on `bump/dec` in both repos (prepared
2026-11-28), so they reach the deploy branches in the December bump, with
`vault_grammar_checklist.md`. An older client is refused at login by the bump's server (its minimum client version is
0.3.0), and this client cannot get into the world on an older server (three never-used wire
messages were removed in the same bump, 2026-11-29), so the pair is the only way to run this
sheet.

**The pair (the December bump, 2026-11-30):** the R720 on `build="429f373"` and the zip
`ProjectDawn-alpha-05ccfdd.zip` (`/version` reads `05ccfdd`).

| Command | The line, and when it comes |
|---|---|
| `/invite <name>` (or the group panel's Invite) | "You invite `<Name>` to join your group." once the invitation has gone out, under the invitee's real name |
| `/accept` | "You have joined the group." on joining |
| `/leave` | "You have left the group." on leaving |
| `/kick <name>` | "`<Name>` has been removed from the group." once they are out |
| `/loot rr`, `/loot ffa` | "Loot mode set to Round Robin." / "Loot mode set to Free-for-all." |
| `/autosplit on`, `off` | "Auto-split loot: on" / "off" to you; your group-mates still get "`<You>` set auto-split off." |
| `/pvp on`, `off` | "PvP override: on" / "PvP override: off in 10 seconds", and ten seconds later "PvP override: off" |
| `/damage N`, `/heal N` (GM) | "Requested N damage to yourself from the server." The server never answers these, so the line says what was asked. |

Two seats (A leads, B joins) for sections 1 to 3; one seat for 4 and 5. Nothing new is
written to the server journal for a success; the refusals keep their debug lines.

## Setup
- [-] The client is the new build (`/version`), on both seats. notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.
- [-] The server is redeployed from the same branch; boot line shows `dev_cmds=false`. notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.
- [ ] Two characters in the world, standing together, not grouped. notes:

## 1 — Inviting and joining
- [ ] **A: `/invite` B's name in lower case** → A sees "You invite `<B's name as it is spelled>` to join your group." once, and B's panel shows the invitation. notes:
- [ ] **A: `/invite Nobodyhere`** → A sees "Nobodyhere isn't online." and NO "You invite" line. notes:
- [ ] **A: `/invite` your own name** → "You cannot invite yourself." and no "You invite" line. notes:
- [ ] **A: target B and use the group panel's Invite** (with B not yet grouped) → the same "You invite ..." line, once. notes:
- [ ] **B: `/accept`** → B sees "You have joined the group." once; both panels show the group. notes:
- [ ] **B: `/accept` again** → "No pending group invite." (the client's own line; nothing is sent). notes:

## 2 — Loot mode and auto-split, grouped
- [ ] **A (leader): `/loot ffa`, then `/loot rr`** → A sees "Loot mode set to Free-for-all." then "Loot mode set to Round Robin."; `/loot` on either seat reports the mode. notes:
- [ ] **B (member): `/loot ffa`** → "Only the group leader can set the loot mode." and nothing else; the mode does not change. notes:
- [ ] **B: `/autosplit off`** → B sees "Auto-split loot: off" once; A sees "`<B>` set auto-split off." notes:
- [ ] **B: `/autosplit off` again** → B sees "Auto-split loot: off" again; A sees nothing this time (nothing changed). notes:
- [ ] **B: `/autosplit on`** → B sees "Auto-split loot: on"; A sees the notice. notes:

## 3 — Kicking and leaving
- [ ] **A: `/kick Nobodyhere`** → "Nobodyhere isn't in your group." and NO "has been removed" line. notes:
- [ ] **A: `/kick` B's name in lower case** → A sees "`<B>` has been removed from the group." once; B's panel clears. notes:
- [ ] **B: `/leave`** (now ungrouped) → "You aren't in a group." notes:
- [ ] **Regroup (A invites, B accepts), then B: `/leave`** → B sees "You have left the group." once; A's panel loses B. notes:
- [ ] **A alone in a group of one after B left, `/leave` if still grouped** → either "You have left the group." or "You aren't in a group.", never both and never silence. notes:

## 4 — The toggles, alone
- [ ] **`/pvp on`, `/pvp off`, wait ten seconds, `/pvp`** → "PvP override: on", "off in 10 seconds", "off", "on", each once. notes:
- [ ] **`/autosplit off` and `/autosplit on` while not grouped** → the two lines, each once. notes:
- [ ] **(GM) `/damage 5`, then `/heal 5`** → "Requested 5 damage to yourself from the server." and your HP drops by 5; "Requested a heal of 5 from the server." and it comes back. notes:
- [ ] **(Plain account) `/damage 5`** → the same request line and nothing happens to your HP (the server ignores it and says nothing, as before). notes:

## 5 — Nothing said twice, nothing said early
- [ ] **Pull the network cable (or pause the server) and type `/pvp on`** → no line while disconnected (it used to print at once); the disconnect notice appears as usual. notes:
- [ ] **Across sections 1 to 4, no command printed two lines for one success** (an old client on the new server would). notes:
- [ ] **Regression: `/sit`, `/loc`, `/con` on a target, `/tell` to the other seat, `/r` back** → all as before. notes:
