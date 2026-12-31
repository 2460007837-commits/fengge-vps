# 峰哥 VPS

用 Codex 或 Claude Code 在自己管理的 Debian / Ubuntu VPS 上部署服务，配置客户端并检查运行状态。

[服务器 Skill](skills/fengge-vps/SKILL.md) · [电脑设置 Skill](skills/fengge-computer/SKILL.md) · [设计说明](skills/fengge-vps/references/design.md) · [故障排查](skills/fengge-vps/references/troubleshooting.md)

> 在全新 VPS 上使用。部署会改动 SSH、防火墙和服务配置。先核对目标服务器，保留服务商控制台的登录方式，避免误操作。已有同方案部署请使用下方的维护流程。

**海外出差前，把工作要用的网络先配好、试一遍。** 租一台服务器（VPS），可以让 Codex 帮你配置。住处有能上网的网口、允许接自己的路由器时，带上 R4S 和无线路由器。电脑和手机连自己的 Wi-Fi 就能共用一套规则。只有酒店 Wi-Fi 或手机流量时，提前在随身设备上配好备用连接。

## 配好之后你有什么

- **一条自己的线路**：电脑、手机、路由器都能用。有主、备两个节点，一个连不上自动换另一个。
- **订阅自带分流规则**。R4S 按规则决定哪些网站用住处的网络直连，哪些通过你的服务器访问。
- **CLIProxyAPI**：自己的 API 接口和管理后台，会自动更新到最新版。
  - 仅连接允许此种接入方式的服务和账号。请核对服务商的最新使用条款，勿将 Claude 订阅账号接入 CLIProxyAPI。
- **安全**：服务器只能用你电脑上的密钥登录；用正规 HTTPS 证书，打开不会报"不安全"。
- **基本不用管**：证书、规则、CLIProxyAPI 自动更新，配置每天自动备份。

## 使用本地压缩包

将 `fengge-vps.zip` 解压到电脑上。如直接从 GitHub 下载 ZIP，请先把解压后的 `fengge-vps-main` 文件夹改名为 `fengge-vps`。直接告诉 AI 项目文件夹的完整路径，要求只读取这份本地项目，跳过下载。手动安装时在 `fengge-vps` 的上一级文件夹打开终端，跳过 `git clone`，从创建目录的命令开始。更新时用新版压缩包重新解压，替换安装目录里的同名 Skill。

## 四步用起来

### 1. 在电脑上装 Codex

Codex 是 OpenAI 出的 AI 应用，用 ChatGPT 付费账号登录。装在**你自己的电脑上**，不是服务器上。

- **新手**：装桌面版。Windows 在「Microsoft Store」（微软商店）搜 **Codex** 安装；Mac 到 [Codex 官网](https://openai.com/codex/) 下载。打开后用 ChatGPT 账号登录。
- **老手**：用命令行版 [Codex](https://github.com/openai/codex)。已经装好的，在终端里运行 `codex`，直接对话就行。

没有 ChatGPT 账号也能做，[教程网站](https://vps.xiaoxiaodong.ai/guide/3-deploy/) 第 3 步有「自己照着敲」的路线。

### 2. 买一台服务器

准备一台有独立公网 IPv4 的新 VPS。使用 Ubuntu 22.04 及以上或 Debian 12 及以上。机房、流量、内存和计费周期请按实际需求选择。

若选用 **Ubuntu 24.04**，搬瓦工下单时选不了，开通后在 KiwiVM 后台重装一次（[怎么换](https://vps.xiaoxiaodong.ai/guide/2-buy-server/#把系统换成-ubuntu)），重装后用新的 root 密码。然后在后台记下三样东西：**服务器 IP、root 密码（或密钥文件）、SSH 端口**。搬瓦工再记下 **VEID 和 API Key**（在 KiwiVM 左侧菜单的「API」页，[怎么找](https://vps.xiaoxiaodong.ai/howto/traffic-and-ip/)），客户端显示的流量就和后台一致。

买完不用登录服务器，也不用在上面装任何东西，下一步交给 Codex。

### 3. 让 Codex 配置

打开第 1 步装好的 Codex（其他能在电脑上执行命令的 AI 工具也行）。复制下面这段话，填好后发给它：

```text
请按「峰哥 VPS」方案配置我新买的服务器。
只操作下方指定的 VPS，不要访问或登录我的软路由，不要索取软路由密码或备份。

方案地址：https://github.com/2460007837-commits/fengge-vps
请先把这个项目下载到本机，完整阅读 skills/fengge-vps/SKILL.md，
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

- 软路由用的 **OpenClash / Mihomo (Clash YAML)** 订阅地址和 iPhone、v2rayN 用的 **Shadowrocket** 订阅地址。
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

以后对 AI 说"用 fengge-vps 帮我配置新买的服务器"就行，它会自己问你要服务器信息。也可以说“用峰哥 VPS 帮我配置新买的服务器”。想把电脑调到检测站 100 分，就说"用 fengge-computer 帮我把电脑调到 100 分"（测试中）。

</details>

### 4. 用 R4S 软路由上网

**先把自己的 YAML 文件下载到电脑。** 打开桌面的「订阅和账号」，复制 OpenClash 那一行的网址，粘贴到浏览器地址栏，按回车。[看图下载或找回文件](https://vps.xiaoxiaodong.ai/guide/3-deploy/#怎么获取-yaml-文件)。

- **[安装系统](https://vps.xiaoxiaodong.ai/howto/r4s/)**。下载[两个配套文件](https://vps.xiaoxiaodong.ai/howto/r4s/#r4s-downloads)。解压 `R4S.zip`，用 Etcher 把 `R4S.img` 写入一张可以清空的 TF 卡。
- **自己登录，导入配套设置**。先停止能操作电脑或浏览器的 AI 任务。不要授权 AI 登录路由器或接管已登录的后台。WAN 保持断开，用电脑临时接 R4S 的 LAN 口。登录后，在「恢复配置」上传未解压的 `R4S-setup.tar.gz`。设置包只用于刚装好配套系统的 NanoPi R4S。重启确认后退出后台。
- **接入设备**。把刚才接电脑的那头网线改插自己无线路由器的 WAN 口。先在家试接。R4S 的 WAN 接主路由器的 LAN，自己的无线路由器先只连电脑。[按住处的条件选接法](https://vps.xiaoxiaodong.ai/howto/r4s/#5-在住处接好网线)。
- **[上传 YAML，启用 OpenClash](https://vps.xiaoxiaodong.ai/howto/openclash/)**。自己登录 R4S，打开「服务 → OpenClash」，点「添加配置 → 上传文件」。选自己的 `.yaml` 文件，点「添加配置」，再点「切换并启用」。看到绿色「运行中」后，到「系统 → 管理权 → 路由器密码」改好 R4S 的登录密码。退出后用新密码登录一次，再退出后台。关掉其他代理，核对出口 IP。
- **[用电脑试试 ChatGPT](https://vps.xiaoxiaodong.ai/howto/r4s/#r4s-chatgpt)**。退出电脑上的代理软件，关掉浏览器代理扩展，断开个人 VPN。发一句「你好」。打不开或收不到回复，就在 R4S 后台点「系统 → 重启 → 执行重启」，重启一次软路由。等 OpenClash 显示「运行中」再试。能正常对话后，建议彻底卸载电脑上的 Clash Verge Rev 等个人代理软件，删除浏览器里的代理扩展。保留 R4S 上的 OpenClash。

**从旧教程换过来？** 本项目不再推荐 Clash Verge Rev。旧文件里带 OpenClash 的那行订阅网址可以沿用，不用重装 VPS。接好 R4S 后，关掉电脑上旧的系统代理和 TUN，再测出口 IP。

没有可用网口或没带软路由时，按[单台设备连接教程](https://vps.xiaoxiaodong.ai/guide/4-clients/#没有可用网口怎么办)操作。

导入后打开[网络自检](https://check.xiaoxiaodong.ai/)，十几秒查完你的网络像不像一个洛杉矶本地用户，满分 100 分。最要紧的是没有泄露：「DNS 没有泄露，且能查到 IP」「WebRTC 没有泄露，且能查到 IP」两项都拿到分（WebRTC 电脑上看）。

**没到 100 分，又不想自己改？（测试中）** 先通过软路由或客户端连上线路，再把下面这段话发给电脑上的 Codex。它会列出需要调整的时区、浏览器语言和 IPv6 设置，等你同意后再改，最后到检测站复查。

```text
请按「峰哥 VPS」方案，把我这台电脑调到网络自检 100 分。

方案地址：https://github.com/2460007837-commits/fengge-vps
请先把这个项目下载到本机，完整阅读 skills/fengge-computer/SKILL.md，
严格按里面的步骤和规则，用项目里的脚本检查和修改。
改任何设置之前，先把要改的清单告诉我，等我同意。
如果你不能在我的电脑上执行命令，请直接告诉我，不要让我一条条手动敲命令。
```

更多设置见[用 R4S 软路由上网](./docs/客户端与使用建议.md)。

## 出差前的建议

- **出发前配好，并测试一遍**。到了网络受限的地方，下载项目、打开 AI 工具都可能变困难。
- 给要带出门的设备配好单独连接。断开家里的 Wi-Fi，用手机流量或热点确认两个节点都能连。
- 同一台服务器，换个地方、换家运营商，速度可能不一样，这很正常。哪里连不上，先换个网络试试（酒店 Wi-Fi、手机流量、换运营商）；都不行的话，多半是这个 IP 在当地被限制了，找服务商换个新 IP 就好。
- 线路只给自己和家人用，不要分享给别人。

## 以后要检查服务器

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

## 版本与许可

此版本保留原部署流程、验证步骤及服务配置。主机中的 `xxd-vps` 目录、命令和服务名沿用原约定，便于复核已部署的服务器。图文教程、网络自检和固件下载由外部站点提供。

基于 [MIT 许可](./LICENSE) 发布。上游版本为 `8721926e9797a014b6ec0402b864b8489d5d986f`。
