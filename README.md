# Gate agent releases on CloudWatch Omni experiments

Sample code for the blog post [Your Agent's Release Gate Is Graded by Another Model](https://matheusarrais.com/blog/cloudwatch-omni-agent-experiments-gate/).

CloudWatch Omni experiments run a new agent version against a dataset, score every case with LLM evaluators, and end with a verdict your pipeline can fail on. The evaluators are judge models, and a judge scores the same answer a little differently on every run. So the rule you gate on has to tell a real regression from judge noise. This repo gives you the gate's infrastructure, a rule built for that, and a local demo that shows the difference.

| Rule | What fails the run | Same agent, re-scored | A version that breaks one case but raises the pass rate |
| --- | --- | --- | --- |
| Pass-rate floor only | Pass rate under 80% | Passes | Passes |
| No score regressions (`regressedScores`) | Any case scored lower than on the last passing run | Can fail on noise alone | Fails |
| Noise-tolerant (`gate/rule.json`) | A case that passed last time now fails, the average drops past an allowed margin, or the pass rate goes under the floor | Passes unless the judge noise is larger than the margin | Fails |

## What gets deployed

- **The experiment** (`AWS::CloudWatch::Experiment`) for an agent behind an HTTPS endpoint, bound to its `service.name` and environment. The target can't change after the experiment exists.
- **The results log group** `/aws/cloudwatch/experiments/<experiment name>`, Standard class, 90-day retention. Each run writes a log stream here.
- **The execution role** that CloudWatch assumes to write run records. Its trust policy names `cloudwatch.amazonaws.com` and is limited to experiments in your account and Region with `aws:SourceAccount` and `aws:SourceArn`.
- **`GateCallerPolicy`**, a managed policy for the identity your pipeline runs as. It allows runs on this one experiment, scoring with the three built-in evaluators the rule names, reading one dataset, and querying `aws/spans`. The stack creates the experiment, so the pipeline needs no `CreateExperiment` or `iam:PassRole`.

It deploys no agent. Point `AgentBaseUrl` and `gate/agent-spec.json` at yours.

## Pick a version

| Tool | Folder |
| --- | --- |
| AWS CloudFormation | [cloudformation/](cloudformation/README.md) |
| AWS CDK (TypeScript) | [cdk/](cdk/README.md) |
| Terraform | [terraform/](terraform/README.md) |

Deploy one of them. All three create the same resources with the same names. Runs cost what their evaluations and your agent's model calls cost, and the run page shows an estimated cost for each run. The results log group is billed like any log group.

## Try the noise first, on your machine

`scripts/noise_drill.sh` runs the SDK's local mode against a tiny stand-in agent (`demo/agent.py`) and a code evaluator that jitters its scores the way a judge does (`demo/evals/noisy_judge.py`). Local mode computes verdicts with the same rules as the service. With code evaluators only, it makes no AWS call and needs no credentials.

```bash
python -m venv .venv && . .venv/bin/activate
pip install "omni-experiments @ git+https://github.com/aws-observability/cloudwatch-omni-experiments-sdk-python"
scripts/noise_drill.sh 5
```

The script:

1. Runs agent `v1` once with a pass-rate floor, so a passing run exists to compare with.
2. Re-runs the same `v1` five times under `demo/rules/strict.json` (No score regressions) and `demo/rules/tolerant.json`, each against the last passing run, and counts the failures. Nothing about the agent changed between these runs.
3. Switches to `v2`, which fixes two cases and breaks one, so its pass rate goes up. It runs the tolerant rule, which catches the broken case, and then the floor alone, which doesn't.

## Gate a pipeline

1. Deploy one version of the stack, with your agent's service name, environment and base URL.
2. Attach the `GateCallerPolicyArn` output to the role your pipeline assumes.
3. Edit `gate/agent-spec.json` for your agent: its URL, where `{{sessionId}}` goes, and how it authenticates. The file never holds the credential; `ENV:AGENT_TOKEN` reads it from the environment.
4. Make the first passing run with `gate/rule-bootstrap.json` and no `--control`. `--control latest-passed` exits 3 until one exists.
5. Copy `gate/github-actions-gate.yml` into your agent's repo. It runs `experiments check`, then `experiments run` with `gate/rule.json` and `--control latest-passed`. The exit code is the verdict.

## Before you use it

- **Always pass a rule.** A run without one has no verdict and exits 0, so the pipeline step passes.
- **Set the Region.** The CLI defaults to us-east-1 and doesn't read `AWS_REGION`. Use `--region` or `OMNI_EXPERIMENTS_REGION`, and match the Region your agent's traces reach.
- **Propagate the session ID.** The SDK finds each case's spans by the session ID it sends. If your agent doesn't put it on its spans as `session.id`, every case ends Not scored.
- **Keep the floor.** Each run is compared with the last passing run, so small allowed drops can add up release after release. A fixed pass-rate floor stops that.
- **Re-bootstrap after a dataset or evaluator change.** A control run must use the same dataset version and evaluators, so the next gated run exits 3 until you make one passing run without a comparison.
- **Keep regressed cases in the dataset** after you fix them, so later versions are measured against them.

## Clean up

Delete the stack with the tool you used: [CloudFormation](cloudformation/README.md#clean-up), [CDK](cdk/README.md#clean-up) or [Terraform](terraform/README.md#clean-up). The results log group is deleted with it. Remove `demo/.omni` to delete the local runs.

## What CI checks

The Security workflow runs on every push with no AWS credentials:

- **Secret scan:** gitleaks over the full history.
- **Code scan:** CodeQL for Python, TypeScript and the workflows, failing on any finding.
- **Smoke test:** cfn-lint on the template, `cdk synth`, `terraform fmt -check` and `terraform validate`, a syntax check of the demo and the scripts, a parse of every rule, the agent spec, the dataset and the example workflow, and a request to the demo agent.

The CloudFormation template and the synthesized CDK template also pass CloudFormation's `ValidateTemplate` API.

## Learn more

- [Experiments](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/omni-agents-experiments.html), Amazon CloudWatch User Guide
- [How experiments use AI](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/omni-experiments-how-experiments-use-ai.html), Amazon CloudWatch User Guide
- [Experiments SDK for Amazon CloudWatch Omni](https://github.com/aws-observability/cloudwatch-omni-experiments-sdk-python), GitHub
- [Amazon CloudWatch Omni now includes agent experiments, agent cost, and SLOs](https://aws.amazon.com/about-aws/whats-new/2026/12/cloudwatch-omni-agent-observability-v2/), AWS What's New

This is sample code for learning, not an official AWS project. Review it before you use it in your environment.

## License

[MIT-0](LICENSE)
