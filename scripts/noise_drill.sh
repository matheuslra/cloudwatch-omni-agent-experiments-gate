#!/usr/bin/env bash
# Runs the local demo: the same agent version re-scored by a noisy judge under two rules, then a
# version that raises the pass rate while breaking a case. Everything runs on your machine with the
# SDK's local mode: no AWS account, no credentials, nothing sent anywhere.
#
#   pip install "omni-experiments @ git+https://github.com/aws-observability/cloudwatch-omni-experiments-sdk-python"
#   scripts/noise_drill.sh [repeats]
set -uo pipefail

REPEATS="${1:-5}"
cd "$(dirname "$0")/../demo"
mkdir -p .omni

AGENT_PID=""
start_agent() {
  [ -n "$AGENT_PID" ] && kill "$AGENT_PID" 2>/dev/null
  python agent.py --version "$1" --port 8080 &
  AGENT_PID=$!
  sleep 1
}
trap '[ -n "$AGENT_PID" ] && kill "$AGENT_PID" 2>/dev/null' EXIT

run() { # run <rule> [extra args...]; prints the exit code
  local rule="$1"; shift
  experiments run --local --experiment noise-drill --dataset cases.jsonl \
    --agent-endpoint http://localhost:8080/invoke \
    --evaluator evals/noisy_judge.py:NoisyJudge --rule "rules/$rule.json" "$@" > /dev/null 2>&1
  echo $?
}

verdict() { case "$1" in 0) echo PASSED ;; 1) echo FAILED ;; 2) echo "DID NOT FINISH" ;; *) echo "ERROR ($1)" ;; esac; }

start_agent v1
echo "Baseline: v1 with a fixed pass-rate floor -> $(verdict "$(run floor)")"

strict_fail=0; tolerant_fail=0
for i in $(seq 1 "$REPEATS"); do
  s=$(run strict --control latest-passed)
  t=$(run tolerant --control latest-passed)
  [ "$s" = 1 ] && strict_fail=$((strict_fail + 1))
  [ "$t" = 1 ] && tolerant_fail=$((tolerant_fail + 1))
  echo "Rerun $i of the same v1: no-score-regressions $(verdict "$s"), noise-tolerant $(verdict "$t")"
done
echo "Same agent, $REPEATS reruns: no-score-regressions failed $strict_fail, noise-tolerant failed $tolerant_fail"

start_agent v2
# Tolerant first: a passing floor-only run would become the "last passing run" and hide the regression.
echo "v2 with noise-tolerant (regressedCases <= 0)            -> $(verdict "$(run tolerant --control latest-passed)")"
echo "v2 (pass rate up, one case broken) with the floor only  -> $(verdict "$(run floor)")"
echo "Runs are in demo/.omni. Open them with: experiments list --local"
