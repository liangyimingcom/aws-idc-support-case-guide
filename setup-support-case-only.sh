#!/bin/bash
# =============================================================
# IAM Identity Center - SupportCaseOnly 权限一键配置脚本
# =============================================================
#
# 本脚本创建一个 Permission Set，授予用户仅管理
# AWS Support Case 的最小权限。
#
# 前提条件:
#   - 已配置管理员权限的 AWS CLI v2
#   - 已安装 jq
#   - 账户已启用 IAM Identity Center
#
# 使用方法:
#   1. 修改下方配置变量为您的实际环境值
#   2. chmod +x setup-support-case-only.sh
#   3. ./setup-support-case-only.sh
# =============================================================

set -euo pipefail

# =============================================================
# 配置区 - 请修改为您的实际环境值
# =============================================================
INSTANCE_ARN="arn:aws:sso:::instance/ssoins-XXXXXXXXXXXXXXXX"
ACCOUNT_ID="123456789012"
PRINCIPAL_ID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"  # 用户 ID 或 Group ID
PRINCIPAL_TYPE="USER"  # USER 或 GROUP
PROFILE="your-profile"
REGION="us-east-1"
POLICY_FILE="support-case-policy-basic.json"  # 或 support-case-policy-full.json
# =============================================================

echo "============================================="
echo "  IAM Identity Center - SupportCaseOnly 配置"
echo "============================================="
echo ""
echo "当前配置:"
echo "  实例 ARN:      $INSTANCE_ARN"
echo "  账户 ID:       $ACCOUNT_ID"
echo "  主体 ID:       $PRINCIPAL_ID"
echo "  主体类型:      $PRINCIPAL_TYPE"
echo "  区域:          $REGION"
echo "  策略文件:      $POLICY_FILE"
echo ""

# 检查策略文件是否存在
if [ ! -f "$POLICY_FILE" ]; then
    echo "错误: 策略文件 '$POLICY_FILE' 不存在!"
    exit 1
fi

read -p "是否继续? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "已取消。"
    exit 0
fi

# 步骤 1: 创建 Permission Set
echo ""
echo "[1/4] 正在创建 Permission Set..."
RESULT=$(aws sso-admin create-permission-set \
    --instance-arn "$INSTANCE_ARN" \
    --name "SupportCaseOnly" \
    --description "仅允许提交和管理 AWS Support Case 的最小权限" \
    --session-duration "PT8H" \
    --profile "$PROFILE" \
    --region "$REGION" \
    --output json)

PS_ARN=$(echo "$RESULT" | jq -r '.PermissionSet.PermissionSetArn')
echo "  Permission Set ARN: $PS_ARN"

# 步骤 2: 附加 Inline Policy
echo ""
echo "[2/4] 正在附加 Inline Policy (来源: $POLICY_FILE)..."
aws sso-admin put-inline-policy-to-permission-set \
    --instance-arn "$INSTANCE_ARN" \
    --permission-set-arn "$PS_ARN" \
    --inline-policy "file://$POLICY_FILE" \
    --profile "$PROFILE" \
    --region "$REGION"
echo "  完成。"

# 步骤 3: 创建账户分配
echo ""
echo "[3/4] 正在创建账户分配..."
aws sso-admin create-account-assignment \
    --instance-arn "$INSTANCE_ARN" \
    --target-id "$ACCOUNT_ID" \
    --target-type AWS_ACCOUNT \
    --permission-set-arn "$PS_ARN" \
    --principal-type "$PRINCIPAL_TYPE" \
    --principal-id "$PRINCIPAL_ID" \
    --profile "$PROFILE" \
    --region "$REGION"
echo "  完成。"

# 步骤 4: 预配置 Permission Set
echo ""
echo "[4/4] 正在预配置 Permission Set..."
aws sso-admin provision-permission-set \
    --instance-arn "$INSTANCE_ARN" \
    --permission-set-arn "$PS_ARN" \
    --target-type AWS_ACCOUNT \
    --target-id "$ACCOUNT_ID" \
    --profile "$PROFILE" \
    --region "$REGION"
echo "  完成。"

echo ""
echo "============================================="
echo "  配置完成!"
echo "============================================="
echo ""
echo "Permission Set ARN: $PS_ARN"
echo ""
echo "后续步骤:"
echo "  1. 用户现在可以通过 SSO Portal 登录"
echo "  2. 选择目标账户和 'SupportCaseOnly' 角色"
echo "  3. 进入 Support Center 创建和管理工单"
echo ""
