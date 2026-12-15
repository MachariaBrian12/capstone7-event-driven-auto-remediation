#!/bin/bash
set -euo pipefail

export AWS_PROFILE=capstone7
export AWS_REGION=us-east-1

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET="capstone7-config-${ACCOUNT_ID}-${AWS_REGION}"

if ! aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
    aws s3api create-bucket \
        --bucket "$BUCKET" \
        --region "$AWS_REGION"
fi

aws s3api put-public-access-block \
    --bucket "$BUCKET" \
    --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

aws s3api put-bucket-encryption \
    --bucket "$BUCKET" \
    --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-bucket-policy \
    --bucket "$BUCKET" \
    --policy file://infrastructure/config/bucket-policy.json

aws configservice put-configuration-recorder \
    --configuration-recorder file://infrastructure/config/configuration-recorder.json \
    --region "$AWS_REGION"

aws configservice put-delivery-channel \
    --delivery-channel file://infrastructure/config/delivery-channel.json \
    --region "$AWS_REGION"

aws configservice put-config-rule \
    --config-rule file://infrastructure/config/restricted-ssh-rule.json \
    --region "$AWS_REGION"

aws configservice start-configuration-recorder \
    --configuration-recorder-name default \
    --region "$AWS_REGION"

echo "AWS CONFIG DEPLOYMENT COMMANDS COMPLETED"
echo "BUCKET: $BUCKET"
