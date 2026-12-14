# CloudFormation version

`template.yaml` creates the experiment, its execution role, its results log group and `GateCallerPolicy`. See the [main README](../README.md) for what each one is for and how the gate runs.

## Before you start

- The AWS CLI v2, with credentials for the account and a [Region where CloudWatch Omni is available](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/omni-supported-regions.html).
- Permission to create the stack's resources, including `cloudwatch:CreateExperiment` and `iam:PassRole` on the execution role.
- An agent behind an HTTPS endpoint whose spans reach CloudWatch with a `service.name`.

## Deploy

```bash
aws cloudformation deploy \
  --stack-name sample-omni-experiments-gate \
  --template-file template.yaml \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides \
    ServiceName=support-agent \
    EnvironmentName=beta \
    AgentBaseUrl=https://agent.example.com \
    DatasetId=ds-example
```

| Parameter | Default | Notes |
| --- | --- | --- |
| `ExperimentName` | `support-agent-release-gate` | The name `experiments run --experiment` uses |
| `ServiceName` | `support-agent` | The `service.name` on your agent's spans. Can't change later |
| `EnvironmentName` | `beta` | Can't change later |
| `AgentBaseUrl` | `https://agent.example.com` | Scheme, host and port only. Can't change later |
| `DatasetId` | `ds-example` | The AgentCore dataset the gate reads |

The target can't change after the experiment exists, so changing `ServiceName`, `EnvironmentName` or `AgentBaseUrl` replaces the experiment, and its run history goes with it.

## Outputs

`ExperimentId`, `ExperimentArn`, `ExecutionRoleArn`, `ResultsLogGroupName`, and `GateCallerPolicyArn`, which you attach to your pipeline's role.

## Clean up

```bash
aws cloudformation delete-stack --stack-name sample-omni-experiments-gate
```
