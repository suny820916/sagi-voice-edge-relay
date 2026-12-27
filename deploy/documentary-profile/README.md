# SAGI VOICE V1.9.2 — 纪录片男声（参考音色）
该音色通过 GPT-SoVITS 模拟此前生成的虚构 SAGI 纪录片声线，**不是 ChatGPT Sound 原模型**。手机只有在已授权旁路报告实测参考配置可用，且每次返回专属 profile 响应头时才允许生成。无自动换声。新增一个引擎选项，不改变 Edge、原 GPT、字幕质检和重生成。

## 一次性 Windows 后端接入
- 使用私人交付的 `sagi_documentary_reference.wav`、`reference.txt`（期望原词：足球启蒙，不只是学会踢球，更要让孩子爱上足球。）两个文件放在本目录。本音频不放在公共 Git 仓库。实际听辨未验收，先确认参考文本与录音一致。
- 现有 GPT-SoVITS 继续在 127.0.0.1:9880，原 SAGI GPT Bridge 继续在 127.0.0.1:16468。双击 START_DOCUMENTARY.bat。通过真实 /tts 生成试听 WAV 以后，确认听感，再在本机输入此前访问码，启动仅监听本机 16469 的旁路。无额外 API 费用，本机运行。
- 旁路直接将旧接口转给 16468；新指定 profile 才调用本机 /tts。未通过连通测试、访问码错误和未知 profile 均不会回退别的音色。技术连通测试不代表音色一致或发音合格。
- 现有 SSH 隧道配置的远端绑定、端口、公钥、腾讯防火墙、Caddy 不改变。完成本机试听后，运行 `powershell -NoProfile -File .\SWITCH_DOCUMENTARY.ps1`（输入 YES），仅备份、更新现有 start-client.ps1 中的本机 BridgePort 并重连该隧道。已有启动脚本会重新写 ssh_config，因此只编辑 ssh_config 无法持久生效。若需恢复，执行同一脚本加 `-Rollback`。不修改远端监听、密钥或服务器配置。不要重复运行 install-server.sh。
- 腾讯端的一次性静态更新脚本仅备份并更新 index.html、sw.js、free-provider-adapters.mjs、voice-qa.mjs 四份文件。需管理员在确认本机旁路后部署，不修改 SSH/n8n/Caddy。手机使用原地址 https://voice.sagisports.cn，连接配置保持原访问码。出现“更新版本”时点击，再选 SAGI 纪录片男声。
- 注意：RTX 4060、GPT-SoVITS、原 Bridge、旁路和既有隧道均需保持运行，手机无需日常操作电脑。未验证目标 Windows/Tencent 服务，PowerShell 切换脚本也未在 Windows 实机执行。若原 Bridge 返回的 /api/engine-status 不是正常 JSON，旁路不会假装可用。iframe 中继没有专属响应头时也拒绝换声，应使用原同域手机入口。

部署阶段与 V1.9.1 QA 一起验收，尤其核对同一音色跨重生成，外部配音不能自动换成人声模型。
