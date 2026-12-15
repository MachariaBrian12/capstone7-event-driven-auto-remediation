import json
import logging
import os

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(logging.INFO)

ec2 = boto3.client("ec2")
EXPECTED_RULE = os.environ.get("CONFIG_RULE_NAME", "restricted-ssh")


def response(status, **kwargs):
    return {"status": status, **kwargs}


def lambda_handler(event, context):
    logger.info("Received event: %s", json.dumps(event, default=str))

    detail = event.get("detail", {})
    rule_name = detail.get("configRuleName")
    evaluation = detail.get("newEvaluationResult") or {}

    compliance = (
        evaluation.get("complianceType")
        or detail.get("complianceType")
    )

    resource_id = (
        detail.get("resourceId")
        or evaluation.get("evaluationResultIdentifier", {})
            .get("evaluationResultQualifier", {})
            .get("resourceId")
    )

    resource_type = detail.get("resourceType")

    if rule_name != EXPECTED_RULE:
        logger.info("Ignoring event for rule: %s", rule_name)
        return response("IGNORED", reason="Different Config rule")

    if compliance != "NON_COMPLIANT":
        logger.info("Ignoring compliance status: %s", compliance)
        return response("IGNORED", reason="Resource is not non-compliant")

    if resource_type and resource_type != "AWS::EC2::SecurityGroup":
        return response("IGNORED", reason="Resource is not a security group")

    if not resource_id or not resource_id.startswith("sg-"):
        logger.warning("Missing or invalid security group ID")
        return response("IGNORED", reason="Missing security group ID")

    try:
        result = ec2.describe_security_groups(GroupIds=[resource_id])
        groups = result.get("SecurityGroups", [])

        if not groups:
            return response(
                "NOT_FOUND",
                securityGroupId=resource_id
            )

        group = groups[0]
        offending = []

        for permission in group.get("IpPermissions", []):
            protocol = str(permission.get("IpProtocol", ""))

            if protocol not in ("tcp", "-1"):
                continue

            if protocol == "-1":
                covers_ssh = True
            else:
                start = permission.get("FromPort", -1)
                end = permission.get("ToPort", -1)
                covers_ssh = start <= 22 <= end

            if not covers_ssh:
                continue

            public_ipv4_ranges = [
                item for item in permission.get("IpRanges", [])
                if item.get("CidrIp") == "0.0.0.0/0"
            ]

            if public_ipv4_ranges:
                offending.append({
                    "ipPermission": permission,
                    "publicIpv4Ranges": public_ipv4_ranges
                })

        if not offending:
            logger.info(
                "No unrestricted IPv4 SSH ingress found for %s",
                resource_id
            )
            return response(
                "NO_VIOLATION_FOUND",
                securityGroupId=resource_id,
                groupName=group.get("GroupName")
            )

        logger.warning(
            "Unrestricted SSH detected in security group %s",
            resource_id
        )

        return response(
            "REMEDIATION_REQUIRED",
            securityGroupId=resource_id,
            groupName=group.get("GroupName"),
            vpcId=group.get("VpcId"),
            offendingPermissions=offending
        )

    except ClientError:
        logger.exception(
            "AWS API error while inspecting security group %s",
            resource_id
        )
        raise
