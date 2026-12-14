# CDK version

A TypeScript app that creates the same resources as the [CloudFormation template](../cloudformation/template.yaml): the experiment, its execution role, its results log group and `GateCallerPolicy`. See the [main README](../README.md) for what each one is for and how the gate runs.

CDK has no L2 construct for experiments yet, so `lib/stack.ts` uses the L1 `CfnExperiment` from `aws-cdk-lib/aws-cloudwatch` (2.279.0 or later). `cdk synth` warns `Unknown resource type 'AWS::CloudWatch::Experiment'` because CDK's bundled validation schema predates the type. The synthesized template is correct, and CloudFormation's `ValidateTemplate` accepts it.

## Before you start

- Node.js 24 and the AWS CLI v2, with credentials for the account and a [Region where CloudWatch Omni is available](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/omni-supported-regions.html).
- A bootstrapped environment: `npx cdk bootstrap` once per account and Region.
- An agent behind an HTTPS endpoint whose spans reach CloudWatch with a `service.name`.

## Deploy

```bash
npm ci
npx cdk deploy \
  -c serviceName=support-agent \
  -c environmentName=beta \
  -c agentBaseUrl=https://agent.example.com \
  -c datasetId=ds-example
```

| Context key | Default | Notes |
| --- | --- | --- |
| `experimentName` | `support-agent-release-gate` | The name `experiments run --experiment` uses |
| `serviceName` | `support-agent` | The `service.name` on your agent's spans. Can't change later |
| `environmentName` | `beta` | Can't change later |
| `agentBaseUrl` | `https://agent.example.com` | Scheme, host and port only. Can't change later |
| `datasetId` | `ds-example` | The AgentCore dataset the gate reads |

The stack is named `sample-omni-experiments-gate`, as in the CloudFormation version.

## Outputs

`ExperimentId`, `ExperimentArn`, `ExecutionRoleArn`, `ResultsLogGroupName`, and `GateCallerPolicyArn`, which you attach to your pipeline's role.

## Clean up

```bash
npx cdk destroy
```
