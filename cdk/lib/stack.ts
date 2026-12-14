import { CfnOutput, Stack, type StackProps } from 'aws-cdk-lib';
import * as cloudwatch from 'aws-cdk-lib/aws-cloudwatch';
import * as iam from 'aws-cdk-lib/aws-iam';
import * as logs from 'aws-cdk-lib/aws-logs';
import type { Construct } from 'constructs';

export interface GateSettings {
  experimentName: string;
  serviceName: string;
  environmentName: string;
  agentBaseUrl: string;
  datasetId: string;
}

// The same resources as cloudformation/template.yaml. CDK has no L2 construct for experiments
// yet, so the experiment is the L1 CfnExperiment.
export class ExperimentsGateStack extends Stack {
  constructor(scope: Construct, id: string, settings: GateSettings, props?: StackProps) {
    super(scope, id, props);
    const { account, region, partition } = this;

    // Run records land here, one log stream per run. The name must start with
    // /aws/cloudwatch/experiments/ and the group must use the Standard log class.
    const results = new logs.LogGroup(this, 'ResultsLogGroup', {
      logGroupName: `/aws/cloudwatch/experiments/${settings.experimentName}`,
      logGroupClass: logs.LogGroupClass.STANDARD,
      retention: logs.RetentionDays.THREE_MONTHS,
    });

    // CloudWatch assumes this role to write run records. The conditions limit it to
    // experiments in this account and Region.
    const role = new iam.Role(this, 'ExecutionRole', {
      assumedBy: new iam.ServicePrincipal('cloudwatch.amazonaws.com', {
        conditions: {
          StringEquals: { 'aws:SourceAccount': account },
          ArnLike: { 'aws:SourceArn': `arn:${partition}:cloudwatch:${region}:${account}:experiment/*` },
        },
      }),
    });
    // A list call: the service checks that the results log group exists by name prefix.
    role.addToPolicy(new iam.PolicyStatement({ actions: ['logs:DescribeLogGroups'], resources: ['*'] }));
    role.addToPolicy(new iam.PolicyStatement({
      actions: ['logs:CreateLogStream', 'logs:PutLogEvents', 'logs:GetLogEvents'],
      resources: [results.logGroupArn, `${results.logGroupArn}:*`],
    }));

    const experiment = new cloudwatch.CfnExperiment(this, 'Experiment', {
      name: settings.experimentName,
      description: 'Release gate for the agent. Runs from CI with a rule and --control latest-passed.',
      experimentType: 'DATASET',
      target: {
        serviceName: settings.serviceName,
        environment: settings.environmentName,
        definition: { httpsEndpoint: { baseUrl: settings.agentBaseUrl } },
      },
      experimentConfig: {
        dataset: {
          executionRoleArn: role.roleArn,
          resultsLogGroup: results.logGroupName,
          collectTraceStats: false,
        },
      },
    });
    // The service assumes the role when it creates the experiment, so the role's policy must exist first.
    experiment.node.addDependency(role);

    // Attach this to the identity your pipeline uses (for example a GitHub OIDC role).
    // The gate runs from your code, so the caller scores with its own credentials.
    const evaluator = (id: string) => `arn:${partition}:bedrock-agentcore:${region}:${account}:evaluator/${id}`;
    const caller = new iam.ManagedPolicy(this, 'GateCallerPolicy', {
      description: 'Lets a CI job run the release gate against one experiment.',
      statements: [
        // Runs have no ARN of their own: run actions are authorized on the experiment's ARN.
        new iam.PolicyStatement({
          sid: 'RunTheGate',
          actions: [
            'cloudwatch:GetExperiment', 'cloudwatch:StartExperimentRun', 'cloudwatch:GetExperimentRun',
            'cloudwatch:ListExperimentRuns', 'cloudwatch:PutExperimentRunResults',
            'cloudwatch:CompleteExperimentRun', 'cloudwatch:StopExperimentRun',
          ],
          resources: [experiment.attrArn],
        }),
        // The CLI finds the experiment by name, and the list call is not scoped to one ARN.
        new iam.PolicyStatement({ sid: 'FindTheExperiment', actions: ['cloudwatch:ListExperiments'], resources: ['*'] }),
        // Built-in evaluators are named in your own account and Region.
        new iam.PolicyStatement({
          sid: 'ScoreWithTheRulesEvaluators',
          actions: ['bedrock-agentcore:GetEvaluator', 'bedrock-agentcore:Evaluate'],
          resources: ['Builtin.Correctness', 'Builtin.GoalSuccessRate', 'Builtin.Helpfulness'].map(evaluator),
        }),
        new iam.PolicyStatement({
          sid: 'LoadTheDataset',
          actions: ['bedrock-agentcore:GetDataset'],
          resources: [`arn:${partition}:bedrock-agentcore:${region}:${account}:dataset/${settings.datasetId}`],
        }),
        new iam.PolicyStatement({
          sid: 'CollectTheAgentsSpans',
          actions: ['logs:StartQuery', 'logs:GetQueryResults'],
          resources: [
            `arn:${partition}:logs:${region}:${account}:log-group:aws/spans`,
            `arn:${partition}:logs:${region}:${account}:log-group:aws/spans:*`,
          ],
        }),
      ],
    });

    new CfnOutput(this, 'ExperimentId', { value: experiment.attrExperimentId });
    new CfnOutput(this, 'ExperimentArn', { value: experiment.attrArn });
    new CfnOutput(this, 'ExecutionRoleArn', { value: role.roleArn });
    new CfnOutput(this, 'ResultsLogGroupName', { value: results.logGroupName });
    new CfnOutput(this, 'GateCallerPolicyArn', { value: caller.managedPolicyArn });
  }
}
