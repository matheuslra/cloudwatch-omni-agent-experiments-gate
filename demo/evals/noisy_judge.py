"""A code evaluator that behaves like an LLM judge: right answers score high, wrong ones low,
and every score moves a little on each run, the way a judge model's does.

The noise is the point of the demo. Real judges are not seeded, so neither is this one.
"""
import random

from omni_experiments.types import EvaluatorResult

NOISE = 0.04  # standard deviation of the score jitter


class NoisyJudge:
    evaluator_id = "judge"

    def score(self, case, outputs):
        want = case.turns[-1].expected_response or ""
        got = outputs[-1].output_text or ""
        correct = bool(want) and want.lower() in got.lower()
        center = 0.92 if correct else 0.30
        value = min(1.0, max(0.0, random.gauss(center, NOISE)))
        verdict = "contains" if correct else "does not contain"
        return [EvaluatorResult("judge", score=round(value, 3),
                                explanation=f"answer {verdict} {want!r}")]
