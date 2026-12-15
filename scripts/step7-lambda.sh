#!/bin/bash
set -euo pipefail

export AWS_PROFILE=capstone7
export AWS_REGION=us-east-1

FUNCTION_NAME="Capstone7Evaluator"
ROLE_ARN="arn:aws:iam::325657596892:role/Capstone7LambdaRole"
LOG_GROUP="/aws/lambda/${FUNCTION_NAME}"

mkdir -p logs

python3 -m py_compile lambda/evaluator/app.py

aws logs create-log-group \
    --log-group-name "$LOG_GROUP" \
    --region "$AWS_REGION" 2>/dev/null || true

aws logs put-retention-policy \
    --log-group-name "$LOG_GROUP" \
    --retention-in-days 30 \
    --region "$AWS_REGION"

rm -f lambda/evaluator/function.zip

cd lambda/evaluator
zip -q function.zip app.py
cd ../..

if aws lambda get-function \
    --function-name "$FUNCTION_NAME" \
    --region "$AWS_REGION" >/dev/null 2>&1; then

    aws lambda update-function-code \
        --function-name "$FUNCTION_NAME" \
        --zip-file fileb://lambda/evaluator/function.zip \
        --region "$AWS_REGION"

    aws lambda wait function-updated \
        --function-name "$FUNCTION_NAME" \
        --region "$AWS_REGION"

    aws lambda update-function-configuration \
        --function-name "$FUNCTION_NAME" \
        --role "$ROLE_ARN" \
        --runtime python3.12 \
        --handler app.lambda_handler \
        --timeout 30 \
        --memory-size 256 \
        --tracing-config Mode=Active \
        --environment '{"Variables":{"CONFIG_RULE_NAME":"restricted-ssh"}}' \
        --region "$AWS_REGION"

else

    aws lambda create-function \
        --function-name "$FUNCTION_NAME" \
        --runtime python3.12 \
        --role "$ROLE_ARN" \
        --handler app.lambda_handler \
        --zip-file fileb://lambda/evaluator/function.zip \
        --timeout 30 \
        --memory-size 256 \
        --tracing-config Mode=Active \
        --environment '{"Variables":{"CONFIG_RULE_NAME":"restricted-ssh"}}' \
        --region "$AWS_REGION"

fi

aws lambda wait function-active-v2 \
    --function-name "$FUNCTION_NAME" \
    --region "$AWS_REGION"

echo "LAMBDA EVALUATOR DEPLOYMENT COMPLETED"
