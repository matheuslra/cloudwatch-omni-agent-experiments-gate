# The same resources as cloudformation/template.yaml.

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  account   = data.aws_caller_identity.current.account_id
  partition = data.aws_partition.current.partition
}

# Run records land here, one log stream per run. The name must start with
# /aws/cloudwatch/experiments/ and the group must use the Standard log class.
resource "aws_cloudwatch_log_group" "results" {
  name              = "/aws/cloudwatch/experiments/${var.experiment_name}"
  log_group_class   = "STANDARD"
  retention_in_days = 90
}

# CloudWatch assumes this role to write run records. The conditions limit it to
# experiments in this account and Region.
resource "aws_iam_role" "execution" {
  name_prefix = "omni-experiments-gate-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "cloudwatch.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = {
        StringEquals = { "aws:SourceAccount" = local.account }
        ArnLike      = { "aws:SourceArn" = "arn:${local.partition}:cloudwatch:${var.region}:${local.account}:experiment/*" }
      }
    }]
  })
}

resource "aws_iam_role_policy" "write_run_records" {
  name = "write-run-records"
  role = aws_iam_role.execution.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # A list call: the service checks that the results log group exists by name prefix.
      {
        Sid      = "DescribeLogGroups"
        Effect   = "Allow"
        Action   = "logs:DescribeLogGroups"
        Resource = "*"
      },
      {
        Sid      = "ResultsLogs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:GetLogEvents"]
        Resource = [aws_cloudwatch_log_group.results.arn, "${aws_cloudwatch_log_group.results.arn}:*"]
      },
    ]
  })
}

resource "awscc_cloudwatch_experiment" "gate" {
  name            = var.experiment_name
  description     = "Release gate for the agent. Runs from CI with a rule and --control latest-passed."
  experiment_type = "DATASET"

  target = {
    service_name = var.service_name
    environment  = var.environment_name
    definition = {
      https_endpoint = {
        base_url = var.agent_base_url
      }
    }
  }

  experiment_config = {
    dataset = {
      execution_role_arn  = aws_iam_role.execution.arn
      results_log_group   = aws_cloudwatch_log_group.results.name
      collect_trace_stats = false
    }
  }

  # The service assumes the role when it creates the experiment, so the role's policy must exist first.
  depends_on = [aws_iam_role_policy.write_run_records]
}

# Attach this to the identity your pipeline uses (for example a GitHub OIDC role).
# The gate runs from your code, so the caller scores with its own credentials.
resource "aws_iam_policy" "gate_caller" {
  name_prefix = "omni-experiments-gate-caller-"
  description = "Lets a CI job run the release gate against one experiment."
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Runs have no ARN of their own: run actions are authorized on the experiment's ARN.
      {
        Sid    = "RunTheGate"
        Effect = "Allow"
        Action = [
          "cloudwatch:GetExperiment",
          "cloudwatch:StartExperimentRun",
          "cloudwatch:GetExperimentRun",
          "cloudwatch:ListExperimentRuns",
          "cloudwatch:PutExperimentRunResults",
          "cloudwatch:CompleteExperimentRun",
          "cloudwatch:StopExperimentRun",
        ]
        Resource = awscc_cloudwatch_experiment.gate.arn
      },
      # The CLI finds the experiment by name, and the list call is not scoped to one ARN.
      {
        Sid      = "FindTheExperiment"
        Effect   = "Allow"
        Action   = "cloudwatch:ListExperiments"
        Resource = "*"
      },
      # Built-in evaluators are named in your own account and Region.
      {
        Sid    = "ScoreWithTheRulesEvaluators"
        Effect = "Allow"
        Action = ["bedrock-agentcore:GetEvaluator", "bedrock-agentcore:Evaluate"]
        Resource = [
          for id in ["Builtin.Correctness", "Builtin.GoalSuccessRate", "Builtin.Helpfulness"] :
          "arn:${local.partition}:bedrock-agentcore:${var.region}:${local.account}:evaluator/${id}"
        ]
      },
      {
        Sid      = "LoadTheDataset"
        Effect   = "Allow"
        Action   = "bedrock-agentcore:GetDataset"
        Resource = "arn:${local.partition}:bedrock-agentcore:${var.region}:${local.account}:dataset/${var.dataset_id}"
      },
      {
        Sid    = "CollectTheAgentsSpans"
        Effect = "Allow"
        Action = ["logs:StartQuery", "logs:GetQueryResults"]
        Resource = [
          "arn:${local.partition}:logs:${var.region}:${local.account}:log-group:aws/spans",
          "arn:${local.partition}:logs:${var.region}:${local.account}:log-group:aws/spans:*",
        ]
      },
    ]
  })
}
