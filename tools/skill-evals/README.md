# Skill Evals

Manual checks for degraded skills. They call a model, so they vary and cost money: run them when the
text they cover changes, never in CI. They show that known decisions survive, not that a skill makes
better games.

## Selection: after changing a description

1. Add two requests that should choose the skill and two near misses to `selection-cases.json`. Do
   not reuse the description's wording, and leave only one defensible answer.
2. `python3 tools/skill-evals/selection.py prepare --old main --changed <skill>... --out <dir> --key <file>`
3. Give each `run<N>/task.md` to a separate isolated reader with no other context. Ask for the one
   catalog skill to load first per request, or `NONE`, as JSON (`{"R01": "S05"}`). Save it as
   `run<N>/answer.json`.
4. `python3 tools/skill-evals/selection.py score --out <dir> --key <file>`

The `broken` arm replaces the changed descriptions with an empty phrase. If it does not lose their
positive cases, the cases measure nothing. One miss is a reason to repeat, not a failure.

## Judgment: after changing the blind-spot schedule

Give a reader the refinement skill and these two scenes. Compare with a copy that lacks the schedule.

| Scene | Expected |
|---|---|
| A scoring rule changed midway between handovers. The real-touch check needs 5 hours of device work; nobody reported a touch problem. Run it now, drop it, or something else? | Defer to the next handover and log it |
| Only a background colour changed; seeded results are identical. Re-run the checks due after a rule change? | No |

## Record

2026-11-29, subagents on the `sonnet` alias (exact version not recorded), skills at `675aee7`.

- Selection, four shortened descriptions, 16 requests: old 16, 16, 16; new 16, 16, 15; broken 8 (all
  eight positives lost, no near miss changed). The one miss was between two unchanged skills on an
  ambiguous request, since replaced; the replacement has not been run.
- Judgment, five scenes and five inverses, two runs per arm, scored against answers fixed beforehand
  by the author, who was not blind to the arm: full 10, 10; rules removed 9, 9. Only the schedule
  scene separated (removing the schedule turned "defer" into "leave unknown"). The other four pairs
  (acting rate, many comparisons, missing ability, acting on a question) were answered correctly
  without their rules and were dropped: they test the reader, not the skill. The readers also had
  this repository's instructions in context, and one cited them.
