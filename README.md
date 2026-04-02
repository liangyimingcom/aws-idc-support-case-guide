# AWS IAM Identity Center - Support Case 最小权限配置方案

通过 AWS IAM Identity Center (SSO) 为用户配置仅限 AWS Support Case 管理的最小权限，实现安全合规的工单提交能力。

## 适用场景

企业需要让特定用户或用户组仅能提交和管理 AWS Support Case，而不授予任何其他 AWS 服务的访问权限。本方案基于 IAM Identity Center Permission Set + Inline Policy 提供完整解决方案。

## 文件说明

| 文件 | 说明 |
|------|------|
| `IAM_Identity_Center_SupportCase_Permission_Guide.md` | 核心配置方案文档 (含 CLI + Console 两种方式及架构图) |
| `support-case-policy-basic.json` | 基础版 IAM 策略 (8 个 Actions) |
| `support-case-policy-full.json` | 完整版 IAM 策略 (含 Trusted Advisor、搜索、Chat/Phone，共 19 个 Actions) |
| `setup-support-case-only.sh` | 一键配置脚本 |

## 主要特性

- **最小权限原则**: 仅开放 Support Case 相关操作
- **两种配置方式**: AWS CLI 命令行 和 AWS Console 控制台 分步指导
- **支持 Group 分配**: 可按组分配权限，便于批量管理
- **可视化架构图**: 全文使用 Mermaid 流程图辅助理解
- **FAQ 常见问题**: 详细解答 Case 隔离限制、Group 支持、Enterprise 支持选项等
- **Enterprise Support**: 含 Chat/Phone 紧急支持的权限配置

## 快速开始

1. 阅读核心文档: `IAM_Identity_Center_SupportCase_Permission_Guide.md`
2. 根据需求选择策略文件 (基础版 或 完整版)
3. 修改配置脚本中的环境变量为您的实际值
4. 运行脚本 或 按照 Console 指南手动配置

## 前提条件

- 已启用 IAM Identity Center 的 AWS 账户
- 已配置管理员权限的 AWS CLI v2
- 已订阅 AWS Support 计划 (Developer/Business/Enterprise) 才能创建技术支持 Case
- 已安装 `jq` (配置脚本需要)

## 注意事项

- 本文档中所有账户 ID、ARN、用户信息均为**示例值**，使用前请替换为您的实际环境信息
- AWS Support API **不支持**资源级权限 — 同一账户下的用户可以看到该账户所有 Case
- Basic Support 计划仅支持创建账单/账户类 Case，无法创建技术支持 Case

## 架构概览

```
用户 -> IAM Identity Center -> Permission Set (SupportCaseOnly) -> AWS 账户
                                        |
                                  Inline Policy
                                        |
                              support:CreateCase
                              support:DescribeCases
                              support:AddCommunicationToCase
                              ... (最小权限 Support 操作)
```

## 许可协议

本项目采用 MIT 协议开源 — 详见 [LICENSE](LICENSE) 文件。

## 参与贡献

欢迎提交 Pull Request 或 Issue！

## 参考链接

- [AWS IAM Identity Center 官方文档](https://docs.aws.amazon.com/singlesignon/latest/userguide/what-is.html)
- [AWS Support API Actions 参考](https://docs.aws.amazon.com/awssupport/latest/APIReference/API_Operations.html)
- [AWS Support 计划对比](https://aws.amazon.com/premiumsupport/plans/)
