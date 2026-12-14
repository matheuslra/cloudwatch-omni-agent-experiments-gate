# Terraform version

Creates the same resources as the [CloudFormation template](../cloudformation/template.yaml): the experiment, its execution role, its results log group and the gate caller policy. See the [main README](../README.md) for what each one is for and how the gate runs.

The `hashicorp/aws` provider has no CloudWatch experiment resource yet, so the experiment is `awscc_cloudwatch_experiment` from the Cloud Control provider (`hashicorp/awscc` 1.112 or later). Everything else uses `hashicorp/aws`.

## Before you start

- Terraform 1.6 or later, with AWS credentials for the account.
- An agent behind an HTTPS endpoint whose spans reach CloudWatch with a `service.name`.

## Deploy

```bash
terraform init
terraform apply \
  -var service_name=support-agent \
  -var environment_name=beta \
  -var agent_base_url=https://agent.example.com \
  -var dataset_id=ds-example
```

| Variable | Default | Notes |
| --- | --- | --- |
| `region` | `us-east-1` | A [Region where CloudWatch Omni is available](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/omni-supported-regions.html) |
| `experiment_name` | `support-agent-release-gate` | The name `experiments run --experiment` uses |
| `service_name` | `support-agent` | The `service.name` on your agent's spans. Can't change later |
| `environment_name` | `beta` | Can't change later |
| `agent_base_url` | `https://agent.example.com` | Scheme, host and port only. Can't change later |
| `dataset_id` | `ds-example` | The AgentCore dataset the gate reads |

## Outputs

`experiment_id`, `experiment_arn`, `execution_role_arn`, `results_log_group_name`, and `gate_caller_policy_arn`, which you attach to your pipeline's role.

## Clean up

```bash
terraform destroy
```
