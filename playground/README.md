# Macaroon 授权实验室

**[在浏览器中打开](https://wccerty.github.io/macaroon/)** · [MoonBit 状态管理](../state/README.md) · [多租户授权](../delegation/README.md)

每次签发都创建新的本地演示会话，无需账号、真实密钥或后端。选择支持 WebAssembly GC 的现代浏览器。页面只加载本站静态资源。签发、验证和配额更新由 MoonBit 编译的 Wasm 模块执行，页面用 JavaScript 提供控件、随机种子和结果展示。

## 五步体验

1. 默认凭证允许 north 租户使用 GET 或 POST 访问报表目录，初始额度为 3 次、120 行，有效期 600 个模拟秒。验证默认的 40 行，剩余 2 次、80 行。
2. 点击“收窄为销售只读”。副本仅允许 GET 访问销售目录，每批最多 60 行，到期点为第 300 秒。原余额不变。
3. 改用 POST、切换 south，或选择 `/reports/sales-archive`。每次均应拒绝，额度不变。恢复默认参数后再试一次。
4. 撤销凭证后再次验证。重新签发，再跳至过期，比较两种拒绝结果。模拟时间只在点击推进按钮时变化，到期点不再允许访问。
5. 展开演示令牌，查看 v2 Base64url 和条件摘要。最近 20 条操作只在当前页面显示，重新签发或刷新会清空记录。

每次签发使用浏览器随机源生成 32 字节密钥、16 字节前缀。不要将真实凭证放到演示环境。浏览器拥有自己的状态，不能作为保护真实资源的信任边界。

## 构建和验证

从仓库根目录运行，使用 MoonBit 1.0.0-rc3 或更新工具链、Python 3.11、支持 Wasm GC 的 Node.js 22 或更新版本。无需安装 npm 包。

```sh
python playground/build.py
node playground/test.mjs
python -m http.server 8080 --bind 127.0.0.1 --directory _build/site
```

打开 [本机页面](http://127.0.0.1:8080/)。请通过 localhost 或 HTTPS 访问，不要直接双击 HTML。若加载失败，请检查浏览器支持情况和 engine.wasm 响应。

[构建脚本](build.py)读取 Moon 的产物清单，将四份静态文件和一个 Wasm 文件放进发布目录。静态资源使用相对路径，兼容 GitHub 项目子路径。[引擎测试](test.mjs)实际加载此二进制，验证无外部导入以及签发、收窄、额度、过期、撤销和异常输入。

[工作流](../.github/workflows/ci.yml)在 Ubuntu、Windows、macOS 上构建并测试。仅 main 推送上传 Linux 构建出的静态站点，全部矩阵任务成功后才部署。使用 [upload-pages-artifact](https://github.com/actions/upload-pages-artifact) 和 [deploy-pages](https://github.com/actions/deploy-pages) 部署，运行时不依赖这些 Action。
