# Capstone 7 — Operations Runbook

## Environment
- AWS profile: capstone7
- Region: us-east-1
- Test VPC: vpc-01dcdfdd5cff360d9
- Test security group: sg-03e3175101b790d41

## Inspect security group
```bash
aws ec2 describe-security-groups --group-ids sg-03e3175101b790d41 --profile capstone7 --region us-east-1
```

## Inspect Config compliance
```bash
aws configservice get-compliance-details-by-config-rule --config-rule-name restricted-ssh --profile capstone7 --region us-east-1
```

## Inspect Step Functions
```bash
aws stepfunctions list-executions --state-machine-arn arn:aws:states:us-east-1:325657596892:stateMachine:Capstone7AutoRemediation --max-results 10 --profile capstone7 --region us-east-1
```

## Inspect SSM Automation
```bash
aws ssm describe-automation-executions --filters Key=DocumentNamePrefix,Values=Capstone7-Remediate-SSH --max-results 10 --profile capstone7 --region us-east-1
```

## Monitoring
CloudWatch dashboard: Capstone7-Auto-Remediation
Alarms: Capstone7-Lambda-Evaluator-Errors and Capstone7-StepFunctions-Failures
Lambda logs: /aws/lambda/Capstone7Evaluator

## Safety
Only use the dedicated disposable security group for testing. Verify the resource before remediation. Confirm that only public IPv4 SSH ingress is removed and other ingress sources are preserved. Never test against production resources.
