output "experiment_id" {
  value = awscc_cloudwatch_experiment.gate.experiment_id
}

output "experiment_arn" {
  value = awscc_cloudwatch_experiment.gate.arn
}

output "execution_role_arn" {
  value = aws_iam_role.execution.arn
}

output "results_log_group_name" {
  value = aws_cloudwatch_log_group.results.name
}

output "gate_caller_policy_arn" {
  value = aws_iam_policy.gate_caller.arn
}
