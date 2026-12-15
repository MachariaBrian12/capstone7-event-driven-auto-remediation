#!/bin/bash
set -euo pipefail

export AWS_PROFILE=capstone7
export AWS_REGION=us-east-1

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

mkdir -p infrastructure/iam

python3 - "$ACCOUNT_ID" <<'PYTHON'
import json
import sys
from pathlib import Path

account = sys.argv[1]
region = "us-east-1"
base = Path("infrastructure/iam")

trusts = {
    "lambda-trust.json": {
        "Version": "2012-10-17",
        "Statement": [{
            "Effect": "Allow",
            "Principal": {"Service": "lambda.amazonaws.com"},
            "Action": "sts:AssumeRole"
        }]
    },
    "stepfunctions-trust.json": {
        "Version": "2012-10-17",
        "Statement": [{
            "Effect": "Allow",
            "Principal": {"Service": "states.amazonaws.com"},
            "Action": "sts:AssumeRole"
        }]
    },
    "ssm-trust.json": {
        "Version": "2012-10-17",
        "Statement": [{
            "Effect": "Allow",
            "Principal": {"Service": "ssm.amazonaws.com"},
            "Action": "sts:AssumeRole"
        }]
    },
    "eventbridge-trust.json": {
        "Version": "2012-10-17",
        "Statement": [{
            "Effect": "Allow",
            "Principal": {"Service": "events.amazonaws.com"},
            "Action": "sts:AssumeRole"
        }]
    }
}

for name, document in trusts.items():
    (base / name).write_text(json.dumps(document, indent=2))

policies = {
    "lambda-policy.json": {
        "Version": "2012-10-17",
        "Statement": [
            {
                "Effect": "Allow",
                "Action": [
                    "logs:CreateLogGroup",
                    "logs:CreateLogStream",
                    "logs:PutLogEvents"
                ],
                "Resource": f"arn:aws:logs:{region}:{account}:*"
            },
            {
                "Effect": "Allow",
                "Action": [
                    "xray:PutTraceSegments",
                    "xray:PutTelemetryRecords"
                ],
                "Resource": "*"
            },
            {
                "Effect": "Allow",
                "Action": [
                    "ec2:DescribeSecurityGroups",
                    "ec2:DescribeSecurityGroupRules"
                ],
                "Resource": "*"
            }
        ]
    },
    "stepfunctions-policy.json": {
        "Version": "2012-10-17",
        "Statement": [
            {
                "Effect": "Allow",
                "Action": ["lambda:InvokeFunction"],
                "Resource": f"arn:aws:lambda:{region}:{account}:function:Capstone7Evaluator"
            },
            {
                "Effect": "Allow",
                "Action": [
                    "ssm:StartAutomationExecution",
                    "ssm:GetAutomationExecution",
                    "ssm:DescribeAutomationExecutions"
                ],
                "Resource": "*"
            },
            {
                "Effect": "Allow",
                "Action": ["iam:PassRole"],
                "Resource": f"arn:aws:iam::{account}:role/Capstone7SSMAutomationRole",
                "Condition": {
                    "StringEquals": {
                        "iam:PassedToService": "ssm.amazonaws.com"
                    }
                }
            }
        ]
    },
    "ssm-automation-policy.json": {
        "Version": "2012-10-17",
        "Statement": [{
            "Effect": "Allow",
            "Action": [
                "ec2:DescribeSecurityGroups",
                "ec2:DescribeSecurityGroupRules",
                "ec2:RevokeSecurityGroupIngress"
            ],
            "Resource": "*"
        }]
    },
    "eventbridge-policy.json": {
        "Version": "2012-10-17",
        "Statement": [{
            "Effect": "Allow",
            "Action": ["states:StartExecution"],
            "Resource": f"arn:aws:states:{region}:{account}:stateMachine:Capstone7AutoRemediation"
        }]
    }
}

for name, document in policies.items():
    (base / name).write_text(json.dumps(document, indent=2))

print("IAM trust and permission policies generated.")
PYTHON

ensure_role() {
    local role_name="$1"
    local trust_file="$2"

    if aws iam get-role --role-name "$role_name" >/dev/null 2>&1; then
        echo "Role already exists: $role_name"
    else
        aws iam create-role \
            --role-name "$role_name" \
            --assume-role-policy-document "file://infrastructure/iam/$trust_file" \
            --description "Capstone 7 event-driven remediation role"
        echo "Created role: $role_name"
    fi
}

ensure_role Capstone7LambdaRole lambda-trust.json
ensure_role Capstone7StepFunctionsRole stepfunctions-trust.json
ensure_role Capstone7SSMAutomationRole ssm-trust.json
ensure_role Capstone7EventBridgeRole eventbridge-trust.json

aws iam put-role-policy \
    --role-name Capstone7LambdaRole \
    --policy-name Capstone7LambdaPolicy \
    --policy-document file://infrastructure/iam/lambda-policy.json

aws iam put-role-policy \
    --role-name Capstone7StepFunctionsRole \
    --policy-name Capstone7StepFunctionsPolicy \
    --policy-document file://infrastructure/iam/stepfunctions-policy.json

aws iam put-role-policy \
    --role-name Capstone7SSMAutomationRole \
    --policy-name Capstone7SSMAutomationPolicy \
    --policy-document file://infrastructure/iam/ssm-automation-policy.json

aws iam put-role-policy \
    --role-name Capstone7EventBridgeRole \
    --policy-name Capstone7EventBridgePolicy \
    --policy-document file://infrastructure/iam/eventbridge-policy.json

aws iam attach-role-policy \
    --role-name Capstone7LambdaRole \
    --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole

aws iam attach-role-policy \
    --role-name Capstone7LambdaRole \
    --policy-arn arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess

if ! aws iam get-role --role-name AWSServiceRoleForConfig >/dev/null 2>&1; then
    aws iam create-service-linked-role \
        --aws-service-name config.amazonaws.com
fi

echo "CAPSTONE 7 IAM FOUNDATION CREATED"
echo "AWS ACCOUNT: $ACCOUNT_ID"
