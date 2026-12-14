variable "region" {
  description = "A Region where CloudWatch Omni is available"
  type        = string
  default     = "us-east-1"
}

variable "experiment_name" {
  description = "Name the gate step finds the experiment by (experiments run --experiment)"
  type        = string
  default     = "support-agent-release-gate"
}

variable "service_name" {
  description = "The service.name on your agent's spans. It cannot change after the experiment exists"
  type        = string
  default     = "support-agent"
}

variable "environment_name" {
  description = "The environment the gate tests, for example beta. It cannot change after the experiment exists"
  type        = string
  default     = "beta"
}

variable "agent_base_url" {
  description = "Scheme, host and port of the agent endpoint the gate calls. It cannot change after the experiment exists"
  type        = string
  default     = "https://agent.example.com"
}

variable "dataset_id" {
  description = "ID of the AgentCore dataset the gate tests (agentcore:<dataset_id>@<version>)"
  type        = string
  default     = "ds-example"
}
