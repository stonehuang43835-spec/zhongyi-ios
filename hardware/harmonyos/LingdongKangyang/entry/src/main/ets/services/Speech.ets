import { speechRecognizer } from '@kit.CoreSpeechKit';

const SPEECH_LANG: Record<string, string> = {
  'zh-CN': 'zh-CN', 'en': 'en-US', 'th-TH': 'th-TH', 'vi-VN': 'vi-VN',
  'id-ID': 'id-ID', 'ms-MY': 'ms-MY', 'fil-PH': 'fil-PH',
  'km-KH': 'km-KH', 'lo-LA': 'lo-LA', 'my-MM': 'my-MM'
};

/**
 * 实时语音转文字（HarmonyOS Core Speech Kit）。
 * 只负责麦克风录音识别；权限由页面申请。
 */
export class SpeechInput {
  private static engine: speechRecognizer.SpeechRecognitionEngine | null = null;
  private static sessionId: string = '';
  private static language: string = 'zh-CN';

  /** 切换语音识别语言；切换后重建引擎。 */
  static setLanguage(code: string): void {
    const next = SPEECH_LANG[code] || 'zh-CN';
    if (next === SpeechInput.language) return;
    SpeechInput.release();
    SpeechInput.language = next;
  }

  private static async ensureEngine(): Promise<speechRecognizer.SpeechRecognitionEngine> {
    if (SpeechInput.engine) return SpeechInput.engine;
    const params: speechRecognizer.CreateEngineParams = {
      language: SpeechInput.language,
      online: 1,
      extraParams: { 'locate': 'CN', 'recognizerMode': 'long' }
    };
    SpeechInput.engine = await speechRecognizer.createEngine(params);
    return SpeechInput.engine;
  }

  static async start(
    onText: (text: string) => void,
    onError: (message: string) => void
  ): Promise<void> {
    const engine = await SpeechInput.ensureEngine();
    SpeechInput.sessionId = `ldchat-${Date.now()}`;
    const listener: speechRecognizer.RecognitionListener = {
      onStart(sessionId: string, eventMessage: string): void {
      },
      onEvent(sessionId: string, eventCode: number, eventMessage: string): void {
      },
      onResult(sessionId: string, result: speechRecognizer.SpeechRecognitionResult): void {
        const text = result.result ?? '';
        if (text.length > 0) onText(text);
      },
      onComplete(sessionId: string, eventMessage: string): void {
      },
      onError(sessionId: string, errorCode: number, errorMessage: string): void {
        onError(`语音识别失败（${errorCode}）：${errorMessage}`);
      }
    };
    engine.setListener(listener);
    const params: speechRecognizer.StartParams = {
      sessionId: SpeechInput.sessionId,
      audioInfo: {
        audioType: 'pcm',
        sampleRate: 16000,
        soundChannel: 1,
        sampleBit: 16
      },
      extraParams: {
        'recognitionMode': 0,
        'maxAudioDuration': 60000
      }
    };
    engine.startListening(params);
  }

  static stop(): void {
    if (SpeechInput.engine && SpeechInput.sessionId.length > 0) {
      try {
        SpeechInput.engine.finish(SpeechInput.sessionId);
      } catch (ignored) {
      }
    }
  }

  static release(): void {
    SpeechInput.stop();
    if (SpeechInput.engine) {
      try {
        SpeechInput.engine.shutdown();
      } catch (ignored) {
      }
      SpeechInput.engine = null;
    }
    SpeechInput.sessionId = '';
  }
}
