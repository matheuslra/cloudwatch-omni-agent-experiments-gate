import { App } from 'aws-cdk-lib';
import { ExperimentsGateStack } from '../lib/stack.js';

const app = new App();
// Same names and defaults as the CloudFormation parameters. Override with -c key=value.
const setting = (key: string, fallback: string): string => app.node.tryGetContext(key) ?? fallback;

new ExperimentsGateStack(app, 'ExperimentsGate', {
  experimentName: setting('experimentName', 'support-agent-release-gate'),
  serviceName: setting('serviceName', 'support-agent'),
  environmentName: setting('environmentName', 'beta'),
  agentBaseUrl: setting('agentBaseUrl', 'https://agent.example.com'),
  datasetId: setting('datasetId', 'ds-example'),
}, { stackName: 'sample-omni-experiments-gate' });
