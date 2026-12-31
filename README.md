# 峰哥 VPS

在自己的 Debian 或 Ubuntu 服务器上部署服务，按设备选择客户端，连接后检查网络和服务状态。可使用 Codex 或 Claude Code 完成部署。

[服务器部署](skills/fengge-vps/SKILL.md) · [客户端配置](docs/客户端与使用建议.md) · [电脑自检](skills/fengge-computer/SKILL.md) · [服务架构](skills/fengge-vps/references/design.md) · [故障排查](skills/fengge-vps/references/troubleshooting.md)

> 在全新 VPS 上使用。部署会改动 SSH、防火墙和服务配置。先核对目标服务器，保留服务商控制台的登录方式，避免误操作。已有同方案部署请使用下方的维护流程。

**已拿到「订阅和账号」文件？** 直接打开[电脑和手机连接指南](docs/客户端与使用建议.md)。每台设备单独导入订阅，切换 Wi-Fi 或手机流量后仍可使用同一份配置。

## 部署后可以使用什么

- **电脑和手机连接**。Clash Verge Rev 和 FlClash 可导入带分流规则的 Clash YAML，自动切换主用和备用节点。Shadowrocket 和 v2rayN 使用另一行节点订阅。
- **SSH 密钥登录**。确认密钥可用后关闭密码登录，保留服务商的控制台登录方式，方便紧急恢复。
- **CLIProxyAPI 管理中心**。新部署不包含上游账号，需要使用接口时再配置。仅连接允许此种接入方式的服务和账号，请核对服务商的最新使用条款，勿将 Claude 订阅账号接入 CLIProxyAPI。
- **日常维护**。脚本配置证书续期、规则刷新、CLIProxyAPI 更新和每日备份。3x-ui 和 Xray 保持固定版本。

## 使用本地压缩包

将 `fengge-vps.zip` 解压到电脑上。如直接从 GitHub 下载 ZIP，请先把解压后的 `fengge-vps-main` 文件夹改名为 `fengge-vps`。直接告诉 AI 项目文件夹的完整路径，要求只读取这份本地项目，跳过下载。手动安装时在 `fengge-vps` 的上一级文件夹打开终端，跳过 `git clone`，从创建目录的命令开始。更新时用新版压缩包重新解压，替换安装目录里的同名 Skill。

## 四步用起来

### 1. 在电脑上装 Codex

Codex 是 OpenAI 出的 AI 应用，用 ChatGPT 付费账号登录。装在**你自己的电脑上**，不是服务器上。

- **新手**：装桌面版。Windows 在「Microsoft Store」（微软商店）搜 **Codex** 安装；Mac 到 [Codex 官网](https://openai.com/codex/) 下载。打开后用 ChatGPT 账号登录。
- **老手**：用命令行版 [Codex](https://github.com/openai/codex)。已经装好的，在终端里运行 `codex`，直接对话就行。

也可以使用能在本机执行命令的 Claude Code。手动操作可参照[服务器配置步骤](skills/fengge-vps/SKILL.md)，逐项替换命令中的示例参数。

### 2. 买一台服务器

准备一台有独立公网 IPv4 的新 VPS。使用 Ubuntu 22.04 及以上或 Debian 12 及以上。机房、流量、内存和计费周期请按实际需求选择。

如果新服务器的系统不受支持，先在服务商控制台选择兼容版本。**重装会覆盖服务器数据**。已有数据时请先备份，确认目标和备份无误后再继续。搬瓦工用户可在 KiwiVM 的 Install new OS 中选择系统，具体选项见[系统与登录排查](skills/fengge-vps/references/troubleshooting.md)。

在本机保管好服务器 IP、SSH 端口、初始密码或登录密钥。搬瓦工的 VEID 和 API Key 仅在选用官方流量统计时需要，可在 KiwiVM 的 API 页面查看。

买完不用登录服务器，也不用在上面装任何东西，下一步交给 Codex。

### 3. 让 Codex 配置

打开第 1 步装好的 Codex（其他能在电脑上执行命令的 AI 工具也行）。复制下面这段话，填好后发给它：

```text
请按「峰哥 VPS」方案配置我新买的服务器。
只操作下方指定的 VPS。不要在聊天中索取或显示实际密码、私钥、API Key 和订阅地址。

方案地址：https://github.com/2460007837-commits/fengge-vps
请使用我指定的本地目录，若未提供目录就先下载项目。完整阅读 skills/fengge-vps/SKILL.md，
严格按里面的步骤和规则，用项目里的脚本完成部署和验收。
如果你不能在我的电脑上执行命令，请直接告诉我，不要让我一条条手动敲命令。

我的服务器：
- IP：
- 登录方式：初始密码（请让我自己输入，不要让我发在聊天里）
- SSH 用户名和端口：默认
- 以后想用这个名字登录：bwg
- 搬瓦工官方流量统计（可选）：暂不启用。如需启用，我会在本机单独提供密钥文件。
```

要改的地方：

- **IP**：填后台看到的服务器 IP。
- **登录方式**：如果服务商给的是密钥文件，改成 `密钥文件：文件路径`（zip 也行）。
- **名字**：`bwg` 换成你想要的名字，以后输入 `ssh 这个名字` 就能登录服务器。
- **搬瓦工**：可选填 VEID 和仅本人可读的临时密钥文件路径，供客户端读取官方流量统计。脚本会删除临时文件，请勿使用唯一的密钥副本。不要把 API Key 发到聊天里。其他服务商可删除这一行，默认按每月 1000G 显示。

用户名和端口不是 root / 22 的，把"默认"改成实际值。

接下来等 AI 跑完，一般十几分钟。中间电脑上会弹出一个密码框，在里面输入一次服务器密码，**密码不要发在聊天里**。配好后服务器会关掉密码登录，以后只能从你持有相应密钥的设备登录。

AI 下载不了项目时，手动[下载 ZIP](https://github.com/2460007837-commits/fengge-vps/archive/refs/heads/main.zip) 解压，然后在那段话里加一句"项目已经在：文件夹路径"。

完成后，桌面上会多一个文件 `我的服务器-你的名字-订阅和账号.md`，里面有：

- Clash Verge Rev 和 FlClash 用的 **Clash YAML** 订阅地址，以及 iPhone、iPad 和 v2rayN 用的 **Shadowrocket** 节点订阅地址。
- 3x-ui 面板的地址、账号、密码；
- CLIProxyAPI 管理后台地址、登录 Key、API 地址和 API Key。

<details>
<summary>经常配服务器？可以装成 skill，以后一句话调用</summary>

在终端执行一次：

```bash
git clone https://github.com/2460007837-commits/fengge-vps.git
mkdir -p ~/.claude/skills ~/.codex/skills
cp -R fengge-vps/skills/fengge-vps ~/.claude/skills/
cp -R fengge-vps/skills/fengge-vps ~/.codex/skills/
cp -R fengge-vps/skills/fengge-computer ~/.claude/skills/
cp -R fengge-vps/skills/fengge-computer ~/.codex/skills/
```

完成后重启 AI 助手。部署时可说「用峰哥 VPS 帮我配置新买的服务器」。排查本机网络时可说「用 fengge-computer 检查电脑网络，只检查，修改前先征得我的同意」。

</details>

### 4. 在电脑和手机上连接

打开本机的「订阅和账号」文件。**每台设备只需选下面一行**，完整网址请只粘贴到对应客户端。

| 设备 | 客户端 | 复制哪一行 |
| --- | --- | --- |
| Windows、macOS、Linux | Clash Verge Rev | Clash YAML |
| iPhone、iPad | Shadowrocket | Shadowrocket |
| 安卓 | FlClash | Clash YAML |
| 电脑备选 | v2rayN | Shadowrocket |

以电脑为例，在 Clash Verge Rev 的「订阅」页导入网址，选中新配置。选择「规则」模式，在「代理」中确认 `PROXY-代理` 使用 `AUTO-自动切换`，再打开「系统代理」。访问一个应当通过 VPS 的网页，在客户端的「连接」中核对实际命中的规则和节点。

手机请按[设备连接指南](docs/客户端与使用建议.md)操作。核对浏览器和应用是否按预期连接时，请参阅[出口、DNS 与 WebRTC 排查](docs/Clash-Verge-WebRTC泄露修复手册.md)。

## 检查连接与换机

先在同一台设备、同一网络打开[峰哥网络自检](https://fengge-check.momo9981.chatgpt.site/)，再按需复核。

| 要核对的内容 | 检测入口 | 如何判断 |
| --- | --- | --- |
| Claude | [峰哥连接检查](https://fengge-check.momo9981.chatgpt.site/?mode=claude) · [Net.Coffee 第三方检测](https://ip.net.coffee/claude/) | 先看两个页面显示的出口是否相同，再比较标记。风险分无法预测账号状态。 |
| 名称解析与实时通信 | [DNS](https://fengge-check.momo9981.chatgpt.site/?mode=dns) · [WebRTC](https://fengge-check.momo9981.chatgpt.site/?mode=webrtc) | 对比解析器、浏览器公网候选和网页出口。未取得候选时先检查浏览器策略和网络。 |
| 个人服务器 | [国内三网与海外节点](https://fengge-check.momo9981.chatgpt.site/?mode=fromcn) | 只测试自己管理的公网地址。目标和结果会公开，TCP 443 有响应仅说明该端口可达。 |
| 更换电脑 | [换机恢复清单](https://fengge-check.momo9981.chatgpt.site/howto/restore/) | 先加密备份订阅、SSH 密钥、个人规则与客户端设置。新机通过验证前保留旧机。 |

第三方页面会接收浏览器请求。请勿在检测页粘贴订阅、密码、SSH 私钥或 API Key。

## 出差前的建议

- **出发前配好，并测试一遍**。到了网络受限的地方，下载项目、打开 AI 工具都可能变困难。
- 给要带出门的设备配好单独连接。断开家里的 Wi-Fi，用手机流量或热点确认两个节点都能连。
- 如果只能在某个网络上使用，请分别检查本地网络、客户端连接记录和 VPS 运行状态。记录脱敏后的错误提示，按[故障排查](skills/fengge-vps/references/troubleshooting.md)定位。
- 线路只给自己和家人用，不要分享给别人。

## 以后要检查服务器

已有 SSH 别名时，在本仓库根目录执行以下命令，将 `bwg` 换成自己的别名。

```bash
bash skills/fengge-vps/scripts/local/remote.sh bwg check
```

此命令只检查服务、监听端口、定时器、证书和备份。无需上传或替换部署工具。初装的完整验收和日常只读检查分开使用。旧服务器继续使用现有配置，换电脑无需重新部署。重新导出账号文件时会保留同名旧文件，并给新文件添加编号。

把下面这段发给 AI（`bwg` 换成你的名字）：

```text
请按「峰哥 VPS」方案检查我的服务器：ssh bwg

方案地址：https://github.com/2460007837-commits/fengge-vps
请下载项目，阅读 skills/fengge-vps/SKILL.md 的"以后的复核和维护"部分，
先只做检查，把没通过的项目和原因告诉我，我同意后再修。
不要在聊天里显示密码、订阅地址或 Key。
```

遇到问题先看 [常见问题](./skills/fengge-vps/references/troubleshooting.md)。想了解每个设计的原因，看 [方案详解](./skills/fengge-vps/references/design.md)。

## 隐私

- 项目里没有任何真实服务器的信息。
- 每台服务器的密码、密钥、订阅地址、Key 都是部署时新生成的，只保存在服务器和你自己的电脑上，AI 不会在聊天里显示。
- 登录信息文件、订阅地址和 Key 不要发群、截图或上传。
- 发现安全问题请看 [SECURITY.md](./SECURITY.md)。
