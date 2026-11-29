# CHAPTER 2 — "WELCOME, AARAV" — design note (Patch 5, PROPOSED)

Source: GDD v0.2 §2 (Act I, Ch. 2) + `chapters_v0.2.json` ch2 entry. Full playable
outline: `chapter_02_outline.json` in this same folder. No Ch. 2 code exists yet.

## The idea in one line

Ch. 1 asked "what was stolen?" and the answer was "nothing". Ch. 2 asks "who was
this built for?" and the answer is Aarav himself. The apartment is a second
staged scene — same trick as the Reserve, smaller, personal.

## Why this puzzle, and why now

Ch. 1 taught the player to collect what IS there. Ch. 2 teaches them to notice
what is NOT there. That is the whole design: the evidence is negative space —
dust outlines, faded wallpaper, empty hooks, a clean patch on a dirty shelf.
It is the cheapest puzzle in the game to build (it is data, not a system: the
absence markers are `EvidenceData` with a different prompt flavour) and it is
the one that makes the player feel like a detective instead of a collector.
If a tester can list 4 of the 6 absences unaided, the chapter works.

## The ZERO call — the chapter's best trick, and it costs nothing

ZERO names the clue Aarav picked up FIRST in Chapter 1. The game already
records that: `InvestigationManager.collected_order[0]`. No new tracking, no
new system — read a list the game already keeps and put it in a line. That is
the moment the player understands ZERO is watching *them*, not just Aarav.
If the player found the optional 0714 stamp in Ch. 1, ZERO mentions it too —
the first time the game says optional evidence out loud. That is the reward
for thorough players, and it is free.

## The decision — the first real Law / Truth choice

Finding Aarav's own case file under the floorboard is optional evidence. The
choice is what to do with it:

- **LOG IT (Law):** procedure, chain of custody — Rana sees it. `record_law_choice()`
- **POCKET IT (Truth):** keep it from Rana, protect the lead. `record_truth_choice()`

Neither is wrong. Both are recorded by `DecisionTracker` (wired as an autoload
by this same patch) and both change which Ch. 9 options exist. This is the
chapter's Decide beat, and it is the first Law/Truth choice that is not a
board link — the pattern Ch. 3–9 will reuse.

## What it reuses (deliberately — no new systems)

Movement, camera, interaction, inspection modal, evidence collection, case log,
evidence board, deduction manager, dialogue manager, objective HUD, the Patch
4/5 end-card pattern. One new greybox scene (a 4-room apartment), built from
Reserve props re-lit, not re-modelled. Greybox 1 day, wiring 2 days, playtest
1 day — four days, once the MVP is approved.

## What it does NOT do

No interrogation branches (that is Ch. 3, the vertical slice), no new
mechanics, no new art, no new voice files, no Ch. 4–9 content. GDD v0.2 §12
is explicit: lock chapter scripts one chapter ahead of production, never all
at once. This outline is the lock for Ch. 2; Ch. 3 gets locked after the
vertical slice, not before.

## The wrong-theory cost (same pattern as Patch 1/3)

Linking the chess piece + Ledger page number to "the tenant fled" is accepted,
not rejected — and it costs: Rana is told Aarav contaminated the scene, so
Ch. 3's interrogation starts with Glitch already warned (one fewer dialogue
branch). Wrong theories change the situation; they never show a "wrong answer"
screen. That rule is the game's signature — Ch. 2 is where it becomes a habit.

## Open questions for Mayank

1. Timed ZERO call: if the player walks away mid-call, do they lose the
   Law/Truth note, or just skip the call? Current design: skip, no fail state.
2. Apartment location: standalone scene (like `blackout_playable.tscn`) or
   inside Nexus City? Current design: standalone.
3. Chess motif: one-off prop, or a piece left at the end of every chapter?
