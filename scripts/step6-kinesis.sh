#!/bin/bash
set -euo pipefail

export AWS_PROFILE=capstone7
export AWS_REGION=us-east-1

STREAM_NAME="capstone7-security-events"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
STREAM_ARN="arn:aws:kinesis:${AWS_REGION}:${ACCOUNT_ID}:stream/${STREAM_NAME}"

if ! aws kinesis describe-stream-summary \
    --stream-name "$STREAM_NAME" \
    --region "$AWS_REGION" >/dev/null 2>&1; then
    aws kinesis create-stream \
        --stream-name "$STREAM_NAME" \
        --stream-mode-details StreamMode=ON_DEMAND \
        --region "$AWS_REGION"
fi

aws kinesis wait stream-exists \
    --stream-name "$STREAM_NAME" \
    --region "$AWS_REGION"

aws kinesis increase-stream-retention-period \
    --stream-name "$STREAM_NAME" \
    --retention-period-hours 48 \
    --region "$AWS_REGION"

python3 - "$STREAM_ARN" <<'PYTHON'
import json
import sys
from pathlib import Path

stream_arn = sys.argv[1]
policy_path = Path("infrastructure/iam/eventbridge-policy.json")

policy = json.loads(policy_path.read_text())

statement = {
    "Sid": "AllowKinesisEventDelivery",
    "Effect": "Allow",
    "Action": [
        "kinesis:PutRecord",
        "kinesis:PutRecords",
        "kinesis:DescribeStream",
        "kinesis:DescribeStreamSummary"
    ],
    "Resource": stream_arn
}

statements = policy.setdefault("Statement", [])

if isinstance(statements, dict):
    statements = [statements]
    policy["Statement"] = statements

statements[:] = [
    item for item in statements
    if item.get("Sid") != "AllowKinesisEventDelivery"
]
statements.append(statement)

policy_path.write_text(json.dumps(policy, indent=2))
PYTHON

aws iam put-role-policy \
    --role-name Capstone7EventBridgeRole \
    --policy-name Capstone7EventBridgePolicy \
    --policy-document file://infrastructure/iam/eventbridge-policy.json

echo "KINESIS DEPLOYMENT COMPLETED"
echo "STREAM: $STREAM_NAME"
echo "STREAM ARN: $STREAM_ARN"
