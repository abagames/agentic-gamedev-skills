# Verification Gates

Run the cheapest deterministic gates first, then evaluate the live result.

## Static contract

- Validate IDs, aliases, classifications, budgets, and numeric ranges.
- Confirm every audible gameplay event is wired and every intentional `none` is explicit.
- Confirm an empty audible registry is declared `audioMode: silent`, not accidentally omitted.
- Review unreachable program/cue warnings; retain an orphan only when sound-test, debug, or
  future-variant ownership is explicit.
- Confirm the primitive set and master controls remain within the hardware profile.
- Confirm no direct synth calls leaked into gameplay code.

Use `scripts/validate-audio-kit.mjs` for the generic manifest or port its invariants into the
host project's tests.

The generic validator proves only manifest-local constraints. It cannot prove coverage against
events omitted from the manifest or runtime BGM/SE arbitration across arbitrary event orderings.
Compare the manifest with a game-owned event inventory or mock emission log, and test shared
voices with project-native scenarios.

## Headless behavior

With a mock adapter, assert:

- each gameplay action emits the expected abstract event;
- alias resolution selects the expected program/cue;
- mute and demo-sound gates suppress output;
- the per-frame repeat cap works;
- priority/arbitration drops or shortens the intended lower-priority voice;
- no voice starts more than one note in a single scheduler tick, and total starts per tick
  stay within the voice limit, under the densest event burst the game can produce;
- the declared same-tick policy is what actually happened — dropped, coalesced,
  redistributed or deferred — rather than a silent retrigger;
- BGM plus worst-case SE/jingle collisions stay within the effective shared voice limit;
- fixed options and seed reproduce exactly.

For game-owned audio on browser targets, inject host visibility through the bus boundary and
assert:

- hidden stops or suspends active output, records the applied strategy, and blocks subsequent
  adapter starts;
- repeated hidden and visible notifications do not duplicate stop, suspend, resume, listener,
  or playback operations;
- after stop, visible restarts each continuous cue still eligible under current game state
  exactly once;
- after suspend, visible stops suspended cues that became ineligible and resumes each eligible
  existing cue exactly once without creating a duplicate instance;
- user mute, game pause/end, disabled demo sound, and missing user activation remain silent;
- one-shots emitted while hidden are dropped rather than flushed on return;
- a rejected or activation-blocked restart or resume produces no uncaught error, creates no
  duplicate instance, and remains recoverable through the next valid user-activation path.

## Timeline and BGM

- Assert note/program intervals have positive duration.
- Assert active voices never exceed the profile limit.
- Assert shared-noise collisions are resolved.
- Assert loop starts/releases pair and no tail exceeds the allowed boundary.
- Assert adaptive layer changes occur only at declared musical/game boundaries.
- Where a scheduler on the main thread or game loop queues notes ahead on the audio clock, run
  the music with injected frame stalls longer than its lookahead and assert that every note
  starts on the step grid and none starts late. A stall longer than the lookahead lets the
  audio clock pass the next step; then notes start late, or the grid restarts at the current
  time and the beat shifts. Make the lookahead longer than the longest stall the game
  produces, skip missed steps on the same grid instead of playing them late or restarting it,
  and drive visuals tied to the beat from when each note sounds, not from when it was
  scheduled. Observed case: with 180–330 ms stalls on 8% of frames and 0.12 s of lookahead,
  25 of 57 notes fell off the grid; with 0.3 s and skipping on the grid, 0 of 55.
- Where sections follow gameplay boundaries, assert each section change's offset from its
  gameplay boundary stays within the bound set in *Aligning section changes with gameplay*
  ([composition-workflow.md](composition-workflow.md)).

## Rendered-output measurement

Schema and timeline checks prove that program data is well formed. They cannot distinguish a
program that plays from one that is silent, clipped, or buried under the music. Whenever the
host can render faster than real time or capture its output — an offline render, a file
bounce, an engine capture node, a headless mixer, a hardware-accurate emulator — measure the
result and assert on it.

This is what an executor that cannot listen has instead of listening. It is not a
replacement: it catches what a listener notices in the first second, and nothing beyond that.

Measure at least peak level, RMS, onset time, and last audible sample, per program and per
cue. Then assert:

- **nothing is silent** — peak above an audibility floor;
- **the whole mix is loud enough** — measured at the final output, after the master gain and any limiter, the loudest event sits near the declared ceiling. A mix that never clips can still be a tenth of the level it should be, and a compressor used as a limiter can cut short sounds to a fraction of their declared gain;
- **nothing clips** — peak below the ceiling the master chain declares;
- **onset matches the declared start** — a program that begins late has a bug in its first
  step, not a taste problem;
- **the tail ends inside the declared bound** — program duration, or the loop boundary for a
  cue.

### Compare levels only within a co-occurrence group

Group events by what can actually sound at the same time: per state, per screen, per cue.
Require each event in a group to clear the continuous material of that group by a margin
recorded in the frozen contract.

Comparing every event against the loudest cue in the whole game is the common error, and it
fails in both directions — it rejects events that can never be heard against that cue, and it
passes events that are inaudible under the one they actually share a screen with.

Prefer asserting the **intended ordering** over absolute numbers: control feedback above the
bed it plays over, reward and danger above ordinary consequence, ambience below both, BGM
under all of it. Ordering survives a change to the master gain; absolute thresholds do not.
Where a margin is needed, record one per group and justify it, rather than inheriting a number
from another project.

Always include one specific pair: the most frequently triggered feedback sound against the BGM
of the state it plays in. It is short, it repeats, and it is the sound most often left 10 dB
under the music. If raising it would make it tiring, move it to a register the music does not
occupy instead of leaving it buried.

### Check pitched effects against the music's key

When BGM exists, the contract records, per pitched SE and jingle, whether it is meant to sit in
the BGM's key. For those that are, collect their pitches, including the variants produced by
chain, level, or multiplier steps, and assert that they belong to the declared scale. A stinger
built on a chord foreign to the tune, or an effect that rises by a fixed interval per step, is
correct in isolation and can be wrong the moment the music plays under it; the check exists to
catch that when it was not intended.

It is not a rule that everything be consonant. Intended dissonance, chromatic motion, warning
tones, and unpitched or noise effects are declared as exceptions with a reason, and the check
skips them. An event with no declaration either way fails, so the choice is always explicit.

### When rendering is not available

Some hosts cannot be captured, and some targets define levels in hardware the project does not
run. Say so in the completion report, then fall back to the weaker check the data still
supports: declared gains compared against each other and against the master chain, in the same
co-occurrence groups. Do not let the absence of a renderer turn into an absence of any level
reasoning at all.

## Runtime health

Load the real game in its target runtime. Exercise idle, normal input bursts, rapid repeated
actions, death/clear transitions, pause/resume, restart, and attract mode. Fail on console/audio
exceptions or an uninitialized-context path that loses events permanently.

For game-owned browser audio, also exercise a real hidden -> visible transition. Confirm physical
silence while hidden and one state-correct restoration after return. Test both stop and suspend
restoration when the implementation supports both; otherwise test its declared strategy. A
synthetic `visibilitychange` event that leaves `document.visibilityState` unchanged is not
sufficient evidence. If the pinned engine or library owns visibility handling, verify that
behavior instead of layering a second listener over it.

## Experience evaluation

Audition at conservative volume during play, not only in a sound-test screen. Check:

- player actions remain readable during the densest BGM passage;
- hit, danger, reward, and cabinet sounds occupy distinct pitch/timbre/time regions;
- repetitive actions do not create painful machine-gun stacking;
- jingles remain rare phrases and do not become background music;
- BGM repetition supports rather than obscures the game's rhythm;
- silence is preserved where it increases tension or clarity;
- several seeds vary audibly while retaining the same game identity.

Document listening limitations when audio output cannot be auditioned. Do not replace listening
with waveform/schema checks, and do not replace deterministic checks with listening alone.

## Completion evidence

Record:

- hardware profile and fidelity claim;
- BGM mode and cue count;
- SE/jingle/event coverage counts;
- maximum measured program and cue durations;
- maximum measured concurrency, and maximum note-starts per voice per tick;
- measured peak/RMS per program and cue, the co-occurrence groups compared, and the margin
  used — or an explicit statement that the host could not be rendered or captured;
- determinism and loop results;
- runtime test command;
- listening context and unresolved risks.
