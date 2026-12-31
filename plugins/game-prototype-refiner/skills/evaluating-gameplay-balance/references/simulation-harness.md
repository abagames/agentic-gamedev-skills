# Simulation Harness Design

Use this when a project does not already produce the balance telemetry required by `log-contract.md`.

The harness should make game runs comparable. It does not need to be a full copy of the renderer, physics engine, or UI; it needs a deterministic forward model that can run the same game rules under several input policies and emit the same event categories every run.

## 1. Required Pieces

Build or locate these pieces before balance analysis.

- **Game adapter**: a thin wrapper around the game loop exposing `init(seed)`, `step(input, dt)`, `get_score()`, `is_game_over()`, and optional `get_state_snapshot()`.
- **Deterministic random source**: all spawn, hazard, reward, and AI randomness must use a seeded generator controlled by the harness.
- **Public input schema**: the buttons, axes, touch regions, or action states a player can actually use, including ranges, neutral values, timing semantics, and simultaneous-input constraints when relevant.
- **Visible-state schema**: the world facts policies may read, limited to what a player could infer from the screen (the camera's view, not the whole field) unless the run is explicitly marked as an oracle upper bound.
- **Policy visibility map**: the visible-state features each policy can read.
- **Policy execution profiles**: `oracle`, `precise`, or `human-limited` per non-baseline policy, with the human-limit parameter values (section 5).
- **Input policies**: at minimum include idle/no-input and simple repeated-action policies; add game-specific monotonous policies when the control scheme differs.
- **Exploratory policy runner**: random search, heuristic search, replay search, or genetic search that tries multiple input sequences with fixed seeds.
- **Event logger**: records death, spawn, scoring, and input events during each simulated run.
- **Reporter**: writes a JSON object matching `log-contract.md`; stdout is acceptable, and files may be written under the project's normal `logs/`, `reports/`, `artifacts/`, or `test-results/` directory.

## 2. Adapter Contract

Keep the adapter small and engine-local.

```text
create_adapter(game, seed):
  reset game state
  install seeded RNG
  define public_input_schema
  define visible_state_schema
  return:
    step(input_frame) -> events
    score() -> number
    elapsed() -> seconds
    ended() -> bool
    snapshot() -> optional serializable state
```

For engines with a real-time update loop, run fixed ticks rather than wall-clock time. For render-dependent games, separate rule updates from drawing enough that the harness can advance the world headlessly.

If exact engine simulation is too expensive, implement the smallest faithful forward model for the systems being evaluated: player movement, hazards, rewards, scoring, damage, game-over, and spawn generation.

## 3. Input Policy Set

Policies should be explicit, reproducible functions from tick/state to input.

Recommended baseline policies:

- `no_input`: never presses the primary action.
- `hold_action`: holds the primary action for the whole run.
- `spam_action`: presses/releases on a short fixed cadence.
- `periodic_action`: presses on one or more slower cadences when timing matters.
- `random_action`: samples input from a seeded distribution.
- `exploratory`: searches over sequences or state-based choices and reports the best run.

One-button games usually need press, hold, and release timing. Multi-input games should define equivalent monotonous policies for each dominant simple strategy, such as always-left, always-fire, always-boost, or shortest-path greed.

Objective-ignoring policies, for games with a goal beyond staying alive (clear the wave, rescue, deliver, reach the exit):

- `stall_for_score`: plays competently but withholds the action that ends the round or wave, and keeps scoring from whatever renews.
- `survive_only`: avoids danger and never pursues the goal. If it reaches the end state the game calls success, nothing ties progress to the goal.

Give both the same skill as the strong policy; they test the rules, not execution.

Stalling that outscores prompt clearing is a signal, not a verdict. Waiting for a bigger payoff is often the intended risk/reward choice. Before calling it a defect, establish:

- **the cap** — whether the extra score is bounded (a finite number of targets before a time limit) or renews without limit;
- **the cost** — what waiting risks or forfeits: lives, a draining bonus, lost ground, a harder next round;
- **the whole run** — per-round score shows the temptation, whole-run score shows whether it pays once lost lives and lost time are counted;
- **the ladder** — whether stalling is best for every profile or only for one.

It is a defect when the gain is uncapped, or when it is the best whole-run strategy at every skill level and costs nothing the player would notice. Report the four findings either way.

Do not hard-code a policy that knows hidden internals unavailable to a player unless the goal is explicitly to test an upper bound. Prefer state features a player could infer from the screen.

When the control scheme is unknown, first write the public input schema, then derive policies from it:

```text
input_schema:
  move_x: axis -1..1
  move_y: axis -1..1
  primary: boolean
  secondary: boolean
  simultaneous: move axes plus at most one action

monotonous_candidates:
  no_input
  fixed_direction(move_x=1)
  hold_primary
  spam_primary(period=8 ticks)
  greedy_nearest_reward using visible positions
```

For each policy, record its visibility:

```text
policy_visibility:
  no_input: []
  fixed_direction: []
  hold_primary: []
  greedy_nearest_reward: [player_position, reward_positions]
  exploratory: [player_position, hazard_positions, reward_positions]
```

## 4. Exploratory Runner

The exploratory runner exists to detect whether skillful or varied play can outperform monotony.

Acceptable approaches:

- Random input sequence search over many seeds.
- Heuristics using visible state, such as distance to hazards, reward positions, or resource levels.
- Genetic search over input timings or compact action genomes.
- Replay mutation: mutate the best previous sequence and keep improvements.
- State-copy look-ahead: at a fixed decision interval, clone the game state, simulate each candidate intent (attack this target, collect, deliver, retreat) a few seconds forward with a default policy, and commit to the best outcome. This needs a cloneable deterministic state and usually beats a hand-written priority list by a wide margin. Score candidates on whether an outcome is still reachable in time, not on what is nearest.

Hand-written priority policies are the usual reason a strong policy is weak (section 6, ceiling check). When the adapter can clone state, make look-ahead the default strong policy.

Seeded runs still vary across seeds. Before reporting a rate (clears, survival, share of deaths) as a tuning target, double the seed count once and confirm the figure holds; a survival rate from 16 seeds can move by 20 points at 32.

### Comparing runs

When a verdict rests on a difference between two rule sets or strategies:

- Pair by seed: report the mean per-seed difference with its standard error, and keep the per-seed values.
- Read the size of the difference against its error, not the order of the means. "The best strategy changed" needs the new best to lead the old one by more than the error.
- A difference inside the error is undetermined. Call it "no effect" only when the error is small beside the smallest effect that would change the decision.
- When many differences are tested, estimate how many pass by chance, treat passes as candidates, and confirm them on fresh seeds. Observed case: 8 effects passed among 210 tests; 3 repeated.
- Content identical on every seed (a fixed layout or schedule) is a single sample. Vary it, or limit the claim to it.

Choose the seed count from the cost of a run and the smallest difference worth acting on; there is no standard count.

Report the best score, elapsed time, seed, and variant. Keep the same search budget before and after changes so comparisons remain meaningful.

Record the exploratory runner's budget in the report: number of seeds, variants, generations, random samples, replay mutations, max ticks, and visible-state features. If this budget changes after a gameplay fix, rerun the baseline with the new budget before comparing.

### Running policies concurrently

Which rule applies depends on what ends a run.

**Fixed ticks, seeded, no wall clock.** Spread the seeds over worker threads or processes; no timing calibration is needed, because load changes only how long the runs take. Nothing may carry over from one run to the next, so each worker holds its own copy of the rules and policies. Collect results in seed order, and confirm once that one worker and several give an identical report; a difference means runs share state or read the clock. A policy whose search budget is set in milliseconds depends on load: give it a budget in nodes or rollouts, or treat it as wall-clock.

**Wall-clock windows or live rendering.** Policies with fully isolated state (separate pages, processes, or engine instances, no shared storage) can run **in parallel only after a calibration run shows that concurrency does not materially change tick/frame counts or timer cadence**. A three-policy comparison over a 90 s observation window can then cost 90 s of wall time instead of 270 s. Record processed ticks/frames and observed slowdown for every run, keep the concurrency level fixed before and after a change, and discard or rerun samples affected by throttling. If policies contend differently or a parallel run diverges from a serial calibration, run them serially.

State isolation is necessary but not sufficient — shared high-score storage, RNG, or audio context correlates samples, while shared CPU/GPU, browser event loops, and background-tab throttling can change how much simulation a wall-clock window contains.

### Measuring without long waits

Reduce the wait, not the evidence:

- When a routine measurement takes over about a minute, profile the rules once before adding seeds. Common causes are strings or arrays rebuilt on every call and every actor scanned for every cell.
- A speed-up must not change the rules: compare state hashes or per-seed results with the build before it, and require them to be identical.
- Drop clearly bad candidates on a few seeds, and spend the full seed count on the decision to keep one. A candidate that is merely close on few seeds is undetermined, not bad (*Comparing runs*).
- Run long measurements in the background and continue with work that cannot affect them; do not edit the files a run is reading. Wait for completion, not for a fixed time.
- Keep the workers of all simultaneous measurements together within the machine's CPU threads. Measure speed or frame time only with nothing else running.

## 5. Execution Profiles

The visible-state schema limits what a policy may **know**. An execution profile limits what it can **do**. A policy that reads only visible state but acts with frame-perfect timing, zero latency, and unlimited attention still overestimates human players, and difficulty tuned against it comes out too harsh in a consistent direction.

Declare one profile per policy:

| Profile | Knowledge | Execution | Use for |
|---|---|---|---|
| `oracle` | hidden state allowed | unrestricted | upper bounds only |
| `precise` | visible state | near-perfect timing and attention | exploit and degenerate-strategy detection; whether strong play is ever at risk; the exploratory ratio |
| `human-limited` | visible state | the limits below | difficulty, timers, pacing, progression targets |

Monotonous baselines (idle, hold, fixed-cadence spam) need no profile beyond their definition; they are strategies, not skill models.

### Human limits to model

Model the limits that the game's decisions actually exercise; not every game needs all of them. Record the values used in the report.

| Limit | Model |
|---|---|
| Reaction latency | delay between a new visible event and the earliest response |
| Timing error | random error on the moment of a timed input; for aimed or rotating inputs, also angular or positional error |
| Attention lapse | per decision, probability of not checking a secondary threat (the landing area, a second enemy, an off-center hazard) |
| Perception error | error in reading positions, distances, and gauge levels from the screen |
| Information decay | stale displayed information is distrusted or forgotten rather than extrapolated indefinitely |
| Re-orientation | after the frame of reference changes (teleport, camera cut, moved pivot, screen flip), no accurate aimed action until the new picture has been read |
| Repetition limit | accurate actions cannot repeat faster than re-orientation allows; only panic or escape actions may be quicker |
| Input duration | a deliberate key press stays down about 100–150 ms and its release is as imprecise as its press; a policy that taps for one tick cannot exercise controls whose result depends on how long the input is held |

Starting points from one tuned one-button game (a rotating-sweep radar shooter): reaction 200–300 ms, timing σ 50–80 ms, attention lapse 0.3–0.5, forget stale blips after ~1.5 refresh cycles, re-orientation ~0.5 sweep revolution after a teleport. These came from a single game and its designer's play reports; treat them as a first guess, not a norm, and recalibrate for other genres and control schemes.

### Calibrating against play reports

Hands-on play is the ground truth the human-limited profile approximates. A replay, when the game records one, is the stronger input: it shows how the person played, not only how far they got. A run summary is the fallback. Either applies when play disagrees with simulated results ("still too hard", "the gauge runs out too fast", "I always die after blinking next to an enemy"), and on the first replays from any person.

Replays as evidence:

- A replay is read-only evidence about the rules it was played under. Do not regenerate, migrate, or re-record it after a rule change, and do not substitute simulated runs for it.
- A replay the build can re-simulate deterministically can be read at any tick and instrumented. A video, or an input log that cannot be played back deterministically, can only be watched: read what is visible, at lower confidence, and say so.
- A re-simulated replay that no longer matches its recorded state — or its recorded outcome, where it holds no state — is a desynchronisation, not evidence about the game. Find out why before reading anything from it.
- Have the game record a state hash at fixed intervals as well as at the end, so a desynchronisation points to the first interval that differs and not only to a different outcome.
- When replays are recorded in one runtime and re-simulated in another (a browser and Node, two engines, two platforms), the rules must give bit-identical results in both. Basic arithmetic and square root are exact; library transcendental functions (`sin`, `cos`, `exp`, `pow` and the like) may differ in the last bit between runtimes, and the difference grows until the run diverges. Compute them in the rules from exact operations, or keep them out of the rules; a policy that is never replayed may use them. Observed case: one last-bit difference in `Math.sin` between a browser and Node desynchronised a person's run after 18 s; with the rules' own sine and cosine, the same inputs gave identical hashes over all 48,575 steps.
- Reading mechanism usually means adding telemetry to the copy of the played build. Instrumentation must not change rules: confirm that every replay still matches on the instrumented copy first.

Procedure:

1. Check the harness for defects first (section 6).
2. Identify the build the play happened on. Play is evidence about that build, so reproduce it there, not on the current one. Keep a copy of every build handed over for play.
3. On the first replays from a person, compare the *mechanism* of their play with the human-limited policy's before fitting any parameter: in a real-time game, for example, reaction latency measured from a danger's appearance, input rate and hold durations, and where on the screen they play; in a turn- or step-based game, which option they take in a given state and how long they deliberate; in any game, how and where they fail, and results per life, round, or attempt. Build or correct the policy until the mechanism matches. In the observed case, a replay showed the designer never dodged by reaction — none of 13 bullet misses came from a bullet under 15 frames old — and a policy built on anticipation replaced one that only delayed its inputs and had missed 3–7 times as often as the person. Record where the fit is still poor and how many events each figure rests on, and discount conclusions by both.
4. Decide the direction and the cause by comparing, on that build, the person's progress and failure causes with the policy's. An impression ("too easy", "too hard") gives the direction only.
   - The policy outperforms the player: the human limits are too lenient, or a limit the game exercises is not modelled. Add or tighten the limit the failures point to.
   - The policy underperforms the player: either its decisions are weak or its limits are too harsh. Read its failures. If it fails by choosing badly (wrong target, no retreat, standing in a telegraphed hazard), strengthen its decisions (section 4, look-ahead). If it chooses as a person would and fails in execution (late, imprecise, lapses a person does not have at this pace), relax the limit responsible. Both can hold; fix the one the failures show first and re-run.
5. Place the person on the skill axis. Matching only the outcome is this step, separate from and cheaper than step 3. One run summary cannot fix several parameters independently: place the person on a single axis running from the weakest modelled player to the strongest policy, and move along it until the simulated outcome on that build matches. Add a weaker rung when the person sits below every existing policy. A rung fitted to one person, often the designer and usually an expert, is not the audience; keep the ladder's other rungs as the check on breadth.
6. Keep each fitted policy as a rung labelled with the person and the session it came from. A first play and a practised play may be different rungs; the same person can move up a rung within a few games. On later sessions, compare the existing rungs first. Refit only when the person falls outside every rung, or when a difficulty decision depends on a figure the rungs disagree on.
7. To judge new rules against a person, run that person's rung on the new rules. For a state no policy reaches (a late phase, an unusual build), save states from the person's replay on the played build and have the policies continue from them under the old and the new rules; label the result as policy play from the person's state, not as the person's play. Never refit on rules the person has not played; a refit waits for play on those rules.
8. Record the play received, the build it refers to, the person and session, the mechanism comparison, the rung, and any adjusted values.

A run summary is only as useful as its numbers. Where the game records no replays, have it produce them: at the end of a run, show or log one line with progress reached, failures by cause, and elapsed time, so a report is a paste and not a recollection. Without it, ask for exactly those three things.

When no play has been reported, do not tune to a single modelled player. Check that targets hold across the ladder from the weakest modelled player to the strongest policy, and label the difficulty verdict uncalibrated.

In the observed case, simulated players that re-aimed immediately after every blink led to three rounds of "still too hard" reports. Modeling the designer's stated re-orientation delay reproduced the chain-oriented play that humans drifted into and the bots had not shown.

### Skill-dependent verdicts

Run the key comparison under both `precise` and `human-limited` before calling a strategy dominant or a trade-off balanced. In the observed case, precise bots scored best by shooting immediately while the human-limited bot scored ~1.8× more by waiting for chains. That is a skill-dependent design property, not a dominant strategy to remove. A flip does not exempt either optimum from the experience guardrails: if the human-limited best strategy is monotonous (idling, waiting out the clock, one-pattern spam), treat it as a defect.

### Measurement circularity

When tuning a parameter (a timer, a gauge, a spawn rate), do not measure with a policy whose behavior is defined by that parameter. A policy that waits "while the bonus bar is above 80 %" waits longer when the bar slows, so the bar never looks slow enough. Measure with a policy independent of the parameter, then check the dependent policies afterwards.

## 6. Simulated-Player Sanity Checks

The checks below use the input kinds `aimed` (a precise, targeted action), `reactive` (a response to a visible event), and `escape` (a panic or evasive action). These fit tap-style controls; for hold, analog, or multi-button schemes, define kinds that separate deliberate precise actions from panic actions and apply the same checks.

Before drawing balance conclusions, check each non-trivial policy for artifacts of its own implementation. A policy that fails a check is a harness defect, not evidence about the game.

- **Failure attribution (all profiles):** break down deaths by cause *and* by the kind of input that preceded them. A large share following one input kind (for example, 75 % of deaths after escape presses) needs an explanation before the runs are trusted.
- **Belief sanity (policies that estimate positions or hidden state):** log estimated versus true values. Stale estimates must not drift toward the player or collapse onto a single point. Observed case: stale-blip extrapolation converged on the player, so the bot panic-pressed about every 0.8 s and most of its deaths followed those presses.
- **Input rate (`human-limited` only):** report aimed and reactive/escape inputs separately. Aimed inputs stay within the re-orientation limit; escape inputs recurring on a steady cadence without a matching visible threat indicate a belief or trigger defect even when the overall rate looks human.
- **Execution probe (`human-limited` only):** confirm the policy cannot perform accurate actions closer together than its re-orientation delay; measure the minimum interval between aimed inputs.

- **Ceiling check (`oracle` and `precise`):** ask whether the strong policy's decisions, not the game, limit its results. Similar results for the strong and human-limited policies raise the question but do not answer it. Rule out the innocent explanations first: the metric is saturated (both clear everything, or both hit a score cap), or the game does not reward execution precision, so the profiles should not differ. Then look for direct evidence: the strong policy fails in ways a person would plainly avoid (chasing an unreachable target, sitting in a telegraphed hazard); fixing a defect in the policy moves results more than a rule change does; or a play report describes a person outperforming it. Only with such evidence is the policy the ceiling, and its results then say nothing about how hard the game is.
- **Hold-duration probe (`human-limited`, controls that read hold time):** drive the control with presses of realistic length (see *Input duration*) and confirm the intended result is reachable. A policy that only taps reports nothing about such a control.

- **Missing-ability check (all profiles):** before reading "this element does not matter" or "this option is weak" from a policy, ask whether the policy has the ability the element works through: planning ahead, staying still, perceiving the telegraph, buying for a later phase. If not, name the missing ability and report the result as undetermined until a policy gains it or play settles it. If none can be named, the negative result stands. Observed case: policies that never stand still ranked a character built on standing still among the weakest; a person cleared with it while stationary 49 % of the time.

- **Reach check (all profiles):** when a change that should affect a policy leaves its figures identical to several decimal places, the change is not reaching the policy; find out why before reading the result. A common cause is a list of kinds the policy uses to classify entities (which are bosses, threats, targets) that a new kind is missing from, so the policy meets it with the wrong settings. Add each new kind to every such list in the same change. Observed case: fits to a new boss came out the same to four places as without the boss's settings, because the policy took only the original boss kind for a boss; three fits had never fitted that boss.

Oracle and precise policies are expected to act faster than humans; do not apply the human input-rate checks to them.

## 7. Telemetry Events

Log raw events first, then aggregate them into `log-contract.md`.

Recommended raw event shapes:

```json
{"tick": 120, "type": "input", "pressed": true, "held": false, "kind": "aimed"}
{"tick": 184, "type": "spawn", "kind": "hazard", "x": 92, "y": 38}
{"tick": 240, "type": "score", "amount": 2, "reason": "near_miss", "x": 41, "y": 62}
{"tick": 301, "type": "death", "cause": "collision", "object": "hazard", "x": 47, "y": 65, "preceding_input_kind": "escape", "since_last_input_ms": 180}
```

Aggregate at least:

- Death clusters, causes, position distribution, and deaths shortly after input.
- Spawn intervals, position distribution, type distribution, and minimum distance to player when available.
- Scoring triggers, score amounts, score timing, and whether score correlates with raw input count.
- Input pattern summaries such as hold duration, press interval distribution, and dominant simple pattern.
- For policies that declare input kinds: inputs by kind, and deaths by preceding input kind and time since that input.
- Usage: tag each player action and each score event with its source mechanic, sample the player's position into a few named regions of the play space, and log every threat activation and every hit it lands. Aggregate into share of actions and score per mechanic, share of time per region, fires and hits per threat per minute, and the longest stretch with no primary threat present.

Usage is read against the design, not against a universal threshold. State the expected picture first ("most score comes from the core interaction", "the whole play space is used", "every threat is a real danger"), then compare. Typical findings: the core mechanic supplies a small share of actions because a cheaper action does the same job; most of the play space is never entered because every action is available in one band; a threat fires but never hits because one small movement always escapes it; the primary threat is absent for long stretches because its respawn waits on something the player keeps resetting.

## 8. Output And Discovery

The skill does not require a universal file path. Prefer the project's existing convention.

Reasonable output targets:

- stdout JSON for CLI tools and CI.
- `logs/balance/*.json`
- `reports/balance/*.json`
- `artifacts/balance/*.json`
- `test-results/balance/*.json`

If adding a new harness to a project, document the command that produces the report and the expected output path near the harness. The evaluator should be able to rerun the same command after a gameplay change.

## 9. Incomplete Reports

Score, elapsed time, and `exploratory_ratio` are useful summary signals, but they are not enough to diagnose balance.

If any of the five telemetry perspectives (death, spawn, scoring, input, usage) are missing:

1. Mark the report as insufficient for root-cause balance judgment.
2. Keep the existing summary metrics as baseline signals.
3. Add raw event logging or aggregation for the missing perspective.
4. Rerun the same monotonous and exploratory policies with deterministic seeds.
5. Only then propose structural gameplay fixes.

## 10. Failure Modes

Reject or revise the harness when:

- The renderer and simulator use different gameplay constants.
- Randomness is not seeded.
- Monotonous and exploratory runs use different game settings.
- The exploratory runner gets hidden information that a player cannot perceive.
- A policy's execution profile is undeclared, or difficulty and pacing targets were set from `oracle` or `precise` runs.
- A policy failed a sanity check in section 6 and its runs were still used for conclusions.
- The public input schema or visible-state schema is undocumented.
- The logger awards score from input facts rather than in-game causal events.
- The report only contains summary score and elapsed time, with no death/spawn/scoring/input/usage breakdown.
- The strong policy was shown to be the ceiling and difficulty was still judged from it, or it was declared the ceiling from close results alone.
- A step of *Calibrating against play reports* was violated: wrong build, altered replay, refit on unplayed rules, or an earlier rung overwritten.
- A goal-driven game was evaluated without the objective-ignoring policies.
- Before/after comparisons use different seeds, budgets, policies, or max ticks without explanation.
