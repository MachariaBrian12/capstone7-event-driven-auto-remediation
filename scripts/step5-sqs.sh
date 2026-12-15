#!/bin/bash
set -euo pipefail

export AWS_PROFILE=capstone7
export AWS_REGION=us-east-1

DLQ_NAME="capstone7-audit-dlq"
QUEUE_NAME="capstone7-audit-queue"
RULE_ARN="arn:aws:events:us-east-1:325657596892:rule/capstone7-config-noncompliance"

DLQ_URL=$(aws sqs create-queue \
    --queue-name "$DLQ_NAME" \
    --attributes '{"MessageRetentionPeriod":"1209600"}' \
    --query QueueUrl \
    --output text)

DLQ_ARN=$(aws sqs get-queue-attributes \
    --queue-url "$DLQ_URL" \
    --attribute-names QueueArn \
    --query Attributes.QueueArn \
    --output text)

python3 - "$DLQ_ARN" <<'PYTHON'
import json
import sys
from pathlib import Path

dlq_arn = sys.argv[1]

attributes = {
    "VisibilityTimeout": "60",
    "MessageRetentionPeriod": "345600",
    "ReceiveMessageWaitTimeSeconds": "20",
    "RedrivePolicy": json.dumps({
        "deadLetterTargetArn": dlq_arn,
        "maxReceiveCount": "5"
    })
}

Path("infrastructure/sqs/audit-queue-attributes.json").write_text(
    json.dumps(attributes, indent=2)
)
PYTHON

QUEUE_URL=$(aws sqs create-queue \
    --queue-name "$QUEUE_NAME" \
    --attributes file://infrastructure/sqs/audit-queue-attributes.json \
    --query QueueUrl \
    --output text)

QUEUE_ARN=$(aws sqs get-queue-attributes \
    --queue-url "$QUEUE_URL" \
    --attribute-names QueueArn \
    --query Attributes.QueueArn \
    --output text)

python3 - "$QUEUE_ARN" "$RULE_ARN" <<'PYTHON'
import json
import sys
from pathlib import Path

queue_arn, rule_arn = sys.argv[1], sys.argv[2]

policy = {
    "Version": "2012-10-17",
    "Statement": [{
        "Sid": "AllowEventBridgeToSendEvents",
        "Effect": "Allow",
        "Principal": {"Service": "events.amazonaws.com"},
        "Action": "sqs:SendMessage",
        "Resource": queue_arn,
        "Condition": {
            "ArnEquals": {
                "aws:SourceArn": rule_arn
            }
        }
    }]
}

Path("infrastructure/sqs/audit-queue-policy.json").write_text(
    json.dumps({"Policy": json.dumps(policy)}, indent=2)
)
PYTHON

aws sqs set-queue-attributes \
    --queue-url "$QUEUE_URL" \
    --attributes file://infrastructure/sqs/audit-queue-policy.json

echo "SQS DEPLOYMENT COMPLETED"
echo "DLQ URL: $DLQ_URL"
echo "DLQ ARN: $DLQ_ARN"
echo "AUDIT QUEUE URL: $QUEUE_URL"
echo "AUDIT QUEUE ARN: $QUEUE_ARN"
