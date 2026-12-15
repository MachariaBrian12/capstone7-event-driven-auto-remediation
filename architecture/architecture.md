# Capstone 7 — Architecture

Detect unrestricted SSH ingress, record security events, and automatically remediate non-compliant security groups.

## AWS services
- AWS Config
- Amazon EventBridge
- Amazon SQS and dead-letter queue
- Amazon Kinesis Data Streams
- AWS Lambda
- AWS Step Functions
- AWS Systems Manager Automation
- Amazon SNS
- Amazon CloudWatch and AWS X-Ray

## Validation
- Config detected the test security group as NON_COMPLIANT.
- Lambda identified the public SSH violation.
- SSM successfully removed public SSH ingress.
- Corrected Step Functions execution succeeded.
- SQS received audit messages.
- Kinesis stream is ACTIVE; record contents remain unverified.
- CloudWatch dashboard and two alarms were created.
- SNS publish succeeded; email subscription is not configured.
- A fresh EventBridge-triggered execution using the corrected workflow remains unverified.
