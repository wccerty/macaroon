# Macaroon 验收自查报告

**2026-12-28 复核 · wccerty/macaroon · 0.4.0 正式版**

[发布提交 704c6e3](https://github.com/wccerty/macaroon/commit/704c6e39c46c4b7f61b53216962314608eb31358) 的 [GitHub Actions #10](https://github.com/wccerty/macaroon/actions/runs/51359697936) 全部通过后，已在 [Mooncakes](https://mooncakes.io/docs/wccerty/macaroon) 发布 `0.4.0`。从注册表重新安装后，53 个文件与发布提交逐字节一致，4 项独立接入测试通过。发布过程与复验方法见第 6 节。

本报告记录工程自查结果，赛事验收由主办方判定。历史版本见 [0.3.0 验收记录](https://github.com/wccerty/macaroon/blob/ce23706eb5dbc453463c2e8269cc7bd427908548/.github/ACCEPTANCE.md)。

**三平台复核**　[提交 1c32853](https://github.com/wccerty/macaroon/commit/1c32853cb4cb2fb8fc438b1aad90432ba233d94d) 的 [Actions #20](https://github.com/wccerty/macaroon/actions/runs/52330899645) 在 Ubuntu、Windows 和 macOS 上均通过 27/27 步。新增的原生 CLI 和报表服务使用 Mooncakes 上的 0.4.0，构建与复现步骤见[应用指南](../applications/report_access/README.md)。相对发布提交，变更限于 `applications/` 和 `.github/`。本机重新打包后，文件路径及全部 53 个文件的内容与注册表 0.4.0 一致。本轮未重新发布。

## 1. 适用章程和复核结论

**十二月月赛通知**　已审核通过的选手无需再提交表格。赛事组将在 2027 年 1 月第一周验收，以 **2026 年 12 月 31 日 23:59** 的 GitHub 仓库快照为准。以下为截止前的复核记录。届时应以公开仓库的实际提交和对应的 [Actions 记录](https://github.com/wccerty/macaroon/actions/workflows/ci.yml) 为准。

**编译器要求**　通知规定 `moonc` 不低于 `1.0.0-rc3`。[发布提交的 CI #10](https://github.com/wccerty/macaroon/actions/runs/51359697936/job/158676421864) 和 [复核提交的 CI #12](https://github.com/wccerty/macaroon/actions/runs/51368908628/job/158708336379) 在 `moon version --all` 步骤均记录 `moonc v1.0.0-rc3+59b6157b9`，四个后端的调试与优化测试全部通过。复现时检查输出中的 `moonc` 行。CI 在格式检查前运行[版本检查脚本](scripts/check_moonc.py)，遇到过低或无法识别的版本会停止。

申报材料标明 **2026 年 MoonBit 黑客松十二月赛 · 新生态项目建设**。本次直接核对[官方章程第 5.1 节阶段三](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd#doxcnhJF38hpDWBd4wNdweX6J5b)的九项要求，以及[第七章](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd#doxcns76oTzE8vI3q5F8Gohxgme)和[第九章](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd#doxcncBJhwEV1HN5MBv2Jy0a1We)。结合 12 月 10 日修订的章程与本期月末通知逐条核对。[十二月赛官网](https://moonbitlang.github.io/Hackathon2026/)的六项概述另列在第 3 节。

**工程复核结论**　按 Macaroons 授权库的申报范围，九项均有对应的可检查材料。第 1 至 8 项的工程检查通过，第 9 项核实了许可文本、来源声明和随包文件，作者对独立实现和来源授权的确认仍需保留。参赛资格与最终验收结果由赛事方确认。

十二月章程第 2 项要求 GitHub 仓库公开且有清晰历史。[七月 OSC2026 主赛章程](https://bxup9uklfcb.feishu.cn/wiki/Cv5owfd9xiT9Z5k6d8scJlV0n1a#Qi7IdiElPoGn7KxXHG2cGscJnxh)的同一项另要求 GitLink。后者不列入十二月赛的缺项。如赛事组另行发布本期补充通知，以当期通知为准。

## 2. 十二月赛阶段三九项核对

| # | 项目 | 结果与证据 |
| --- | --- | --- |
| 1 | MoonBit 为主，编译器 ≥ 1.0.0-rc3 | Ubuntu、Windows 和 macOS 均用 `moonc v1.0.0-rc3+59b6157b9` 验证。五个库包、四个原有示例、CLI 和报表授权逻辑使用 MoonBit。Node.js 处理 HTTP，Python 负责构建、客户端演示和测试。 |
| 2 | 公开仓库与提交历史 | [GitHub 仓库](https://github.com/wccerty/macaroon) 已核实为公开。截至[本次验证提交](https://github.com/wccerty/macaroon/commits/1c32853cb4cb2fb8fc438b1aad90432ba233d94d) 共 44 个提交，分布在 12 月 19、22、23、27、28 日。 |
| 3 | 工程结构与核心能力 | [crypto](../crypto/) 提供底层运算，[token](../token/) 构造不可变令牌，[codec](../codec/) 处理线格式，[verifier](../verifier/) 验证根令牌和凭证，[policy](../policy/) 约束目标与时间。[独立应用](../applications/report_access/access/service.mbt)管理报表读取、共享次数和撤销。规模见第 4 节。 |
| 4 | README 可复现 | [安装说明](../README.md#安装与接入)已更新至 0.4.0。使用解包源码创建[独立消费模块](scripts/check_examples.py)，直接提取 README 和 [API 指南](../docs/api.md#限时请求授权)中的代码运行，2/2 通过。[应用指南](../applications/report_access/README.md)另提供 Bash、PowerShell 和 HTTP 用法。 |
| 5 | 持续集成 | [工作流](workflows/ci.yml)在推送、拉取请求与手动触发时运行。三个系统各自检查编译器版本、格式及警告，生成接口与文档，构建后执行测试、基准、互操作、示例、解包复测及独立应用验证。[三平台结果](https://github.com/wccerty/macaroon/actions/runs/52330899645)全部成功。 |
| 6 | 可运行示例 | [只读报表](../cookbook/readonly_attenuation/main.mbt)、[二次认证](../cookbook/third_party_auth/main.mbt)、[格式迁移](../cookbook/format_migration/main.mbt)、[限时分享](../cookbook/timed_share/main.mbt)共 13 行输出逐行核对通过。另可运行[完整报表演示](../applications/report_access/demo.py)。 |
| 7 | 核心路径测试 | 库的 21 个普通测试文件和源码内可执行文档示例，每组共 106 项。独立应用另有 8 项 MoonBit 测试和 7 项进程与 HTTP 黑盒测试。覆盖点、边界和互操作范围见第 5 节。 |
| 8 | Mooncakes 发布 | 按[模块规范](https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html)核对 [moon.mod](../moon.mod) 中的包名、语义版本、仓库、描述、README 和许可证。0.4.0 已发布并通过注册表下载复验。 |
| 9 | 开源许可与第三方来源 | [LICENSE](../LICENSE) 与模块声明均为 [Apache-2.0](https://opensource.org/license/apache-2-0)。[第三方声明](../THIRD_PARTY.md)列出依赖、参考数据、工具及 Python 测试环境，附 [BSD 声明](../docs/wire-formats.md#参考数据许可)。随包保留的参考数据声明与 [libmacaroons 上游许可](https://github.com/rescrv/libmacaroons/blob/ca0211d8633c270b73e803cf7c2269f3b81cf530/LICENSE) 忽略空白后相符。生成数据来源及授权仍由作者负责。 |

## 3. 官网六项概述与补充证据

| 官网项目 | 可检查的材料 |
| --- | --- |
| MoonBit 为主 | 所有发布包的实现与示例均使用 MoonBit。 |
| 仓库公开 | [0.4.0 发布源码](https://github.com/wccerty/macaroon/tree/704c6e39c46c4b7f61b53216962314608eb31358)与提交历史已公开。 |
| 能够运行 | 四个示例、解包复测、CI 两个文档示例和注册表安装后的四个接入测试通过。三平台均构建原生 CLI，启动并调用本机 HTTP 服务。 |
| 工作有效 | [申报时的提交](https://github.com/wccerty/macaroon/commit/608375e91f5a13a4adc9b1497b271d9bc2a563f1)可供对照。本轮单独列明应用策略、批量追加、格式互通及其验证。最终有效贡献由赛事方认定。 |
| 开源合规 | 见第 2 节第 9 项。发布库无外部 MoonBit 模块依赖。[独立应用模块](../applications/report_access/moon.mod)采用 Apache-2.0，依赖本库 0.4.0。其 Python 和 Node.js 代码只调用标准库。 |
| AI 可解释 | README 披露 Codex 辅助范围。作者应能解释可信请求数据的来源、根令牌为何必须自带范围限制、批量追加如何保持签名顺序，以及绑定为何无法防止整套凭证重放。 |

### 申报范围与实质贡献

[申报快照至发布提交](https://github.com/wccerty/macaroon/compare/608375e...704c6e3)有 15 个后续提交。按第 4 节口径，核心有效行由 840 增至 1110，测试由 55 增至 106。起点取自申报书注明的快照。实际初审日期需用通知邮件核对，不把快照后全部变更直接认定为初审后工作量。

| 申报承诺 | 0.4.0 中可运行的证据 |
| --- | --- |
| 只读报表委托 | [只读示例](../cookbook/readonly_attenuation/main.mbt)验证允许读取、拒绝删除和跨报表访问。[限时分享](../cookbook/timed_share/main.mbt)增加受众和时间边界。 |
| 第三方二次认证 | [保险库示例](../cookbook/third_party_auth/main.mbt)核对未绑定、错绑、会话不符及正确凭证。[递归验证测试](../verifier/verify_test.mbt)覆盖嵌套验证。 |
| 历史凭证迁移 | [迁移示例](../cookbook/format_migration/main.mbt)覆盖 v1、v2 和 JSON 转换及篡改拒绝。[上游测试](../codec/reference_test.mbt)保留 16 条验证判定与 3 组序列化样本。 |

按[第 4.1 节](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd#LWUCdymbkoJWtQxsIJkcrAqNnFn)核查生态重合。2026-12-23 的 `moon search macaroon` 与 `moon search macaroons` 均只返回本模块。相邻的 [Biscuit 库](https://github.com/Zcxssxx/biscuit-moonbit)使用 Biscuit 令牌与 Datalog。本库面向 Macaroons 格式、条件委托、绑定凭证及与 pymacaroons 的双向数据交换。关键词检索不能证明申报时所有同类项目的情况。

### 与赛事参照项目的对照

按本期通知将 [abc2midi 的 316a1e7 版本](https://github.com/Milky2018/abc2midi/tree/316a1e7c4390df7617de634b6dbe50d93ce9af64) 用作工程自查参照。通知中的约 70 分是对参照项目的描述，不能由测试条数折算本项目分数。

| 观察项 | abc2midi | Macaroons 0.4.0 与仓库应用 |
| --- | --- | --- |
| 交付与演示 | [README](https://github.com/Milky2018/abc2midi/blob/316a1e7c4390df7617de634b6dbe50d93ce9af64/README.md)提供库、命令行和浏览器演示 | 可安装库、四个配方、[原生 CLI](../applications/report_access/macaroon/main.mbt) 和 [HTTP 服务](../applications/report_access/server.mjs)。接收者能读取发票汇总，管理员可跟踪剩余次数并撤销分享。 |
| 测试环境 | [检查任务](https://github.com/Milky2018/abc2midi/actions/runs/51307483887)覆盖 Ubuntu、macOS、Windows，四个后端各运行调试与优化测试 | [三平台 CI](https://github.com/wccerty/macaroon/actions/runs/52330899645)覆盖相同的系统、后端和构建模式。各系统还验证跨语言交换、示例输出、打包与独立接入。 |
| 功能证据 | 按功能分类列出支持范围及使用方式 | 对照上游样本、跨语言实时互验、异常输入、打包解压与外部模块接入，分别说明[格式边界](../docs/wire-formats.md)与[性能测量条件](../docs/benchmarks.md)。 |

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

### 独立消费端的新增工作

[应用提交 f3f131e](https://github.com/wccerty/macaroon/commit/f3f131e8031fc5b573be89d881a0ee62502123d2) 将签发、权限收窄和离线验证接入原生 CLI。服务端从 JSON 发票按报表编号汇总整数金额，为授权维护可信范围、截止时间和剩余次数。验证成功后才扣减。收窄后的副本与原件共用配额，撤销时一并失效。

| 应用代码 | MoonBit 物理行 | 有效行 |
| --- | ---: | ---: |
| [授权与输入校验](../applications/report_access/access/grant.mbt) | 156 | 124 |
| [发票校验及汇总](../applications/report_access/access/sales.mbt) | 44 | 37 |
| [报表路由和授权状态](../applications/report_access/access/service.mbt) | 174 | 147 |
| [原生命令行](../applications/report_access/macaroon/main.mbt)和 [JS 接口](../applications/report_access/bridge/bridge.mbt) | 75 | 63 |
| 应用实现合计 | 449 | **371** |
| [应用测试](../applications/report_access/access/access_test.mbt)单列 | 190 | 163 |

沿用上表的有效行口径。新增应用业务层 308 行，命令行与 JS 接口合计 63 行。发布库核心仍为 1,110 行。Python、Node.js、配置、文档、依赖和构建产物均未计入 MoonBit 实现。

## 5. 本机与远端验证

### 三平台 CI 记录

[Actions #20](https://github.com/wccerty/macaroon/actions/runs/52330899645) 的三个任务均使用 `moonc v1.0.0-rc3+59b6157b9`。下表的镜像取自该次运行日志，后续 `latest` 镜像可能更新。工作流关闭了矩阵的提前取消功能，单个平台出错时其余平台仍会跑完。

| 任务日志 | 运行镜像 | 步骤 | Debug | Release | 解包测试 | 文档接入 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| [macos-15](https://github.com/wccerty/macaroon/actions/runs/52330899645/job/161849421661) | `macos-15-arm64` | 27/27 | 4 × 106/106 | 4 × 106/106 | 106/106 | 2/2 |
| [ubuntu-latest](https://github.com/wccerty/macaroon/actions/runs/52330899645/job/161849422231) | `ubuntu-26.04` | 27/27 | 4 × 106/106 | 4 × 106/106 | 106/106 | 2/2 |
| [windows-latest](https://github.com/wccerty/macaroon/actions/runs/52330899645/job/161849422378) | `windows-2025-vs2026` | 27/27 | 4 × 106/106 | 4 × 106/106 | 106/106 | 2/2 |

主测试共 3 个系统 × 4 个后端 × 2 种构建 × 106 项，合计 **2,544 次通过**。这里重复运行同一组 106 项测试，未将基准、解包测试或示例重复计入。 独立应用的 8 项测试按相同矩阵另计 **192 次通过**。7 项黑盒测试在每个系统各跑一次，合计 **21 次通过**。

- 每个平台分别通过 6 项 Wasm 优化基准、3 种格式的 Python 双向验证、4 个配方的 13 行输出核对。基准只校验能否成功执行。
- [示例检查脚本](scripts/check_examples.py)按行比较输出，兼容 LF 和 CRLF。它在临时目录中解包，再用独立模块执行 README 和 API 指南的示例。CI 仅打包和复测，不执行发布。
- 工作流使用固定提交的 [setup-moonbit（MIT）](https://github.com/moonbit-community/setup-moonbit/blob/04293a8a813bfd4b6c2fce22701b52ae1050d100/LICENSE) 和 [setup-python（MIT）](https://github.com/actions/setup-python/blob/ece7cb06caefa5fff74198d8649806c4678c61a1/LICENSE) 配置工具链。Python 3.11 在各任务的临时虚拟环境中安装[互操作依赖](../interop/requirements.txt)。这些工具不随正式包发布。

### 从注册表安装的独立消费端

三个任务都在独立模块内执行 `moon update`，核对 `moon tree` 中的 `wccerty/macaroon@0.4.0`，再运行格式、零警告检查、四后端测试、原生 CLI 构建及 JS 服务构建。Windows 本机另将该模块导出到仓库外，在没有父项目的环境中使用缓存的注册表包构建，黑盒测试与演示通过。

```sh
cd applications/report_access
moon update
moon tree
moon test access --target all
moon test access --target all --release
python build.py
python integration.py
python demo.py
```

- [固定时钟测试](../applications/report_access/access/access_test.mbt)检查生效和到期边界、时间溢出、分享 ID 冲突、撤销、无效发票和授权失败后剩余次数。
- [黑盒测试](../applications/report_access/integration.py)使用不同的发票数据。原生 CLI 与 HTTP 服务交换凭证，核对跨报表拒绝、离线验证和在线撤销的区别。六个请求争用一次读取时，只有一个 200，另五个返回 403。
- [演示](../applications/report_access/demo.py)使用默认数据。报表 7 包含两张发票，共 17,300 分。首次读取后还剩一次，管理员撤销后再次访问返回 403。
- [Windows 日志修复](https://github.com/wccerty/macaroon/commit/576e86ccdd00814e261b94559f631950a6088d12)直接转发依赖树字节，避免 cp1252 输出失败。此前 macos-latest 多次因运行器容量不足取消，[Intel 尝试](https://github.com/wccerty/macaroon/actions/runs/52324138461/job/161826115785)在安装 MoonBit 时报告不支持 darwin x64。现固定为 macOS 15 Arm64，完整执行所有测试。

### 本机复验与各后端结果

12 月 27 日在 Windows x64 单独配置了 Moon 0.1.20261218 (6ec65ea) 与 moonc v1.0.0-rc3+59b6157b9，使用 Python 3.11.4 复验。此前的本机基准使用 rc2，历史耗时仍按[原测量环境](../docs/benchmarks.md)标注。格式、四后端零警告检查、接口生成、文档生成、构建和 Git 差异空白检查通过。下表中各组结果在本机和三个 GitHub Actions 环境一致。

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
- 发布库的 `moon tree` 无外部模块依赖。归档 `wccerty-macaroon-0.4.0.zip` 内 53 个文件逐字节匹配发布提交，不含 Python 依赖、互操作程序、独立应用、CI 或构建目录。解包后 `moon check --deny-warn` 和 `moon test` 通过，106/106。CI 通过临时 `moon.work` 引用解包目录，README 与 API 例子 2/2 通过。正式包另行从注册表安装后验证。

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

## 7. 交付前需要核实的事项

1. 已通过初审的选手只需保持获批仓库公开，将开发成果在截止前推送至 GitHub，并核实远端提交与 CI。申报材料留档，月末通知无需另交验收表。
2. 根据[基础激励限制](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd#NPxvdCw96okOpoxRqvCcRud8nx8)保留有实质新增工作的记录。作者需能说明技术选择及 AI 辅助内容，解释与相邻项目的差异。章程未在九项内设定最低行数、提交数或测试覆盖率。
3. [第三方声明](../THIRD_PARTY.md)已注明 libsodium 参考数据缺少原始生成器版本。下附独立复算记录。密码实现未经过独立安全审计。业务部署前需评估密钥管理、随机源、输入预算、可信时钟和防重放策略。
4. 报表服务只绑定本机回环地址，授权记录在单进程内存中，重启后失效。离线验证无法判断服务端是否撤销或用尽配额。多实例部署还需共享事务存储和受保护的传输通道。

## 附录　参考数据独立复算

2026-12-23 在发布提交的独立目录中，使用 Python 3.11.4 与 PyNaCl 1.6.2 复算 [secretbox 测试](../crypto/secretbox_test.mbt)中的 72 字节样本和 512 轮摘要，两项均与固定期望值一致。复算只使用公开的测试输入。它验证期望值可以重现，原始生成器版本仍未知。

按照 [README 的互操作环境说明](../README.md#双向互操作测试)安装测试依赖。在模块根目录用该环境的 Python 运行下方代码，保留默认断言检查。

```python
from pathlib import Path
from nacl.secret import SecretBox
import hmac, nacl, sys
print(sys.version.split()[0], nacl.__version__)
source = Path('crypto/secretbox_test.mbt').read_text(encoding='utf8')
first = bytes(SecretBox(bytes(range(32))).encrypt(bytes(range(32, 64)), bytes(range(24))))
assert len(first) == 72 and '"' + first.hex() + '"' in source
state = b'cross-check'
for _ in range(512):
    key = hmac.digest(state, b'key', 'sha256')
    nonce = hmac.digest(state, b'nonce', 'sha256')[:24]
    msg = hmac.digest(state, b'message', 'sha256')
    state = hmac.digest(state, bytes(SecretBox(key).encrypt(msg, nonce)), 'sha256')
assert '"' + state.hex() + '"' in source
print('72 bytes and 512 rounds OK', state.hex())
```
