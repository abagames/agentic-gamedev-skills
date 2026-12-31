# Gameplay Invariant Patterns

Use this reference when a design promise needs to become enforceable game logic. The patterns are engine-neutral; adapt names and APIs to the target project.

Pattern IDs are stable shorthand for invariant tables and review notes.

## Mashing Weakness

Problem: repeated input creates too many scoring or safety opportunities.

Implementation invariants:

- Inputs inside a short interval cannot trigger a full-value scoring event.
- A repeated input commits the player to a vulnerable recovery, drift, aim error, or missed lane.
- A scoring pulse can fire once per hazard/opportunity, not once per tap.
- A combo increases only when a timed condition is met; mistimed input resets or stalls it.

Patterns:

- `cooldown`: `nextActionFrame > currentFrame` blocks repeat effects.
- `commitment-window`: after input, movement/state cannot be cancelled immediately.
- `minimum-interval`: inputs closer than `N` frames are ignored or produce a visible weak action.
- `per-target-cap`: a hazard, enemy, or opportunity has `scored = true`.
- `pulse-lifetime-cap`: AoE/reflection pulses are short and cannot overlap into repeated scoring.
- `aim-degradation`: rapid taps widen aim error or break target lock.

Validation:

- `SpamPress` / alternating spam max score is below skilled-play score.
- Score-event telemetry shows one reward per real opportunity, not per input.

## Hold-Only Weakness

Problem: permanent holding gives safety, power, or score without timing decisions.

Implementation invariants:

- Holding safety drains a visible resource or sacrifices score.
- Holding attack increases exposure, hitbox, hazard attraction, or recovery time.
- Hold-only cannot preserve or grow the best multiplier indefinitely.
- Release or timing is required to cash out meaningful score.

Patterns:

- `resource-drain`: shield/charge/fuel drains while held and recovers only when released or exposed.
- `score-lockout`: safe hold state cannot score or can score only low-value setup points.
- `exposure-curve`: longer hold increases size, slows movement, attracts hazards, or narrows escape.
- `forced-cashout`: score is awarded on release/timing, not raw hold duration.
- `overhold-pressure`: holding too long causes visible world pressure, not hidden punishment.

Validation:

- `HoldOnly` max score is below skilled-play score.
- Hold-only may survive, but it should miss score or eventually lose its safety.
- If `HoldOnly` can survive indefinitely, its score must be capped, starved, or grow slower than skilled play by a stated bound.

## Idle / Safe Waiting Weakness

Problem: doing nothing remains safe or competitive.

Implementation invariants:

- Idle play misses all meaningful scoring events.
- World pressure grows while idle: stack, closing wall, rhythm loss, missed fuel, lost multiplier, or path collapse.
- Safe waiting has an opportunity cost visible in the world.

Patterns:

- `decay`: multiplier, fuel, terrain, or opportunity value decreases over time.
- `pressure-accumulation`: hazards, space compression, or route cost grows without action.
- `moving-opportunity`: scoring windows pass by and cannot be recovered.

Validation:

- `NoInput` / safe-wait score is below skilled-play score.
- If idle survives long, its score should remain low unless survival is the game's core mastery metric.
- If idle can survive indefinitely, specify the score cap or missed-opportunity math before relying on the global ratio.

## Stalling and Goal Bypass

Problem: a round can be prolonged for score, or completed without doing what the game is about.

Implementation invariants:

- Withholding the action that ends a round is never free: the extra score is bounded, or waiting carries a cost the player can see. Where the design intends waiting as a risk/reward choice, state the bound and the cost; where it does not, prompt ending scores more.
- A score source that renews without limit inside a round is paired with a cost of waiting that exceeds its yield per second.
- The success state is unreachable without the stated goal; surviving alone does not advance the game.
- A round ends only when every unit of the goal is resolved one way or the other, not when the field merely looks empty.

Patterns. Each answers a different finding, so choose per finding: for one finding, the mildest pattern that closes it and fits the game's fiction and tone. Independent findings are fixed and verified separately, and may need different patterns in the same game (an unbounded score source and a clear that ignores unsettled goal units are two findings). Do not stack several patterns on one finding. The last two make a game harsher and are not defaults.

- `draining-bonus`: a clear bonus that falls with elapsed time or lost ground, sized from the measured yield of stalling and shown on screen while it drains.
- `resolved-everywhere`: the clear condition counts goal units that are still unsettled, wherever they are.
- `finite-supply`: the renewable score source stops renewing after a bound within a round.
- `terminal-pressure`: reaching the limit ends the run instead of costing one life and resetting the pressure. Use only where the design wants that limit to be final.
- `loss-budget`: failing the goal a fixed number of times costs a life. Use only where ignoring the goal would otherwise be survivable and the game has lives.

Validation:

- A stalling policy with the strong policy's skill does not beat prompt clearing over a whole run, or beats it only by a bounded amount at a stated risk.
- A survive-only policy does not reach the success state.
- A unit of the goal still in transit when the field empties keeps the round open.

## Pulse, Reflection, and Area Scoring

Problem: a broad effect intended as a precision reward becomes repeatable spam.

Implementation invariants:

- A pulse scores only if it overlaps a specific active hazard/opportunity at the intended timing.
- Each hazard/opportunity can be scored once per lifecycle.
- Pulse creation has cooldown, commitment, or resource cost.
- Pulse score cannot exceed a bounded amount per second or per input cycle.

Patterns:

- `one-shot-opportunity`: object has `canScore` or `scored` state.
- `timing-gate`: score only if the pulse overlaps during a narrow age/distance window.
- `per-landing-cooldown`: landing rewards are disabled until the player has completed a non-trivial route or hazard changes.
- `score-per-cycle-cap`: total points from one landing/charge/release are capped.
- `entity-cleanup`: remove or expire reflected/projectile/scoring objects promptly.

Validation:

- Spam input cannot generate repeated pulses that outscore timed play.
- Entity counts stay bounded during long simulations.

## Combo and Multiplier Safety

Problem: the safest or most repetitive policy preserves a multiplier.

Implementation invariants:

- Multipliers advance only on skill events.
- Safe states pause, decay, or reset multipliers.
- Mistimed input or missed opportunity has a visible multiplier cost.

Patterns:

- `skill-event-gate`: combo increments only on precise catch/graze/cash-out.
- `decay-timer`: combo expires unless the player keeps taking risk.
- `safety-reset`: shield/idle/retract states reset combo after a short grace window.

Validation:

- Bad policies cannot keep the highest multiplier.
- Score logs show multiplier growth tied to risky events.

## Stacking and Self-Triggering Effects

Problem: an effect feeds its own trigger, or copies add up until the decision it modified disappears.

Implementation invariants:

- What an effect produces cannot trigger it again without a limit on depth, count, or rate.
- Each stacking quantity has a stated maximum.

Patterns:

- `source-gate`: only primary actions trigger the effect; its own output is tagged and cannot.
- `chain-cap`: a chain stops after a fixed depth, or each link loses strength until it dies out.
- `stack-cap`: copies past the maximum add nothing, or are no longer offered.

Validation:

- The densest reachable arrangement with the maximum copies terminates within the stated bound. A test that only shows the chain occurring does not cover this.

## Continuous Motion Across State Changes

Problem: an actor's position is a closed-form function of elapsed time, such as `x = cx + sin(t × speed) × amp`, and a state or phase change replaces `speed`, `amp`, the center, or the whole expression in one tick. Evaluated at the same `t` with new parameters, the expression returns a different place, and the actor jumps. Every position is still a valid output of the formula, so no value assertion fails. Observed case: a boss jumped about 57 px sideways in one tick on entering its second phase.

Implementation invariants:

- The distance an actor moves in one tick stays within its declared maximum speed, through every state and phase change.
- A state change alters rates and targets, never the current position or phase angle.

Patterns:

- `accumulated-phase`: advance the angle every tick (`theta += speed × dt`) and derive the position from it, so a new speed changes only the rate.
- `eased-parameter`: move amplitudes, centers, and targets toward their new values over a stated time instead of assigning them.
- `velocity-integration`: move by velocity under an acceleration limit where the motion should read as heavy.
- `declared-discontinuity`: a teleport, respawn, or warp is declared per actor and event and exempted there, not by raising the global bound.

Validation:

- Keep a step check running in smoke and balance runs: record any live, on-screen actor that moves more than a bound in one tick, and fail when the record is not empty. Set the bound above the fastest legitimate move (in the observed case 8 px against a largest legitimate 3.4 px), and revisit it when a new actor is legitimately faster.
- Prove the check once by restoring the defect on a copy and seeing it fail.
- Measure turning the same way, as the change of heading per tick; a still frame does not show a snap.

## Difficulty and Readability Bounds

Problem: a fix beats a policy by making the game unreadable or excessively slow to validate.

Implementation invariants:

- Spawn rates, object lifetimes, and entity counts are bounded.
- Difficulty scaling preserves readable reaction windows unless collapse is the intended endgame.
- Validation runtime remains within the project's normal loop.

Patterns:

- `max-entity-count`: cap active objects.
- `lifetime-expiry`: expire objects after a bounded lifetime.
- `spawn-interval-floor`: keep spawn cadence above a readable minimum.
- `score-object-cleanup`: remove score-producing objects promptly after use.
- `explicit-end-pressure`: use visible end-state pressure instead of infinite stable loops.

Validation:

- Full balance check completes within expected time.
- Runtime outliers are reviewed as possible mechanics failures, not only performance bugs.

## Seeded Early-Sequence Precheck

Problem: the validation seed produces an early hazard, gap, spawn, or route sequence that violates design assumptions.

Implementation invariants:

- The first few seeded hazards/gaps are survivable by the intended skilled policy.
- The first few seeded hazards/gaps do not allow a monotonous policy to score competitively by accident.
- A policy that survives all early seeded cases must have a score cap or missed-opportunity cost.

Patterns:

- `seed-preview`: enumerate the first 5-10 random outcomes used for initial hazards, gaps, spawns, or route choices.
- `early-case-table`: list each early case and expected result for `NoInput`, `HoldOnly`, `SpamPress`, and skilled play.
- `score-bound-math`: if a bad policy survives, compute its maximum score rate versus skilled play.

Validation:

- Run a short deterministic simulation or manual calculation for the validation seed before paying for a full GA.
- Record which invariant each bad policy is expected to satisfy: death, score starvation, score cap, resource drain, or missed opportunity.
