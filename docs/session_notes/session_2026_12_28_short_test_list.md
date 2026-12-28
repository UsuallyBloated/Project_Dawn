# Session 2026-12-28: testing cut to a short list

The user, on the status report: "Go ahead and cut testing to a short must-play list", "we press on"
(no feature freeze), "yes, it should be IPv4", "Friday jan 15th will be the door date".

## 1. The short sheet

`docs/playtest_notes/door_must_play_checklist.md`, 62 rows in seven parts, about seven hours, in
place of about 1,200 open rows over thirteen sheets. A row is on it if its failure would end the
evening, lose or double an item, let somebody cheat, or strand a new player. Its 121 tags name the
source rows by sheet and line, and a script checked that each points at an open row, so **no line may
be added to or removed from the sheets it cites** until the marks are copied back. Everything else
waits until after the door; nothing was ticked.

Left out on purpose, the user's to put back: Bard songs, factions, food and water in detail, the
Gnome's clips, wildlife, the window-by-window UI rows, GM flight, most of the vehicles' refusals.

## 2. The plan

`docs/schedule_detail.toml` reworked and regenerated: the twenty rows for the long sheets and the
freeze came out; the redeploy (o10), the short sheet's parts (v18, v19, v20, v8) and public hosting
brought up to date (b16) went in; the milestone lamps read the short sheet
(`tools/schedule_visualizer_data.py`). `tools/schedule_detail.py` gained `unscheduled_note` and
`unscheduled_reviewed`, so sheets left unplayed on purpose do not read as forgotten.

**The door was written as a Thursday; January 15, 2027 is a Friday.** The cutover (Tuesday the 5th),
the pre-door check (Tuesday the 12th) and the days between were off by one as well. The dates stand
and the weekdays are corrected.

## 3. IPv4 only

`docs/deployment/public_hosting_sitting.md` step 4 opens 443 and 7777 for IPv4 alone. Found while
writing it: the R720 was set up with `ufw allow OpenSSH`, which allows SSH over IPv6 as well, and the
machine has a global IPv6 address. Whether the router blocks it was not checked (Tailscale was down on
the dev box). The step closes it.

## Deployed

The R720 runs `d6296e2` since 2026-12-28 19:55 UTC (the user's redeploy; every boot line as expected,
`ledger check mismatches=0`). The zip to send is `4aa36ce`.

## 4. Public hosting brought up to the current build

Server `7e20695`, client `4cc95b7` on `feat/public-hosting`; nothing merged into the deploy branches,
exported or deployed. Five conflicts, and one thing no conflict showed: the login screen had been
rebuilt, and its Play, Create and Delete sent straight to the socket. The hosted server closes an
idle socket after ten minutes, so on the public host each would have done nothing. All requests made
with a session go through `_send_in_session` now, which reconnects.

Known, unchanged: a server that is down is reported after the engine's 30 s connect timeout, so the
launcher says "Connecting" for that long (measured on Windows).

Left for the cutover (Tuesday January 5): the deploy branches fast-forwarded to this pair, one
export, and the host sitting done first.
