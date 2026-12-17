from pathlib import Path

ROOT = Path.cwd()

router = ROOT / "src/services/sagiVoice/SagiCommandRouter.ts"
router.parent.mkdir(parents=True, exist_ok=True)
router.write_text(r"""import {Linking, Platform} from 'react-native';

export type SagiVoiceAction =
  | 'open_settings'
  | 'open_camera'
  | 'open_music';

export type SagiVoiceRoute = {
  action: SagiVoiceAction;
  label: string;
};

const normalize = (text: string): string =>
  text
    .trim()
    .toLowerCase()
    .replace(/[。！？!?，,.、:：;；]/g, '')
    .replace(/\s+/g, '');

export function matchSagiVoiceCommand(text: string): SagiVoiceRoute | null {
  const value = normalize(text);

  if (
    /^(请)?(打开|启动|进入)(一下)?(手机|系统)?设置$/.test(value) ||
    value === '设置打开'
  ) {
    return {action: 'open_settings', label: '手机设置'};
  }

  if (
    /^(请)?(打开|启动)(一下)?(手机|系统|原生)?相机$/.test(value) ||
    value === '打开照相机'
  ) {
    return {action: 'open_camera', label: '相机'};
  }

  if (
    /^(请)?(打开|启动|播放)(一下)?(手机)?(音乐|音乐播放器|pixelplayer|pixelplayerolx)$/.test(
      value,
    )
  ) {
    return {action: 'open_music', label: '音乐'};
  }

  return null;
}

const ANDROID_INTENTS: Record<SagiVoiceAction, string> = {
  open_settings: 'android.settings.SETTINGS',
  open_camera: 'android.media.action.STILL_IMAGE_CAMERA',
  open_music: 'android.intent.action.MUSIC_PLAYER',
};

export async function executeSagiVoiceCommand(
  action: SagiVoiceAction,
): Promise<boolean> {
  if (Platform.OS !== 'android') {
    return false;
  }

  try {
    await Linking.sendIntent(ANDROID_INTENTS[action]);
    return true;
  } catch (error) {
    console.warn('[SAGI VOICE] Android intent failed:', action, error);
    return false;
  }
}
""", encoding="utf-8")

hook = ROOT / "src/hooks/useChatSession.ts"
text = hook.read_text(encoding="utf-8")

import_marker = "import {LLAMARN_ERROR_PATTERNS} from '../utils/llamaRnErrors';\n"
import_block = """import {
  executeSagiVoiceCommand,
  matchSagiVoiceCommand,
} from '../services/sagiVoice/SagiCommandRouter';
"""
if "matchSagiVoiceCommand" not in text:
    if import_marker not in text:
        raise SystemExit("useChatSession import marker not found")
    text = text.replace(import_marker, import_marker + import_block, 1)

send_marker = """  const handleSendPress = async (
    message: MessageType.PartialText,
    opts: SendOptions = {},
  ): Promise<UndoneSend | undefined> => {
"""
command_block = """    // SAGI VOICE fixed commands bypass the LLM completely. This keeps phone
    // control fast and deterministic even with small local models.
    const sagiVoiceRoute = matchSagiVoiceCommand(message.text);
    if (sagiVoiceRoute) {
      const confirmation = systemRow(
        `SAGI VOICE · 正在打开${sagiVoiceRoute.label}`,
        {
          sagiVoiceCommand: sagiVoiceRoute.action,
          ...(opts.spoken ? {spoken: true} : {}),
        },
      );
      await addMessage(confirmation);
      opts.onTurnCreated?.(confirmation.id);
      const opened = await executeSagiVoiceCommand(sagiVoiceRoute.action);
      if (!opened) {
        await addSystemMessage(
          `SAGI VOICE · 无法打开${sagiVoiceRoute.label}`,
        );
      }
      return;
    }

"""
if "SAGI VOICE fixed commands bypass the LLM" not in text:
    if send_marker not in text:
        raise SystemExit("useChatSession handleSendPress marker not found")
    text = text.replace(send_marker, send_marker + command_block, 1)

hook.write_text(text, encoding="utf-8")

gradle = ROOT / "android/app/build.gradle"
text = gradle.read_text(encoding="utf-8")
if 'applicationId "com.sagi.voice"' not in text:
    if 'applicationId "com.pocketpalai"' not in text:
        raise SystemExit("PocketPal applicationId marker not found")
    text = text.replace(
        'applicationId "com.pocketpalai"',
        'applicationId "com.sagi.voice"',
        1,
    )
text = text.replace(
    'versionName "1.25.1"',
    'versionName "1.25.1-sagi-voice-v0.1"',
    1,
)
# Find X6 is arm64. Building only the target ABI cuts native llama/whisper
# compilation time and avoids shipping an unnecessary x86_64 payload.
text = text.replace(
    'abiFilters "arm64-v8a", "x86_64"',
    'abiFilters "arm64-v8a"',
    1,
)
gradle.write_text(text, encoding="utf-8")

strings = ROOT / "android/app/src/main/res/values/strings.xml"
text = strings.read_text(encoding="utf-8")
text = text.replace(
    '<string name="app_name">PocketPal</string>',
    '<string name="app_name">SAGI VOICE</string>',
    1,
)
strings.write_text(text, encoding="utf-8")

print("SAGI VOICE V0.1 overlay applied")
