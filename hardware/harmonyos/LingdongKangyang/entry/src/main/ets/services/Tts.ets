import { textToSpeech } from '@kit.CoreSpeechKit';

/**
 * HarmonyOS 文本转语音（CoreSpeechKit TTS）。
 * 按账号语言映射系统音色；当前语言无音色时回退 zh-CN，并在设置页说明。
 */
export class Tts {
  private static engine: textToSpeech.TextToSpeechEngine | null = null;
  private static fallback: boolean = false;
  private static cloudHandler: ((text: string, language: string) => Promise<boolean>) | null = null;
  private static cloudStopper: (() => void) | null = null;

  static setCloudHandler(handler: (text: string, language: string) => Promise<boolean>): void {
    Tts.cloudHandler = handler;
  }

  static setCloudStopHandler(handler: () => void): void {
    Tts.cloudStopper = handler;
  }

  static lastFallback(): boolean {
    return Tts.fallback;
  }

  static mapLanguage(language: string): string {
    if (language.startsWith('zh')) return 'zh-CN';
    if (language.startsWith('en')) return 'en-US';
    if (language.startsWith('th')) return 'th-TH';
    if (language.startsWith('vi')) return 'vi-VN';
    if (language.startsWith('id')) return 'id-ID';
    if (language.startsWith('ms')) return 'ms-MY';
    if (language.startsWith('fil')) return 'fil-PH';
    if (language.startsWith('km')) return 'km-KH';
    if (language.startsWith('lo')) return 'lo-LA';
    if (language.startsWith('my')) return 'my-MM';
    return 'zh-CN';
  }

  private static async speakOnce(text: string, language: string): Promise<boolean> {
    try {
      Tts.release();
      const params: textToSpeech.CreateEngineParams = {
        language: language,
        person: 0,
        online: 1
      };
      Tts.engine = await textToSpeech.createEngine(params);
      const listener: textToSpeech.SpeakListener = {
        onStart: (requestId: string, response: textToSpeech.StartResponse) => {
        },
        onComplete: (requestId: string, response: textToSpeech.CompleteResponse) => {
          Tts.release();
        },
        onStop: (requestId: string, response: textToSpeech.StopResponse) => {
        },
        onError: (requestId: string, errorCode: number, errorMessage: string) => {
          Tts.release();
        }
      };
      Tts.engine.setListener(listener);
      const speakParams: textToSpeech.SpeakParams = {
        requestId: `ld-tts-${Date.now()}`
      };
      Tts.engine.speak(text, speakParams);
      return true;
    } catch (e) {
      Tts.release();
      return false;
    }
  }

  static async speak(text: string, language: string): Promise<boolean> {
    if (text.trim().length === 0) return false;
    Tts.fallback = false;
    if (Tts.cloudHandler !== null) {
      try {
        const cloud = await Tts.cloudHandler(text, language);
        if (cloud) return true;
      } catch (e) {
        // 云端失败继续系统音色
      }
    }
    const mapped = Tts.mapLanguage(language);
    const ok = await Tts.speakOnce(text, mapped);
    if (ok) return true;
    if (mapped !== 'zh-CN') {
      Tts.fallback = true;
      return await Tts.speakOnce(text, 'zh-CN');
    }
    return false;
  }

  static stop(): void {
    if (Tts.cloudStopper !== null) {
      try {
        Tts.cloudStopper();
      } catch (e) {
        // ignore
      }
    }
    if (Tts.engine !== null) {
      try {
        Tts.engine.stop();
      } catch (e) {
        // ignore
      }
    }
  }

  private static release(): void {
    if (Tts.engine !== null) {
      try {
        Tts.engine.shutdown();
      } catch (e) {
        // ignore
      }
      Tts.engine = null;
    }
  }
}
