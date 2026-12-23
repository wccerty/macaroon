# Macaroon 验收自查报告

**2026-12-23 · wccerty/macaroon · 0.4.0 正式版**

[发布提交 704c6e3](https://github.com/wccerty/macaroon/commit/704c6e39c46c4b7f61b53216962314608eb31358) 的 [GitHub Actions #10](https://github.com/wccerty/macaroon/actions/runs/51359697936) 全部通过后，已在 [Mooncakes](https://mooncakes.io/docs/wccerty/macaroon) 发布 `0.4.0`。从注册表重新安装后，53 个文件与发布提交逐字节一致，4 项独立接入测试通过。发布过程与复验方法见第 6 节。

本报告记录工程自查结果，赛事验收由主办方判定。历史版本见 [0.3.0 验收记录](https://github.com/wccerty/macaroon/blob/ce23706eb5dbc453463c2e8269cc7bd427908548/.github/ACCEPTANCE.md)。

## 1. 核查口径和版本

- [OSC2026 主赛官网](https://moonbitlang.github.io/OSC2026/)及其[公开验收条款源码](https://github.com/moonbitlang/OSC2026/blob/main/main/main.mbt#L1031-L1056)列出语言、公开仓库、README、示例、CI、测试、Mooncakes 与开源要求。[仓库检查说明](https://github.com/moonbitlang/OSC2026/blob/main/main/main.mbt#L1756-L1769)也涉及提交记录。
- [主赛飞书章程](https://bxup9uklfcb.feishu.cn/wiki/Cv5owfd9xiT9Z5k6d8scJlV0n1a)和[十二月赛飞书章程](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd)正文未能直接读取。下表按[主赛章程公开转录的阶段三](https://github.com/Milky2018/osc2026-guide/blob/main/references/2026%20MoonBit%20国产基础软件开源大赛章程.md)九项顺序组织。双平台要求来自转录，须以赛事方原文确认。
- 工作区申报材料标明**十二月黑客松**，对应[十二月赛官网](https://moonbitlang.github.io/Hackathon2026/)的六项标准，另列于第 3 节。两场活动的资格、期限和提交渠道分别确认。本次只核查工程和可查的交付记录。

## 2. OSC2026 逐项核对

| # | 项目 | 结果与证据 |
| --- | --- | --- |
| 1 | 主要实现语言 | 五个库包、四个应用示例、单元测试与性能基准使用 MoonBit。Python 仅用于开发期跨语言和文档测试。 |
| 2 | 公开仓库与提交历史 | [GitHub 仓库](https://github.com/wccerty/macaroon)有[历史提交](https://github.com/wccerty/macaroon/commits/ce23706eb5dbc453463c2e8269cc7bd427908548)。[本轮改动](https://github.com/wccerty/macaroon/compare/ce23706...704c6e3)已推送至 `main`。GitLink 镜像未核实。 |
| 3 | 工程结构与核心能力 | [crypto](../crypto/) 提供底层运算，[token](../token/) 构造不可变令牌，[codec](../codec/) 处理线格式，[verifier](../verifier/) 验证根令牌和凭证，[policy](../policy/) 约束目标与时间。新增接口与核心工作量见第 4 节。 |
| 4 | README 可复现 | [安装说明](../README.md#安装与接入)已更新至 0.4.0。使用解包源码创建[独立消费模块](scripts/check_examples.py)，直接提取 README 和 [API 指南](../docs/api.md#限时请求授权)中的代码运行，2/2 通过。 |
| 5 | 持续集成 | [工作流](workflows/ci.yml)增加 Wasm 基准、Python 双向验证、限时示例输出和打包后文档测试。[Ubuntu 任务](https://github.com/wccerty/macaroon/actions/runs/51359697936/job/158676421864) 共 17 个步骤，全部成功。 |
| 6 | 可运行示例 | [只读报表](../cookbook/readonly_attenuation/main.mbt)、[二次认证](../cookbook/third_party_auth/main.mbt)、[格式迁移](../cookbook/format_migration/main.mbt)、[限时分享](../cookbook/timed_share/main.mbt)共 13 行输出逐行核对通过。 |
| 7 | 核心路径测试 | 21 个普通测试文件和源码内可执行文档示例，每组共 106 项。覆盖点、边界和互操作范围见第 5 节。 |
| 8 | Mooncakes 发布 | 按[模块规范](https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html)核对 [moon.mod](../moon.mod) 中的包名、语义版本、仓库、描述、README 和许可证。0.4.0 已发布并通过注册表下载复验。 |
| 9 | 开源许可与第三方来源 | [LICENSE](../LICENSE) 与模块声明均为 [Apache-2.0](https://opensource.org/license/apache-2.0)。[第三方声明](../THIRD_PARTY.md)列出依赖、参考数据、工具及 Python 测试环境，附 [BSD 声明](../docs/wire-formats.md#参考数据许可)。贡献来源和再分发授权仍需维护者确认。 |

## 3. 十二月赛补充核对

| 官网项目 | 可检查的材料 |
| --- | --- |
| MoonBit 为主 | 所有发布包的实现与示例均使用 MoonBit。 |
| 仓库公开 | [0.4.0 发布源码](https://github.com/wccerty/macaroon/tree/704c6e39c46c4b7f61b53216962314608eb31358)与提交历史已公开。 |
| 能够运行 | 四个示例、解包复测及两个独立接入测试通过。 |
| 工作有效 | [申报时的提交](https://github.com/wccerty/macaroon/commit/608375e91f5a13a4adc9b1497b271d9bc2a563f1)可供对照。本轮单独列明应用策略、批量追加、格式互通及其验证。最终有效贡献由赛事方认定。 |
| 开源合规 | 见第 2 节第 9 项。运行时无外部 MoonBit 模块依赖。 |
| AI 可解释 | README 披露 Codex 辅助范围。作者应能解释可信请求数据的来源、根令牌为何必须自带范围限制、批量追加如何保持签名顺序，以及绑定为何无法防止整套凭证重放。 |

## 4. 核心工作与兼容性

对照[已发布的 0.3.0 源码](https://github.com/wccerty/macaroon/tree/eb1c3e9c7617a142e8c7882a15f9b0238be57116)和 0.4.0 发布提交的 `pkg.generated.mbti`。原四包仅增加 [Macaroon::restrict_all](../token/token.mbt)、[encode_v2_base64 和 decode_v2_base64](../codec/v2.mbt)。原有签发、绑定、嵌套验证、请求解码与格式迁移接口均保留。

新增 [policy](../policy/policy.mbt) 包。签发端生成受众、请求方法、规范路径、可选起始时间和必填到期时间。服务端使用自身路由、资源标识与时钟验证，根令牌缺少任一必填范围条件时拒绝。第三方凭证不能代替根令牌补齐限制。时间窗口左闭右开，按 Unix 秒精确比较。

| 统计项 | 0.3.0 | 0.4.0 | 变化 |
| --- | ---: | ---: | ---: |
| 核心文件 | 10 | 11 | +1 |
| 核心物理行 | 1190 | 1434 | +244 |
| 核心有效行 | 932 | 1110 | +178（19.1%） |
| 普通测试有效行 | 2185 | 2471 | +286 |
| 每组测试数 | 93 | 106 | +13 |

按五个库包内的 `.mbt` 文件统计。有效行去除空行及去掉前导空白后以 `//` 开头的行。核心排除 `*_test.mbt`，普通测试另排除基准文件。基准 82 行、应用示例 180 行和 MoonBit 互操作程序 72 行单独计量。此处为工程规模统计，不代表赛事计分。

## 5. 本机与远端验证

本机为 Windows x64，Moon 0.1.20261207 (454d7df)，moonc v1.0.0-rc2+ca74ebe6d，Python 3.11.4。格式、四后端零警告检查、接口生成、文档生成、构建和 Git 差异空白检查通过。下表中各组结果在本机和 GitHub Actions 的 Ubuntu 环境一致。

| 后端 | Debug | Release |
| --- | ---: | ---: |
| Wasm | 106/106 | 106/106 |
| Wasm GC | 106/106 | 106/106 |
| JavaScript | 106/106 | 106/106 |
| Native | 106/106 | 106/106 |

- [策略测试](../policy/policy_test.mbt)覆盖生效与到期时刻、Int64 边界、歧义路径、缺失条件、重复条件与第三方凭证范围。[批量测试](../token/batch_test.mbt)比较空列表、切片、混合前缀与逐条追加结果。[传输测试](../codec/transport_test.mbt)覆盖 v2 文本、输入上限及异常输入。
- 运行 `moon coverage analyze -- -f full_summary` 得到 676/818 个覆盖点。排除另行执行的四个示例和互操作入口后，库为 **676/679（99.6%）**，新增策略为 83/83。剩余三个覆盖点分别在 `codec/json.mbt`、`codec/wire.mbt`、`token/token.mbt`。该比例仅衡量已执行的插桩点。
- 保留 [libmacaroons 向量](../codec/reference_test.mbt) 和 [pymacaroons 固定样本](../codec/pymacaroons_test.mbt)。另用 [Python 脚本](../interop/check.py) 和 [MoonBit 程序](../interop/main.mbt) 交换新签发的凭证。v1、v2 Base64url、v2 JSON 各测两个方向，每个方向核对正确绑定、未绑定、错绑、过期，24/24 符合预期。详见[互操作范围](../docs/wire-formats.md#双向互操作范围)。
- [性能基准](../docs/benchmarks.md)包含 7 个测量项。追加 128 条条件的平均耗时在 Native 上从 1.27 ms 降至 0.939 ms，Wasm 从 1.49 ms 降至 1.38 ms。后者的波动范围重叠。单机一次测量仅供复现参考。
- `moon tree` 无外部模块依赖。归档 `wccerty-macaroon-0.4.0.zip` 内 53 个文件逐字节匹配发布提交，不含 Python 依赖、互操作程序、CI 或构建目录。解包后 `moon check --deny-warn` 和 `moon test` 通过，106/106。CI 通过临时 `moon.work` 引用解包目录，README 与 API 例子 2/2 通过。正式包另行从注册表安装后验证。

复现命令见 [README](../README.md#开发与复现)、[基准文档](../docs/benchmarks.md#如何运行)和[打包工作流](workflows/ci.yml)。

## 6. 正式发布与独立安装

- 发布源码固定在 `704c6e39c46c4b7f61b53216962314608eb31358`。从该提交导出到仓库外的独立目录，核对归档文件和内容。CI 日志确认检出的提交一致，四个后端的调试及优化测试各 106/106，性能基准 6/6，三种格式双向互操作、示例输出、解包复测和独立文档示例均通过。
- `moon publish --dry-run` 返回 `202 Accepted`。CI 成功后执行 `moon publish`，于 2026-12-23 22:46:46（北京时间）收到 `200 OK`。`moon view wccerty/macaroon --versions` 列出 0.4.0、0.3.0、0.2.0 和 0.1.0。
- 在没有工作区覆盖的全新消费模块中从注册表安装。依赖树解析到 `wccerty/macaroon@0.4.0`。下载目录的 53 个文件与发布提交中对应文件的路径和内容全部一致。
- 运行零警告检查及接入测试。只读报表、限时报表、根令牌与凭证组合解码、超额字节预先拒绝共 4/4 通过。

在新的 MoonBit 模块中执行以下命令，并按 [README](../README.md#安装与接入) 和 [限时授权示例](../docs/api.md#限时请求授权) 添加测试导入和代码。两段示例分别覆盖原有接入方式与 0.4.0 新接口。

```sh
moon view wccerty/macaroon --versions
moon add wccerty/macaroon@0.4.0
moon tree
# 添加示例后执行
moon check --deny-warn
moon test -v
```

## 7. 待确认事项

1. 核对参赛场次与当期通知。如主赛需要双平台交付，补充可访问的 GitLink 仓库与提交记录。赛事方尚未就本轮作出验收结论。
2. 密码实现尚未经独立安全审计。业务部署前需评估密钥管理、随机源、输入预算、可信时钟和防重放策略。
