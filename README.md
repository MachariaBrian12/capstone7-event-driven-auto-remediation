# Capstone 7: Event-Driven Auto-Remediation and Observability on AWS

## Project Goal
Build an event-driven AWS solution that detects security violations,
routes events to multiple services, automatically remediates resources,
and provides observability.

## AWS Environment
- Account: 325657596892
- Profile: capstone7
- Region: us-east-1

## AWS Services
- AWS Config
- Amazon EventBridge
- Amazon SQS
- Amazon Kinesis
- AWS Lambda
- AWS Step Functions
- AWS Systems Manager
- Amazon CloudWatch
- AWS X-Ray
- Amazon SNS

## Security Scenario
Detect security groups allowing unrestricted SSH access on TCP port 22
from 0.0.0.0/0 and automatically remediate the violation.

## Architecture
AWS Config -> EventBridge -> SQS + Kinesis + Step Functions
Step Functions -> Lambda -> Systems Manager Automation
CloudWatch + X-Ray + SNS provide observability.
