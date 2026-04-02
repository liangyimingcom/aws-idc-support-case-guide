# IAM Identity Center Support Case 权限配置方案

> 文档创建时间: 2026-02-01  
> Region: us-east-1  
> 本文档为脱敏后的教学版本，所有账户信息均为示例值，请替换为您自己的环境信息。

## 1. 需求分析

### 1.1 业务目标
- 目标用户: `user-a@example.com`
- 需求: 用户登录 IAM Identity Center 后，仅能提交属于自己的 Support Case
- 限制: 不应拥有其他 AWS 服务的 Console 权限

### 1.2 环境信息 (示例值，请替换)

| 配置项 | 示例值 | 说明 |
|--------|--------|------|
| SSO Instance ARN | `arn:aws:sso:::instance/ssoins-1234567890abcdef` | 在 IAM Identity Center 设置页面获取 |
| Identity Store ID | `d-1234567890` | 同上 |
| Owner Account ID | `123456789012` | 您的 AWS 账户 ID |
| SSO Portal URL | `https://your-sso-portal.awsapps.com/start` | 您的 SSO 登录入口 |
| 目标用户 User ID | `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx` | 在 Identity Center 用户列表获取 |

### 1.3 现有 Permission Sets (示例)

| 名称 | ARN | 描述 |
|------|-----|------|
| AdministratorAccess | ps-0000000000000001 | 管理员权限 |
| SystemAdministrator | ps-0000000000000002 | 系统管理员权限 |

## 2. 架构设计

### 2.1 整体流程图

```mermaid
flowchart TB
    subgraph "用户登录流程"
        A[用户访问 SSO Portal] --> B[IAM Identity Center 认证]
        B --> C[选择 AWS Account]
        C --> D[选择 Permission Set]
        D --> E[获取临时凭证]
        E --> F[访问 AWS Console]
    end
    
    subgraph "权限控制"
        F --> G{Support Case 操作?}
        G -->|是| H[允许: 创建/查看/更新自己的Case]
        G -->|否| I[拒绝: 其他所有AWS服务]
    end
    
    style H fill:#90EE90
    style I fill:#FFB6C1
```

### 2.2 权限配置架构

```mermaid
flowchart LR
    subgraph "IAM Identity Center"
        U[User: user-a@example.com]
        PS[Permission Set: SupportCaseOnly]
        ACC[AWS Account: 123456789012]
    end
    
    subgraph "Permission Set 组成"
        IP[Inline Policy: Support Case 权限]
        PB[Permission Boundary: 可选]
    end
    
    U --> PS
    PS --> ACC
    PS --> IP
    
    style PS fill:#87CEEB
    style IP fill:#98FB98
```

## 3. 权限策略设计

### 3.1 Support Case 最小权限策略

```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "AllowSupportCaseOperations",
            "Effect": "Allow",
            "Action": [
                "support:CreateCase",
                "support:DescribeCases",
                "support:DescribeCommunications",
                "support:AddCommunicationToCase",
                "support:AddAttachmentsToSet",
                "support:DescribeAttachment",
                "support:DescribeSeverityLevels",
                "support:DescribeServices"
            ],
            "Resource": "*"
        },
        {
            "Sid": "DenyResolveCase",
            "Effect": "Deny",
            "Action": [
                "support:ResolveCase"
            ],
            "Resource": "*"
        }
    ]
}
```

### 3.2 权限说明

```mermaid
mindmap
  root((Support Case 权限))
    允许的操作
      CreateCase - 创建工单
      DescribeCases - 查看工单列表
      DescribeCommunications - 查看沟通记录
      AddCommunicationToCase - 添加回复
      AddAttachmentsToSet - 上传附件
      DescribeAttachment - 查看附件
      DescribeSeverityLevels - 查看严重级别
      DescribeServices - 查看服务列表
    拒绝的操作
      ResolveCase - 关闭工单
      其他所有AWS服务
```

### 3.3 重要说明

> **关于 "仅能查看自己的 Case" 的限制**
> 
> AWS Support API **不支持**基于资源的策略或条件键来限制用户只能查看自己创建的 Case。
> `support:*` 操作的 Resource 只能是 `*`。
> 
> **实际行为**: 用户可以看到该 AWS 账户下的所有 Support Cases，但这是 AWS Support 服务的设计限制。

## 4. 配置步骤

### 4.1 方式一: AWS CLI 命令行配置

> **注意**: 以下命令中的 `<YOUR_INSTANCE_ARN>`、`<YOUR_ACCOUNT_ID>` 等占位符需要替换为您的实际值。

#### Step 1: 创建 Permission Set

```bash
# 创建 Permission Set
aws sso-admin create-permission-set \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --name "SupportCaseOnly" \
    --description "仅允许提交和管理Support Case的最小权限" \
    --session-duration "PT8H" \
    --profile <YOUR_PROFILE> \
    --region us-east-1
```

#### Step 2: 附加 Inline Policy

```bash
# 创建策略文件
cat > /tmp/support-case-policy.json << 'EOF'
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "AllowSupportCaseOperations",
            "Effect": "Allow",
            "Action": [
                "support:CreateCase",
                "support:DescribeCases",
                "support:DescribeCommunications",
                "support:AddCommunicationToCase",
                "support:AddAttachmentsToSet",
                "support:DescribeAttachment",
                "support:DescribeSeverityLevels",
                "support:DescribeServices"
            ],
            "Resource": "*"
        }
    ]
}
EOF

# 附加 Inline Policy (需要替换 <PERMISSION_SET_ARN>)
aws sso-admin put-inline-policy-to-permission-set \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --permission-set-arn "<PERMISSION_SET_ARN>" \
    --inline-policy file:///tmp/support-case-policy.json \
    --profile <YOUR_PROFILE> \
    --region us-east-1
```

#### Step 3: 将 Permission Set 分配给用户

```bash
# 分配给用户 (需要替换相应 ARN 和 ID)
aws sso-admin create-account-assignment \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --target-id "<YOUR_ACCOUNT_ID>" \
    --target-type AWS_ACCOUNT \
    --permission-set-arn "<PERMISSION_SET_ARN>" \
    --principal-type USER \
    --principal-id "<TARGET_USER_ID>" \
    --profile <YOUR_PROFILE> \
    --region us-east-1
```

#### Step 4: 预配置更改

```bash
# 预配置 Permission Set 到账户
aws sso-admin provision-permission-set \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --permission-set-arn "<PERMISSION_SET_ARN>" \
    --target-type AWS_ACCOUNT \
    --target-id "<YOUR_ACCOUNT_ID>" \
    --profile <YOUR_PROFILE> \
    --region us-east-1
```

### 4.2 方式二: AWS Console 配置

#### Step 1: 创建 Permission Set

1. 登录 AWS Console -> IAM Identity Center
2. 左侧菜单选择 **Permission sets**
3. 点击 **Create permission set**
4. 选择 **Custom permission set**
5. 配置:
   - Name: `SupportCaseOnly`
   - Description: `仅允许提交和管理Support Case的最小权限`
   - Session duration: `8 hours`

#### Step 2: 添加 Inline Policy

1. 在创建向导中选择 **Inline policy**
2. 粘贴以下策略:

```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "AllowSupportCaseOperations",
            "Effect": "Allow",
            "Action": [
                "support:CreateCase",
                "support:DescribeCases",
                "support:DescribeCommunications",
                "support:AddCommunicationToCase",
                "support:AddAttachmentsToSet",
                "support:DescribeAttachment",
                "support:DescribeSeverityLevels",
                "support:DescribeServices"
            ],
            "Resource": "*"
        }
    ]
}
```

3. 点击 **Next** -> **Create**

#### Step 3: 分配给用户

1. 左侧菜单选择 **AWS accounts**
2. 选择目标账户
3. 点击 **Assign users or groups**
4. 选择目标用户
5. 选择 Permission set `SupportCaseOnly`
6. 点击 **Submit**

### 4.3 配置流程图

```mermaid
sequenceDiagram
    participant Admin as 管理员
    participant SSO as IAM Identity Center
    participant PS as Permission Set
    participant User as 目标用户
    
    Admin->>SSO: 1. 创建 Permission Set
    SSO->>PS: 创建 "SupportCaseOnly"
    Admin->>PS: 2. 附加 Inline Policy
    PS-->>PS: 配置 Support Case 权限
    Admin->>SSO: 3. 创建账户分配
    SSO->>User: 关联用户与 Permission Set
    Admin->>SSO: 4. 预配置更改
    SSO-->>User: 权限生效
```

## 5. 验证测试

### 5.1 验证步骤

```bash
# 1. 验证 Permission Set 创建成功
aws sso-admin list-permission-sets \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --profile <YOUR_PROFILE> \
    --region us-east-1

# 2. 验证 Inline Policy
aws sso-admin get-inline-policy-for-permission-set \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --permission-set-arn "<PERMISSION_SET_ARN>" \
    --profile <YOUR_PROFILE> \
    --region us-east-1

# 3. 验证账户分配
aws sso-admin list-account-assignments \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --account-id "<YOUR_ACCOUNT_ID>" \
    --permission-set-arn "<PERMISSION_SET_ARN>" \
    --profile <YOUR_PROFILE> \
    --region us-east-1
```

### 5.2 用户测试

1. 用户访问: `https://<your-sso-portal>.awsapps.com/start`
2. 使用目标用户凭证登录
3. 选择账户和 `SupportCaseOnly` 角色
4. 验证:
   - 可以访问 Support Center
   - 可以创建新 Case
   - 可以查看和回复 Case
   - 无法访问其他 AWS 服务 (如 EC2, S3 等)

## 6. 注意事项

### 6.1 AWS Support 计划要求

```mermaid
flowchart TD
    A[AWS Support 计划] --> B{计划类型}
    B -->|Basic| C[无法创建技术支持Case]
    B -->|Developer| D[可创建技术支持Case]
    B -->|Business| E[可创建技术支持Case]
    B -->|Enterprise| F[可创建技术支持Case]
    
    C --> G[仅能创建账单/账户相关Case]
    
    style C fill:#FFB6C1
    style D fill:#90EE90
    style E fill:#90EE90
    style F fill:#90EE90
```

> **重要**: 如果账户是 Basic Support 计划，用户只能创建账单和账户相关的 Case，无法创建技术支持 Case。

### 6.2 权限边界

| 可以做 | 不可以做 |
|--------|----------|
| 创建 Support Case | 访问 EC2 |
| 查看 Case 列表 | 访问 S3 |
| 回复 Case | 访问 RDS |
| 上传附件 | 访问任何其他 AWS 服务 |
| 查看服务列表 | 关闭 Case (可选限制) |

## 7. 完整 CLI 脚本

```bash
#!/bin/bash
# =============================================================
# IAM Identity Center - SupportCaseOnly 权限一键配置脚本
# =============================================================
# 使用前请修改以下变量为您的实际环境值

INSTANCE_ARN="arn:aws:sso:::instance/ssoins-XXXXXXXXXXXXXXXX"
ACCOUNT_ID="123456789012"
USER_ID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
PROFILE="your-profile"
REGION="us-east-1"

# 1. 创建 Permission Set
echo "Creating Permission Set..."
RESULT=$(aws sso-admin create-permission-set \
    --instance-arn "$INSTANCE_ARN" \
    --name "SupportCaseOnly" \
    --description "仅允许提交和管理Support Case的最小权限" \
    --session-duration "PT8H" \
    --profile $PROFILE \
    --region $REGION)

PS_ARN=$(echo $RESULT | jq -r '.PermissionSet.PermissionSetArn')
echo "Permission Set ARN: $PS_ARN"

# 2. 附加 Inline Policy
echo "Attaching Inline Policy..."
aws sso-admin put-inline-policy-to-permission-set \
    --instance-arn "$INSTANCE_ARN" \
    --permission-set-arn "$PS_ARN" \
    --inline-policy '{
        "Version": "2012-10-17",
        "Statement": [
            {
                "Sid": "AllowSupportCaseOperations",
                "Effect": "Allow",
                "Action": [
                    "support:CreateCase",
                    "support:DescribeCases",
                    "support:DescribeCommunications",
                    "support:AddCommunicationToCase",
                    "support:AddAttachmentsToSet",
                    "support:DescribeAttachment",
                    "support:DescribeSeverityLevels",
                    "support:DescribeServices"
                ],
                "Resource": "*"
            }
        ]
    }' \
    --profile $PROFILE \
    --region $REGION

# 3. 分配给用户
echo "Creating Account Assignment..."
aws sso-admin create-account-assignment \
    --instance-arn "$INSTANCE_ARN" \
    --target-id "$ACCOUNT_ID" \
    --target-type AWS_ACCOUNT \
    --permission-set-arn "$PS_ARN" \
    --principal-type USER \
    --principal-id "$USER_ID" \
    --profile $PROFILE \
    --region $REGION

# 4. 预配置
echo "Provisioning Permission Set..."
aws sso-admin provision-permission-set \
    --instance-arn "$INSTANCE_ARN" \
    --permission-set-arn "$PS_ARN" \
    --target-type AWS_ACCOUNT \
    --target-id "$ACCOUNT_ID" \
    --profile $PROFILE \
    --region $REGION

echo "Configuration completed!"
```

---

## 8. FAQ

### Q1: 支持 Group 级别分配吗？

**答案: 支持**

可以将 `SupportCaseOnly` 权限分配给 Group，Group 内所有用户自动获得权限。

#### 架构图

```mermaid
flowchart TB
    subgraph GroupTeam ["Group: YourTeam"]
        U1["user-a@example.com"]
        U2["user-b@example.com"]
    end
    
    PS["Permission Set: SupportCaseOnly"]
    ACC["AWS Account: 123456789012"]
    
    GroupTeam --> PS
    PS --> ACC
    
    style PS fill:#87CEEB
    style U1 fill:#98FB98
    style U2 fill:#98FB98
```

#### CLI 命令 (Group 分配)

```bash
# 为 Group 分配 Permission Set
aws sso-admin create-account-assignment \
    --instance-arn "<YOUR_INSTANCE_ARN>" \
    --target-id "<YOUR_ACCOUNT_ID>" \
    --target-type AWS_ACCOUNT \
    --permission-set-arn "<PERMISSION_SET_ARN>" \
    --principal-type GROUP \
    --principal-id "<YOUR_GROUP_ID>" \
    --profile <YOUR_PROFILE> \
    --region us-east-1
```

#### AWS Console 查询位置

1. **从 AWS accounts 查看**: IAM Identity Center -> AWS accounts -> 选择目标账户 -> Users and groups 标签页
2. **从 Permission sets 查看**: IAM Identity Center -> Permission sets -> SupportCaseOnly -> AWS accounts 标签页
3. **从 Groups 查看**: IAM Identity Center -> Groups -> 选择目标 Group -> AWS accounts 标签页

```mermaid
flowchart TB
    subgraph "IAM Identity Center Console"
        A[IAM Identity Center] --> B[AWS accounts]
        A --> C[Permission sets]
        A --> D[Groups]
        
        B --> B1[选择目标账户]
        B1 --> B2[Users and groups 标签]
        B2 --> B3[查看 Group + Permission Set 分配]
        
        C --> C1[选择 SupportCaseOnly]
        C1 --> C2[AWS accounts 标签]
        C2 --> C3[查看分配的账户]
        
        D --> D1[选择目标 Group]
        D1 --> D2[AWS accounts 标签]
        D2 --> D3[查看分配的账户 + Permission Set]
    end
    
    style B3 fill:#90EE90
    style C3 fill:#90EE90
    style D3 fill:#90EE90
```

---

### Q2: 两个用户能否只看到自己的 Case？

**答案: 不支持**

```mermaid
flowchart LR
    subgraph "AWS Support API 限制"
        A[User A 创建 Case] --> C[Account Cases Pool]
        B[User B 创建 Case] --> C
        C --> D[User A 可见所有]
        C --> E[User B 可见所有]
    end
    
    style C fill:#FFB6C1
    style D fill:#FFFFE0
    style E fill:#FFFFE0
```

#### 原因说明

| 限制类型 | 说明 |
|----------|------|
| API 设计 | AWS Support API 的 `support:DescribeCases` 不支持资源级权限 |
| Resource | 只能设置为 `*`，无法指定特定 Case |
| 条件键 | 不支持 `aws:username` 或 `aws:userid` 等条件键过滤 |

#### 替代方案 (如需隔离)

如果必须实现 Case 隔离，需要：
1. **多账户架构**: 每个用户/团队使用独立的 AWS 账户
2. **AWS Organizations**: 通过组织管理多个账户
3. **每个账户独立的 Support 计划**: 成本会显著增加

---

### Q3: 用户提交 Enterprise Support Case 操作指南

#### 前提条件

- AWS 账户已订阅 **Enterprise Support Plan**
- 用户已分配 `SupportCaseOnly` 权限

#### 操作步骤

1. **登录 SSO Portal**: 访问 `https://<your-sso-portal>.awsapps.com/start`，输入用户名和密码
2. **选择账户和角色**: 选择目标账户 -> 选择角色 `SupportCaseOnly` -> 点击 "Management console"
3. **访问 Support Center**: 在 Console 顶部搜索栏输入 "Support"，点击 "Support Center"
4. **创建新 Case**: 点击 "Create case"，选择 Case 类型 (Account and billing / Technical)
5. **填写 Case 详情**:

| 字段 | 说明 |
|------|------|
| Service | 选择相关 AWS 服务 |
| Category | 选择问题类别 |
| Severity | 选择严重级别 (Enterprise 支持 Critical) |
| Subject | 简短描述问题 |
| Description | 详细描述问题 |
| Attachments | 上传相关截图/日志 (可选) |

6. **提交 Case**: 检查所有信息，点击 "Submit"，记录 Case ID

#### Case 状态说明

| 状态 | 含义 |
|------|------|
| Unassigned | 新建，等待分配 |
| Work in progress | AWS 正在处理 |
| Pending customer action | 等待客户回复 |
| Resolved | 已解决 |
| Reopened | 重新打开 |

#### 紧急支持选项 (Enterprise Support)

| 联系方式 | 适用场景 | 响应时间 |
|----------|----------|----------|
| Web Case | 一般问题 | 按严重级别 |
| Live Chat | 需要实时交互 | 几分钟 |
| Phone | 紧急/Critical | < 15 分钟 |

```mermaid
flowchart LR
    subgraph "Enterprise Support 联系方式"
        A[问题紧急程度] --> B{选择方式}
        B -->|一般问题| C[Web Case]
        B -->|需要交互| D[Live Chat]
        B -->|紧急/Critical| E[Phone]
    end
    
    C --> C1[响应: 按严重级别]
    D --> D1[响应: 几分钟]
    E --> E1[响应: 小于15分钟]
    
    style E fill:#FFB6C1
    style E1 fill:#FFB6C1
```

如需启用 Chat 和 Phone 功能，需在 Inline Policy 中添加：

```json
{
    "Action": [
        "support:InitiateChatForCase",
        "support:InitiateCallForCase"
    ],
    "Effect": "Allow",
    "Resource": "*"
}
```

#### Enterprise Support 响应时间

| 严重级别 | 描述 | 响应时间 |
|----------|------|----------|
| Critical | 生产系统完全不可用 | < 15 分钟 |
| Urgent | 生产系统严重受损 | < 1 小时 |
| High | 生产系统部分受损 | < 4 小时 |
| Normal | 非生产问题 | < 12 小时 |
| Low | 一般咨询 | < 24 小时 |

---

### Q4: Inline Policy Actions 完整性

#### 完整版配置 (17 个 Actions)

```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "AllowSupportCaseOperations",
            "Effect": "Allow",
            "Action": [
                "support:AddAttachmentsToSet",
                "support:AddCommunicationToCase",
                "support:CreateCase",
                "support:DescribeAttachment",
                "support:DescribeCases",
                "support:DescribeCommunications",
                "support:DescribeCreateCaseOptions",
                "support:DescribeServices",
                "support:DescribeSeverityLevels",
                "support:DescribeSupportLevel",
                "support:DescribeSupportedLanguages",
                "support:DescribeTrustedAdvisorCheckRefreshStatuses",
                "support:DescribeTrustedAdvisorCheckResult",
                "support:DescribeTrustedAdvisorCheckSummaries",
                "support:DescribeTrustedAdvisorChecks",
                "support:RefreshTrustedAdvisorCheck",
                "support:SearchForCases"
            ],
            "Resource": "*"
        }
    ]
}
```

#### Actions 对照表

| Action | 用途 | 基础版 | 完整版 |
|--------|------|:------:|:------:|
| AddAttachmentsToSet | 上传附件 | Y | Y |
| AddCommunicationToCase | 回复 Case | Y | Y |
| CreateCase | 创建 Case | Y | Y |
| DescribeAttachment | 查看附件 | Y | Y |
| DescribeCases | 查看 Case 列表 | Y | Y |
| DescribeCommunications | 查看沟通记录 | Y | Y |
| DescribeCreateCaseOptions | 查看创建选项 | - | Y |
| DescribeServices | 查看服务列表 | Y | Y |
| DescribeSeverityLevels | 查看严重级别 | Y | Y |
| DescribeSupportLevel | 查看支持级别 | - | Y |
| DescribeSupportedLanguages | 查看支持语言 | - | Y |
| DescribeTrustedAdvisorCheckRefreshStatuses | TA 刷新状态 | - | Y |
| DescribeTrustedAdvisorCheckResult | TA 检查结果 | - | Y |
| DescribeTrustedAdvisorCheckSummaries | TA 检查摘要 | - | Y |
| DescribeTrustedAdvisorChecks | TA 检查列表 | - | Y |
| RefreshTrustedAdvisorCheck | 刷新 TA 检查 | - | Y |
| SearchForCases | 搜索 Cases | - | Y |

#### 故意排除的 Actions

| Action | 原因 |
|--------|------|
| ResolveCase | 防止用户自行关闭 Case |
| InitiateCallForCase | 电话回拨功能 (可按需添加) |
| InitiateChatForCase | 聊天功能 (可按需添加) |

---

## 9. 总结

| 项目 | 状态 |
|------|------|
| 用户可登录 IAM Identity Center | 已实现 |
| 用户可提交 Support Case | 已实现 |
| 用户仅能查看自己的 Case | AWS 不支持此限制 |
| 用户无其他 AWS 服务权限 | 已实现 |

---

*本文档为教学参考版本，实际部署时请使用您自己的环境信息替换所有占位符。*
