# Stage Checks

Each row is a question, the evidence that answers it, and the kind of remark a reviewer makes when
the answer is `no`. Skip rows the game cannot reach or its intent does not promise, and say why.
Thresholds are starting points; read every figure against the intent statement.

The evidence column names the strongest form. Weaker forms answer the same question at lower
confidence: an existing log, an input replay, a scripted run, a few minutes of observed play, or a
reading of the rules. Record which was used. A row left `unknown` because only an expensive
measurement could answer it is an acceptable outcome; state it in the report. The exception is a
row on the schedule in [blind-spot-checks.md](blind-spot-checks.md): it runs at its scheduled
point, and may be deferred or logged as not run only as that file allows.

*Each* in a row means each element once, not every combination of elements, transitions,
directions, or frames.

A row applies only when its condition holds. The conditions are independent of one another:

- *(goal)* the game has a goal beyond staying alive;
- *(rounds)* play is divided by round, wave, or phase boundaries, whether the run is finite or endless;
- *(respawn)* the player can be taken out of play and return: a respawn, a stun, a recall, any stretch without control;
- *(lives)* failures are counted against a lives or extend economy;
- *(variants)* the game has variations of its base rules;
- *(HUD)* the screen carries counters or notices;
- *(audio)* the game has sound; *(music)* it also has music;
- *(reference)* the design names other games it borrows from;
- *(end)* a run can end and a new one start without reloading.

Whether a run is finite is a separate matter, covered by the run-structure row in stage 2. An
endless wave game has *(rounds)* without an end; a game with unlimited respawns has *(respawn)*
without *(lives)*.

A `no` is a finding to weigh against the intent, not an instruction to add something. Where the
design chose the flagged property on purpose, record that and move on. The remarks are symptoms
heard in other projects, phrased generally; they are not features this game should have.

## Contents

- Stage 1: Structure
- Stage 2: Difficulty and progression
- Stage 3: Presentation
- Stage 4: Cleanup

## Stage 1: Structure

| Question | Evidence | A reviewer would say |
|---|---|---|
| Does the core interaction supply most of the score, and a fair share of the actions? | Action share and score share per mechanic, per ladder rung | "The main mechanic hardly ever happens." |
| Is the play space the design intends actually used? | Share of time per named region | "I never go to that part of the screen." |
| Is every threat a real danger? | Per kind of threat: fires and hits per minute, and how often it acts before it is removed; on a person's replays where they exist, otherwise under strong play with the strongest build it meets. Flag any kind with hits near zero that also never moves the player | "Nothing ever attacks me." |
| Is the primary threat present when the design says it should be? | Longest stretch with no primary threat, outside designed lulls | "Sometimes the opposition just isn't there." |
| *(goal)* Is stalling an intended trade, or free? | Per-round and whole-run score of stalling against prompt play; whether the gain is capped, what waiting risks, and whether it stays best across skill levels. Stalling that scores more is a defect only when it is uncapped or costs nothing the player cares about | "Waiting until the last moment scores best." |
| *(goal)* Is the goal required? | A survive-only policy must not reach the success state | "You can finish without doing the thing." |
| *(goal)* Does a round end only when everything is resolved? | Goal units still in transit or held by either side at the moment of clear | "It counted that before it was settled." |
| *(variants)* Can each variation be seen? | Effect size in pixels, seconds, or events per round against the baseline; a side-by-side frame pair | "That variant doesn't change how it plays." |
| *(variants)* Is each variation a change of mechanic, not a removal of pressure? | What the variant adds to the decision, stated in one line | "It's the normal game with less going on." |
| Are failures and unintended forced penalties preventable? | For each failure or suspected unintended forced penalty (lost ground, lost time, a forced setback), rewind to the causal choice or warning and search reachable inputs for a way to avoid it; record whether a person could read and act on that opportunity | "I failed and could do nothing about it." "It punished me when I had no other move." |
| *(reference)* Is what the design borrows from each named reference game what that game actually does? | A lookup of each game: screen, controls, what causes failure and how often, the full specification of its central resource; what could not be confirmed is listed | "That's not how the original works." |
| Do the events the intent promises happen often enough, and never stop for too long? | Each event the intent sentence depends on, counted per minute or as a share of time, with the longest gap; per life, ball, or round as well as per run | "It went a long time without anything happening." |
| Does every mechanic earn its place? | Play with each mechanic disabled in turn; a mechanic that only ever costs the player, or changes nothing, is flagged | "That part never matters." |
| *(goal)* Can any source of score or progress be repeated without advancing? | A policy per source that repeats it while avoiding progress: stalling, sparing the last target, farming what respawns | "You can just keep doing that forever." |
| Do constants derived from another quantity still fit it? | After a rule change, the constants whose premise moved (score scale, speed, enemy count), re-derived | "The numbers feel off since the change." |
| Does simple play lose? | Idle, hold, spam, and nearest-target greed against reading play, on at least two rungs | "Just doing the obvious thing works." |

A variation that fails a *(variants)* row is handled by decision rule 2. A threat that fails its
row is first examined for whether it should exist at all; if it should, make it constrain the core
action with a warning the player can read. Do not answer it by adding another threat. Acting before removal
is a diagnostic, not the bar: a threat made invulnerable until it acts scores perfectly and may still
change nothing. Judge the repair by hits or by where the player goes, and by whether its rule can be read
from the screen.

For fairness, distinguish an unintended forced penalty from an intended tradeoff and a consequence
of an earlier avoidable mistake. A late replay window with no escape does not by itself show
unfairness; inspect the causal choice or warning. A deliberate cost in time, position, or resources
is not a defect merely because it cannot be avoided after choosing the action.

## Stage 2: Difficulty and progression

| Question | Evidence | A reviewer would say |
|---|---|---|
| Can the difficulty evidence be trusted? | Where simulated players exist: the strong policy's failures are not ones a person would plainly avoid, and results are not saturated for every rung. Close results alone prove nothing | "It's far too easy — are the bots just bad?" |
| Is there a modelled player near the reporter's level? | A rung at or below a reported result, when a person's play has been reported | "I fail far more often than your bot does." |
| Do controls that read hold time work with realistic presses? | Hold-duration probe at 100–150 ms, where a control depends on hold time | "I can't make it move just one step." |
| Does the allowance grow with what is asked? | Time or resource allowance against the amount demanded, where both vary | "It gets faster just when there is more to do." |
| Does the run have the structure the intent names? | Finite: an end placed near where every element has appeared and density has capped. Endless: pressure that keeps rising, or a stated plateau. Timed: the clock, not attrition, ends most skilled runs | "Past a certain point nothing new happens." |
| *(rounds)* Is each round's novelty limited to one element? | Test over the round table | "Everything arrives at once." |
| *(rounds)* Does the weak rung lose gradually? | Clears per round per rung; no round where a quarter of runs end | "There's a wall at that point." |
| Can the best outcome the game advertises be achieved? | At least one such run observed, by a policy or a person | "Is a perfect result even possible?" |
| *(lives)* Do lives and extends suit each rung? | Recorded failure times replayed against candidate settings | "It ends too soon." "You never run out." |
| Does any result depend heavily on a value no play supports? | Each parameter a target result depends on, changed since the build was last handed to a person, varied around its value | "It only works at exactly that speed." |
| Do rates hold at double the seed count? | Re-run of the figure being used as a target | (None; this is the check on the other answers.) |

Calibration status goes in the report: `calibrated on <build>` (with the person and session each
rung was fitted to), `fitted on outcome only`, or `uncalibrated`. Add `bracketed from below only` when
the person is above every rung (policy figures are then lower bounds), and `accepted by the person` when
they judged the difficulty right without a fit. Neither is a calibration.

## Stage 3: Presentation

| Question | Evidence | A reviewer would say |
|---|---|---|
| *(HUD)* Is every transient element visible where it appears? | A frame of each popup, notice, and banner where it is most likely hidden: under a panel, at a screen edge, during a state transition, on a screen shown between runs | "That number is hidden behind the panel." |
| *(HUD)* Do coinciding notices stay readable? | Frames with the notices most likely to coincide forced onto one frame: those one event fires together, or that fire within a few frames of each other | "That message overlaps the other one." |
| Is every indicator the game has brighter and larger than decoration? | Contrast and size of existing indicators against the busiest background | "It's too faint to see." |
| Are the actors large enough to carry the action? | Actor and glyph size at the smallest supported scale | "Everything is small; it has no impact." |
| Can an outsider name every screen element? | A reader who has seen neither the design nor the source names what each element, word, and figure means, and what changes it | "What is that number?" "What does that light mean?" |
| Where a danger cannot be dodged on sight, is it announced where it will land? | For dangers with no readable approach: a warning with the same extent and timing as the hit | "I couldn't tell where it would hit." |
| Does the strongest feedback go to the most important event? | Ordered list of events against effect intensity | "The big moment feels like the small ones." |
| Did the feel pass leave the rules alone? | Seeded simulated results identical before and after, where they exist | (None visible; the symptom is a silent difficulty change.) |
| *(audio)* Is the mix audible, and is the commonest sound above the bed? | Peak level at the final output over the mix of a real run, not one sound at a time; most frequent SE against the bed it plays over | "I can barely hear it." |
| *(music)* Do pitched effects fit the music where they are meant to? | Pitch set of SEs against the music's scale, with intended dissonance declared | "That sound is wrong against the music." |
| Does every player-facing text match the current rules? | Rule sheet, title, instructions, and labels read line by line against the rules as they now are | "It says one thing and does another." |
| Is a rule that changes strategy discoverable before it matters? | The rule is readable from play, from the first seconds of a demo, or from the title; whichever the game already has | "I didn't know that was worth doing." |
| *(HUD)* Does a decision depend on each label? | For each text element: which decision uses it | "That label isn't needed." |

## Stage 4: Cleanup

| Question | Evidence | A reviewer would say |
|---|---|---|
| *(rounds)* Are hazards and their effects gone at each boundary? | Live hazard and in-flight effect placed at the next start point at the moment of clear | "Something hit me the instant the next round began." |
| Is each hazard drawn as large as it hits, while it hits? | Drawn extent against hit extent for each kind of hazard and pickup at spawn, before it becomes active, at full extent, and as it ends | "I was hit with nothing near me." |
| Does a new or revived opponent appear at a fair distance? | Distance and time to first contact at spawn, lowest decile; the share of hits from opponents that had only just appeared, on a person's replays where they exist | "It appeared right in front of me." |
| *(respawn)* Is the moment after the player returns fair? | Failures within a few seconds of returning; whether their cause predates the return | "I was hit again the moment I came back." |
| *(respawn)* Do accumulating failure counters pause while the player is out of play? | Counter through the whole time without control | "It kept counting while I was out." |
| *(HUD)* Do coinciding ceremonies all show, and does each counter change match an event? | Two ceremonies forced onto one frame; each counter watched through a failure sequence | "It didn't show the bonus." "The count changed for no reason." |
| Does a collectible just past a transition get collected? | Missed pickups during any slide, turn, or warp the game has | "It leaves one behind after the move." |
| Does each end screen show a finished state? | Frames of every terminal screen | "It still looks like play is going on." |
| Are collisions tested over the whole step? | The test covers the distance both parties moved in one step, not only their end positions; a fast pass through a thin target | "It went right through it." |
| Does the game respond to real presses and touches as it does to simulated input? | Controls driven through the real input path with 80–150 ms holds, not one-tick taps; where touch is supported, real touch input at the smallest supported screen size | "It doesn't do what I pressed." |
| *(end)* Does each run start clean? | Game over and restart at least twice in one session: entities, timers, listeners, and playing sounds back to their title-screen counts; nothing from the last run acts in the next | "The last game's sound kept going." "It got slower each game." |
| Is every sibling handled? | One coverage audit over surfaces changed in this loop | (Various; one member of a family behaves differently.) |
