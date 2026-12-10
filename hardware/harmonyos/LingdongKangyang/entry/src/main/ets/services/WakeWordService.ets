import { speechRecognizer } from '@kit.CoreSpeechKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { common, wantAgent, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PendingNav } from './PendingNav';

const DOMAIN = 0x1200;
const TAG = 'WakeWord';

/** 账号语言 → Core Speech Kit 识别语言。 */
const SPEECH_LANG: Record<string, string> = {
  'zh-CN': 'zh-CN', 'en': 'en-US', 'th-TH': 'th-TH', 'vi-VN': 'vi-VN',
  'id-ID': 'id-ID', 'ms-MY': 'ms-MY', 'fil-PH': 'fil-PH',
  'km-KH': 'km-KH', 'lo-LA': 'lo-LA', 'my-MM': 'my-MM'
};

/**
 * HarmonyOS 后台语音唤醒（对齐 Android WakeWordService 的核心行为）。
 *
 * - 用 Core Speech Kit 长时识别（online）持续监听麦克风；
 * - 识别文本包含用户自定义唤醒词（默认“你好小安”）→ 暂停监听、拉起 EntryAbility 并进入实时语音；
 * - 通过 ContinuousTask（AUDIO_RECORDING）在后台保活；麦克风权限由 EntryAbility/设置页申请；
 * - 实时语音/按住说话期间由页面调用 pause()，结束后 resume()，避免抢麦克风；
 * - 识别结束/出错自动重启，带退避，不因单次失败停摆。
 */
export class WakeWordService {
  private static shared: WakeWordService | null = null;

  private context: common.UIAbilityContext | null = null;
  private engine: speechRecognizer.SpeechRecognitionEngine | null = null;
  private sessionId: string = '';
  private wakeWord: string = '你好小安';
  private language: string = 'zh-CN';
  private running: boolean = false;
  private paused: boolean = false;
  private backgroundActive: boolean = false;
  private restartTimer: number = -1;
  private lastWakeAt: number = 0;

  private readonly listener: speechRecognizer.RecognitionListener = {
    onStart: (sessionId: string, eventMessage: string): void => {
    },
    onEvent: (sessionId: string, eventCode: number, eventMessage: string): void => {
    },
    onResult: (sessionId: string, result: speechRecognizer.SpeechRecognitionResult): void => {
      const text = result.result ?? '';
      if (text.length === 0) return;
      const heard = WakeWordService.normalize(text);
      const wake = WakeWordService.normalize(this.wakeWord);
      if (wake.length >= 2 && heard.indexOf(wake) >= 0) {
        this.trigger();
      }
    },
    onComplete: (sessionId: string, eventMessage: string): void => {
      this.scheduleRestart(700);
    },
    onError: (sessionId: string, errorCode: number, errorMessage: string): void => {
      hilog.warn(DOMAIN, TAG, 'recognizer error %{public}d: %{public}s', errorCode, errorMessage);
      this.scheduleRestart(1600);
    }
  };

  static async start(context: common.UIAbilityContext, wakeWord: string,
                     language: string = 'zh-CN'): Promise<void> {
    const service = WakeWordService.instance();
    service.context = context;
    service.wakeWord = (wakeWord || '你好小安').trim();
    service.language = SPEECH_LANG[language] || 'zh-CN';
    if (service.running) {
      if (service.paused) {
        service.paused = false;
        await service.startBackground();
        await service.begin();
      }
      return;
    }
    service.running = true;
    service.paused = false;
    hilog.info(DOMAIN, TAG, 'start wake word=%{public}s lang=%{public}s',
      service.wakeWord, service.language);
    await service.startBackground();
    await service.begin();
  }

  static pause(): void {
    const service = WakeWordService.shared;
    if (service === null || !service.running) return;
    service.paused = true;
    service.finishEngine();
    service.stopBackground();
    hilog.info(DOMAIN, TAG, 'paused for active voice session');
  }

  static resume(): void {
    const service = WakeWordService.shared;
    if (service === null || !service.running) return;
    service.paused = false;
    service.startBackground();
    service.begin();
    hilog.info(DOMAIN, TAG, 'resumed');
  }

  static stop(): void {
    const service = WakeWordService.shared;
    if (service === null) return;
    service.running = false;
    service.paused = false;
    service.clearRestart();
    service.finishEngine();
    service.stopBackground();
    WakeWordService.shared = null;
    hilog.info(DOMAIN, TAG, 'stopped');
  }

  static isRunning(): boolean {
    const service = WakeWordService.shared;
    return service !== null && service.running && !service.paused;
  }

  private static instance(): WakeWordService {
    if (WakeWordService.shared === null) {
      WakeWordService.shared = new WakeWordService();
    }
    return WakeWordService.shared;
  }

  private static normalize(value: string): string {
    return value.replace(/[\s，。,.!！?？、；;：:、"“”'‘’（）()\[\]【】]/g, '')
      .toLowerCase();
  }

  private async startBackground(): Promise<void> {
    if (this.backgroundActive || this.context === null) return;
    try {
      const info: wantAgent.WantAgentInfo = {
        wants: [{
          bundleName: 'com.lingdong.kangyang.voice',
          abilityName: 'EntryAbility'
        }],
        actionType: wantAgent.OperationType.START_ABILITY,
        requestCode: 1
      };
      const agent = await wantAgent.getWantAgent(info);
      await backgroundTaskManager.startBackgroundRunning(this.context,
        backgroundTaskManager.BackgroundMode.AUDIO_RECORDING, agent);
      this.backgroundActive = true;
      hilog.info(DOMAIN, TAG, 'continuous task started');
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'continuous task failed: %{public}s', JSON.stringify(error));
    }
  }

  private stopBackground(): void {
    if (!this.backgroundActive || this.context === null) return;
    this.backgroundActive = false;
    backgroundTaskManager.stopBackgroundRunning(this.context).catch((error: Error) => {
      hilog.warn(DOMAIN, TAG, 'stop continuous task failed: %{public}s', error.message);
    });
  }

  private async ensureEngine(): Promise<speechRecognizer.SpeechRecognitionEngine> {
    if (this.engine !== null) return this.engine;
    const params: speechRecognizer.CreateEngineParams = {
      language: this.language,
      online: 1,
      extraParams: { 'locate': 'CN', 'recognizerMode': 'long' }
    };
    this.engine = await speechRecognizer.createEngine(params);
    this.engine.setListener(this.listener);
    return this.engine;
  }

  private async begin(): Promise<void> {
    if (!this.running || this.paused) return;
    try {
      const engine = await this.ensureEngine();
      this.sessionId = `ld-wake-${Date.now()}`;
      const params: speechRecognizer.StartParams = {
        sessionId: this.sessionId,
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
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'start listening failed: %{public}s', JSON.stringify(error));
      this.scheduleRestart(2000);
    }
  }

  private finishEngine(): void {
    if (this.engine === null) return;
    try {
      if (this.sessionId.length > 0) {
        this.engine.finish(this.sessionId);
      }
    } catch (ignored) {
    }
    try {
      this.engine.shutdown();
    } catch (ignored) {
    }
    this.engine = null;
    this.sessionId = '';
  }

  private scheduleRestart(delayMs: number): void {
    if (!this.running || this.paused) return;
    this.clearRestart();
    this.restartTimer = setTimeout(() => {
      this.restartTimer = -1;
      this.begin();
    }, delayMs);
  }

  private clearRestart(): void {
    if (this.restartTimer >= 0) {
      clearTimeout(this.restartTimer);
      this.restartTimer = -1;
    }
  }

  /** 命中唤醒词：暂停监听并拉起实时语音，冷却 8 秒防重复。 */
  private trigger(): void {
    const now = Date.now();
    if (now - this.lastWakeAt < 8000) return;
    this.lastWakeAt = now;
    this.paused = true;
    this.clearRestart();
    this.finishEngine();
    this.stopBackground();
    hilog.info(DOMAIN, TAG, 'wake word matched, launching realtime voice');
    PendingNav.page = 'realtimeVoice';
    PendingNav.notify();
    if (this.context !== null) {
      const want: Want = {
        bundleName: 'com.lingdong.kangyang.voice',
        abilityName: 'EntryAbility',
        parameters: {
          dshPage: 'realtimeVoice',
          wake: '1'
        }
      };
      this.context.startAbility(want).catch((error: Error) => {
        hilog.warn(DOMAIN, TAG, 'startAbility failed: %{public}s', error.message);
      });
    }
  }
}
