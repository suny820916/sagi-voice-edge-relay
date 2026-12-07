# SAGI VOICE · GPT-SoVITS 接入说明

V1.9 把 GPT-SoVITS 作为独立正式引擎接入，不替换 V1.8 的 Edge 稳定链路。

## 原则

- Edge 是默认稳定引擎。
- GPT-SoVITS 必须显式选择；失败时不偷偷回退 Edge。
- 只有服务器地址和参考声线都配置后，手机端才允许选择 GPT-SoVITS。
- GPT-SoVITS 使用官方 POST /tts JSON 协议，返回 WAV。
- 手机端不保存服务器密钥或参考音频路径。

## GPT-SoVITS 服务端

服务器运行官方 api_v2.py，并通过 HTTPS 地址暴露，例如：https://voice.example.com

SAGI Worker 会请求：POST https://voice.example.com/tts

## Cloudflare Worker 必需变量

- GPT_SOVITS_URL：GPT-SoVITS 服务 HTTPS 根地址。
- GPT_SOVITS_REF_AUDIO_PATH：GPT-SoVITS 服务器本机可读取的默认参考音频路径。

建议同时配置：

- GPT_SOVITS_PROMPT_LANG=zh
- GPT_SOVITS_PROMPT_TEXT：默认参考音频对应文本。
- GPT_SOVITS_MODEL：界面显示的模型名称。
- GPT_SOVITS_TOKEN：如果反向代理启用了 Bearer 鉴权。
- GPT_SOVITS_TIMEOUT_MS=120000

## 可选足球导演参考声线

可以为不同导演风格准备独立参考音频：

- GPT_SOVITS_REF_AUDIO_PRO
- GPT_SOVITS_REF_AUDIO_GOAL
- GPT_SOVITS_REF_AUDIO_WARM

以及对应文本：

- GPT_SOVITS_PROMPT_TEXT_PRO
- GPT_SOVITS_PROMPT_TEXT_GOAL
- GPT_SOVITS_PROMPT_TEXT_WARM

未配置专项参考音频时会使用 GPT_SOVITS_REF_AUDIO_PATH。

## 当前状态

代码接入不等于模型已经上线。只有 /api/engine-status 返回 gpt_sovits_configured: true 时，手机版的 GPT-SoVITS 选项才会启用。
