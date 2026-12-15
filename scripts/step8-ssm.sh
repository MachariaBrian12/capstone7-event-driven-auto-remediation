#!/bin/bash
set -euo pipefail

export AWS_PROFILE=capstone7
export AWS_REGION=us-east-1

DOCUMENT_NAME="Capstone7-Remediate-SSH"

if aws ssm describe-document \
    --name "$DOCUMENT_NAME" \
    --region "$AWS_REGION" >/dev/null 2>&1; then

    aws ssm update-document \
        --name "$DOCUMENT_NAME" \
        --document-version '$LATEST' \
        --content file://infrastructure/ssm/remediate-public-ssh.json \
        --document-format JSON \
        --region "$AWS_REGION"

    aws ssm wait document-version-active \
        --name "$DOCUMENT_NAME" \
        --document-version '$LATEST' \
        --region "$AWS_REGION"

else

    aws ssm create-document \
        --name "$DOCUMENT_NAME" \
        --document-type Automation \
        --document-format JSON \
        --content file://infrastructure/ssm/remediate-public-ssh.json \
        --region "$AWS_REGION"

    aws ssm wait document-active \
        --name "$DOCUMENT_NAME" \
        --region "$AWS_REGION"

fi

echo "SSM AUTOMATION DOCUMENT DEPLOYED"
aws ssm describe-document \
    --name "$DOCUMENT_NAME" \
    --region "$AWS_REGION" \
    --query 'Document.{Name:Name,Status:Status,Type:DocumentType,Version:LatestVersion}'
