# 同一张令牌的三种线格式

以下使用 `test/unit/serialization_2` 的数据。参考文件中每行的最外层 Base64 属于测试容器，先剥掉一层才得到实际传输内容。v1 此时仍是 Base64 文本，v2 已是原始字节，v2 JSON 已是 JSON 文本。

| 字段 | v1 包标签 | v2 类型 | JSON 名称 | 本例内容 |
| --- | --- | --- | --- | --- |
| 根位置 | `location` | 1 | `l` | `http://example.org/` |
| 根标识符 | `identifier` | 2 | `i` | `keyid` |
| 条件标识符 | `cid` | 2 | `c[0].i` | `account = 3735928559` |
| 第三方位置 | `cl` | 1 | `c[n].l` | 无 |
| 验证标识符 | `vid` | 4 | `c[n].v` | 无 |
| 签名 | `signature` | 6 | `s` | 32 个字节，见下文 |

三种编码都保留位置字段。按 [libmacaroons 格式规范](https://github.com/rescrv/libmacaroons/blob/ca0211d8633c270b73e803cf7c2269f3b81cf530/doc/format.txt)，`location` 和 `cl` 只提供路由提示，不进入签名链。若业务要求位置与签发时一致，应在 `check_locations` 中按可信标识符查表，并检查位置是否缺失或改变。验证器在根令牌或候选凭证通过签名校验后、检查其条件之前调用该函数。

### 读取混合格式的记录

`@codec.decode` 检查原始记录的首字节。以 `02` 开头的记录交给 v2 二进制解码器。其余记录必须是合法 UTF-8，跳过 JSON 允许的前导空白后若以 `{` 开头则按 JSON 解析，其余按 v1 Base64 文本解析。选定格式后，任何错误都会直接返回。v1 文本内的空白不会被自动移除。

按需传入 `max_bytes` 限制单条原始记录的字节数。v1 的限制包括 Base64 外层，JSON 按 UTF-8 字节数计算。默认不设上限。调用方仍需单独限制整个请求中根令牌和所有凭证的总大小。

排查 `BadTag(offset)` 时，偏移从 0 开始计数。v1 指向剥离 Base64 后的包长前缀，v2 指向类型的首字节（包括多字节标签）。签名之后仍有数据时，偏移指向第一个多余字节。

### v1 · 先拆外层，再按包长读

[libmacaroons 的 v1 读取器](https://github.com/rescrv/libmacaroons/blob/ca0211d8633c270b73e803cf7c2269f3b81cf530/v1.c#L231-L260) 要求首包为 `location`。向该读取器发送时，对主令牌和每份 discharge 分别调用 `@codec.encode_v1(m, libmacaroons=true)`。若缺少位置，写出会在标识符前补入 `000elocation \n`。接收端看到的位置是 `Some(b"")`，签名和绑定不变。已有位置的令牌不受影响。若业务区分缺失与空值，应在签发时约定位置。默认写出保留该区别。

每包为四个 ASCII 十六进制数字、标签、一个空格、原始值和 LF。包长包括前缀本身。下图中 `<sig>` 代指原始签名字节，`\n` 代指一个 LF。

```text
0021location http://example.org/\n
0015identifier keyid\n
001dcid account = 3735928559\n
002fsignature <sig>\n
```

例如 `002f` 是 47，即 4 + 9 + 1 + 32 + 1。数据内部可含 LF、空格或 NUL，不能按行切分。根标识符之后，每个 `cid` 开始一组条件。`vid` 和 `cl` 各至多出现一次，读取时接受 `cid vid cl` 和 `cid cl vid`，写出时使用前者。孤立或重复的 `vid`、`cl` 均被拒绝。最后一个包必须是 32 字节原始签名。写出时将整个包序列编码为 Base64url，不加填充。

### v2 · 每个字段由类型、长度和值组成

版本固定为一个 `02`。字段类型和长度均为无符号 varint，低 7 位在先，最高位表示还有后续字节。例如长度 260 编为 `84 02`。字段类型和长度允许非最短 varint，但必须在十个字节内结束并能装入缓冲区索引。写出时总是选择最短形式。单字节 `00` 结束一节，不跟长度。下面左侧为十六进制，右侧为说明。

```text
02                                                        version
01 13 68 74 74 70 3a 2f 2f 65 78 61 6d 70 6c 65 2e 6f 72 67 2f   location
02 05 6b 65 79 69 64                                      identifier
00                                                        end header
02 14 61 63 63 6f 75 6e 74 20 3d 20 33 37 33 35 39 32 38 35 35 39   cid
00                                                        end caveat
00                                                        end caveats
06 20 f5 48 07 f6 dc 6e df 88 bf 0f 73 06 b3 82 25 62
      a3 62 53 3d bf 73 39 ba 61 76 5d a4 bd 25 9d 87    signature
```

第三方条件在当前节中依次写入可选位置、标识符、VID 和结束字节。没有任何条件时，头部结束字节后仍需要一个条件列表结束字节。解码在切片前检查剩余长度，拒绝越界、未知标签、字段乱序、重复字段和尾随数据。

### v2 JSON · 区分根版本和条件里的 VID

```json
{"v":2,"l":"http://example.org/","i":"keyid","c":[{"i":"account = 3735928559"}],"s64":"9UgH9txu34i_D3MGs4IlYqNiUz2_czm6YXZdpL0lnYc"}
```

根的 `v` 是版本。[格式文档](https://github.com/rescrv/libmacaroons/blob/ca0211d8633c270b73e803cf7c2269f3b81cf530/doc/format.txt) 写为 `"2"`，三份官方 JSON 样本均写为数字 `2`。读取时只接受这两种写法，写出采用样本形式。解析数字时保留原始字面量，避免将 `2.0000000000000001` 等输入舍入后误认为版本 `2`。默认模式下根对象必须包含版本、标识符、条件数组和签名。签名解码后必须为 32 字节。每个条件对象必须包含标识符。

文本字段必须能无损转换成 UTF-8。直接传入字符串时，无论孤立的 UTF-16 代理码元来自宿主字符串还是 JSON 转义，`decode_json` 都返回 `BadJson`。从字节读取时，`decode` 遇到无效的 UTF-8 文本返回 `BadText`。标识符等字段中的任意字节可用 Base64 或十六进制保留。解析不做 Unicode 规范化，验签按原始字节进行。

pymacaroons 0.13.0 的 v2 JSON 省略根版本，无条件时还会省略 `c`。通过 `@codec.decode_json(s, pymacaroons=true)` 或 `@codec.decode(data, pymacaroons=true)` 读取时，只有缺失的根 `v` 和 `c` 分别按 `2` 和 `[]` 处理。显式 `null`、非数组 `c`、版本 `2.0` 或 `2e0` 仍会报错。条件对象的 `v` 仍表示 VID。写出始终保留两个根字段。

同一标识符 `4f 75 3f 54` 的等价写法如下。每次只选一种。

| 表示 | JSON |
| --- | --- |
| UTF-8 | `{"i":"Ou?T"}` |
| 十六进制 | `{"ihex":"4f753F54"}` 或 `{"i16":"4F753f54"}` |
| 标准 Base64 | `{"i64":"T3U/VA=="}` 或 `{"i64":"T3U/VA"}` |
| URL 安全 Base64 | `{"i64":"T3U_VA=="}` 或 `{"i64":"T3U_VA"}` |

- 二进制字段包括根和条件的 `i`、条件内的 `v` 和根签名 `s`。文档规定了 `64` 后缀和十六进制的大小写规则，未给十六进制字段指定名字。本库约定写出 `hex` 后缀，读取也支持 `16`。可互操作的默认输出采用样本中的 UTF-8 与 Base64url 组合。
- `l` 通常为 Unicode 字符串。若二进制来源的位置字节无法表示为 UTF-8，本库用 `l64` 无损保留。与只识别字符串位置的服务交换时应提供 UTF-8 位置。
- 条件中的 `v` 表示 VID。文档末尾关于位置与 VID 的文字和二进制语法、README 第三方示例存在冲突。这里依照二进制语法保留位置与 VID，允许第三方凭证同时携带两者。位置仅是提示。编解码器保留 VID 原始数据，验证时必须通过 72 字节长度检查和认证解密。
- 重复键、同字段多种写法（即使值相同）、非法字符、错误填充、混用两套 Base64 特殊字符、奇数位十六进制、未知成员和错误类型均拒绝。解码后再编码可以改变字段表示，但不改变签名字节或条件顺序。

## 双向互操作范围

v2 文本封装等于对 `encode_v2` 的结果做一次 Base64url，写出时不带填充。读取允许标准 Base64 或 Base64url，填充可省略，不接受混用特殊字符、空白、非法尾位和多余填充。封装内仍要求版本字节 `02` 和完整记录。自动识别入口 `decode`、`decode_request` 保留原有三种格式，Base64 文本按 v1 处理。对来自已知 v2 文本通道的输入显式调用 `decode_v2_base64`。

[双向测试](../README.md#双向互操作测试)使用 pymacaroons 0.13.0。Python 和 MoonBit 各用独立随机 nonce 签发一张限时报表令牌，附一份第三方凭证，互相读取并验签。

| 测试路径 | Python 端 | MoonBit 端 |
| --- | --- | --- |
| v1 | `MACAROON_V1` 默认序列化 | `decode_v1`，写出启用 `libmacaroons=true` |
| v2 文本 | `MACAROON_V2` 默认序列化 | `decode_v2_base64` 与 `encode_v2_base64` |
| v2 JSON | `MACAROON_V2` 和 `JsonSerializer` | 仅对读取启用 `pymacaroons=true`，写出保留根版本 |

报表有效时间为第 100 秒至第 200 秒之前，证明凭证须在第 150 秒之前使用。第 149 秒允许正确绑定，拒绝未绑定及来自另一根签名的凭证。第 150 秒拒绝到期凭证。Python 侧以本次测试的固定请求事实判定，未实现通用策略解释器。结果只覆盖表中约定，不保证任意第三方实现都理解相同的业务条件。

## 参考数据许可

下列 BSD-3-Clause 声明适用于来自 libmacaroons 的参考测试数据。

```text
Copyright (c) 2014, Robert Escriva
All rights reserved.

Redistribution and use in source and binary forms, with or without modification,
are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright notice,
      this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright notice,
      this list of conditions and the following disclaimer in the documentation
      and/or other materials provided with the distribution.
    * Neither the name of this project nor the names of its contributors
      may be used to endorse or promote products derived from this software
      without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```
