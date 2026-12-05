# BGM Composition Workflow

Use this only after selecting a BGM mode other than `none`.

## Phase 1: Intent and structure

Define:

- gameplay role: pulse, tension, spatial identity, reward, or pacing;
- tempo or event clock relationship;
- loop length and maximum acceptable repetition interval;
- tonal center or pitch collection, if tonal music is appropriate;
- sections or layers and the gameplay conditions that select them;
- voice roles and the physical voice budget;
- variation seed ownership.

Choose the smallest gameplay-facing intent surface that preserves meaningful control. Zero
continuous axes is valid for a fixed cue; one axis often represents escalation; two axes may
separate independent concerns such as danger and success or urgency and density. Derive mood,
tempo, register, arrangement, and technique probabilities internally. Expose more axes only
when the game supplies independently meaningful variables and tests can cover their interaction.

Keep form proportional to a play unit. A short round usually needs a compact loop, not a
multi-minute song form.

## Phase 2: Motifs and patterns

Select a small, tagged vocabulary for rhythm, pitch contour, bass motion, percussion, and
transitions. Require each motif to declare its duration and compatibility constraints.

- Include deliberate rests or held space.
- Link real variants instead of duplicating near-identical motifs.
- Preserve a recognizable hook across variations.
- Keep cadence/loop-safe variants for boundaries.
- Avoid an idle pattern that makes waiting musically or mechanically optimal.

Use deterministic weighted selection when generation occurs at load/runtime. Record selected
IDs for replay and diagnosis.

## Phase 3: Event realization

Map musical roles to physical/logical voices under the chosen hardware profile.

- Resolve collisions by priority; never silently exceed the voice limit.
- Keep noise monophonic when the profile shares one noise generator.
- Treat bass-only or restricted voices according to their declared pitch/timbre limits.
- Quantize timing to the target update granularity when fidelity requires it.
- Keep BGM and SE arbitration visible in diagnostics.

## Phase 4: Timbral techniques

Apply only techniques supported by the fixed primitive set: duty/timbre changes, pitch slides,
hardware-like sweeps, arpeggiation, short echo simulation, noise-mode changes, or bounded gain
motion. Gate techniques by style/section and keep them from becoming constant modulation.

Do not solve weak motifs with unlimited effects. Repair motif, register, rhythm, or arrangement
first.

## Phase 5: Timeline and loop

Finalize sorted events and compute:

- matched starts/releases;
- active voices over time;
- maximum concurrency;
- loop head/tail event windows;
- release or automation overhang;
- allowed loop-tail duration from the frozen contract;
- selected motif and arrangement IDs;
- replay options and seed.

Prefer a seamless boundary over a generic fade-out. Use a fade only when the cue is intentionally
one-shot or the game transition calls for it.

## Aligning section changes with gameplay

Changing the arrangement only at a phrase or bar boundary keeps the seam musical but makes the
music late. In the observed case, switches waited for the next 4-bar phrase and landed 2 to 4 s
after the section they announced; before that, switches cut mid-phrase and silenced sounding
notes within 15 ms. Decide for each transition which kind it is:

- **Known in advance** (a scripted timeline, timed sections, a countdown): schedule backwards
  from the gameplay boundary. Start a link at the last phrase boundary before it — a fill toward
  a climax, a descending or rising bridge ending on the dominant of the next section — and fit
  its length in whole beats, skipping beats at its head, so that the next section's downbeat
  falls on the gameplay boundary. Place a link only where the next section cannot simply
  continue the current material.
- **Not known in advance** (a phase set by player damage or a player choice): move at the next
  bar, with a short pickup over the beat before it.

In both, let notes that started before the cut ring out (a tail baked per segment or per bar)
and mark the start of the new section, for example with a crash, so the change sounds
intended. A restart or time jump — a new run, a warp, a rewind — resolves to a section start and
never resumes inside a link; in the observed case, a fresh start inside a lead-in stopped the
page with an error.

Measure every transition against the gameplay times it serves: run a level's timeline through
a mock audio context or an offline render and record the offset of each section change from its
gameplay boundary. Bound the predictable ones (in the observed case ±0.25 s, reached at −0.06 to
+0.19 s) and the unpredictable ones at one bar. Check each seam for clicks: the largest
sample-to-sample difference around the switch is no larger than in ordinary playback.

## Variation checks

Across representative seeds or runs, compare:

- event/timeline hashes;
- motif and arrangement spread;
- density and register;
- transition coverage;
- fallback frequency;
- loop and voice-budget violations.

Reject meaningless randomization that changes numbers without changing audible structure, and
reject uncontrolled variation that destroys cue identity.
