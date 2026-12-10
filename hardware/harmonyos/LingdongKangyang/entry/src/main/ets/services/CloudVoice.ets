import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { media } from '@kit.MediaKit';
import { preferences } from '@kit.ArkData';
import { ApiClient } from './Api';

/**
 * 云端音色播放 + 常用语离线缓存。
 * - 在线：按账号 voice_id 请求 /voice/tts，播放腾讯云 mp3。
 * - 离线：优先播放已缓存的常用语；没有缓存则由 Tts 回退系统离线音色。
 */
export class CloudVoice {
  private static ctx: common.UIAbilityContext | null = null;
  private static api: ApiClient | null = null;
  private static player: media.AVPlayer | null = null;
  private static voiceId: string = '';
  private static offlinePreferred: boolean = false;
  private static initialized: boolean = false;

  static init(context: common.UIAbilityContext, api: ApiClient): void {
    CloudVoice.ctx = context;
    CloudVoice.api = api;
    if (!CloudVoice.initialized) {
      CloudVoice.initialized = true;
      CloudVoice.restoreOffline();
    }
  }

  static setVoiceId(voiceId: string): void {
    CloudVoice.voiceId = voiceId;
  }

  static getVoiceId(): string {
    return CloudVoice.voiceId;
  }

  static isOfflinePreferred(): boolean {
    return CloudVoice.offlinePreferred;
  }

  static async setOfflinePreferred(value: boolean): Promise<void> {
    CloudVoice.offlinePreferred = value;
    try {
      const store = await preferences.getPreferences(CloudVoice.ctx!, 'voice_robot');
      await store.put('offline_preferred', value);
      await store.flush();
    } catch (e) {
      // ignore
    }
  }

  private static async restoreOffline(): Promise<void> {
    try {
      const store = await preferences.getPreferences(CloudVoice.ctx!, 'voice_robot');
      CloudVoice.offlinePreferred = await store.get('offline_preferred', false) as boolean;
    } catch (e) {
      CloudVoice.offlinePreferred = false;
    }
  }

  private static cacheDir(): string {
    const dir = CloudVoice.ctx!.filesDir + '/cloud_voice';
    try {
      if (!fileIo.accessSync(dir)) {
        fileIo.mkdirSync(dir);
      }
    } catch (e) {
      // ignore
    }
    return dir;
  }

  private static hash(text: string): string {
    let value = 5381;
    for (let i = 0; i < text.length; i++) {
      value = ((value << 5) + value + text.charCodeAt(i)) | 0;
    }
    return Math.abs(value).toString(16);
  }

  private static fileOf(text: string): string {
    const key = CloudVoice.hash(`${CloudVoice.voiceId}|${text}`);
    return `${CloudVoice.cacheDir()}/${key}.mp3`;
  }

  static hasCached(text: string): boolean {
    try {
      return fileIo.accessSync(CloudVoice.fileOf(text));
    } catch (e) {
      return false;
    }
  }

  static async ensureCached(text: string): Promise<string | null> {
    if (CloudVoice.api === null || CloudVoice.ctx === null || text.trim().length === 0) return null;
    const path = CloudVoice.fileOf(text);
    try {
      if (fileIo.accessSync(path)) return path;
    } catch (e) {
      // not cached
    }
    if (CloudVoice.offlinePreferred) return null;
    try {
      const data = await CloudVoice.api.cloudTts(text, 0.95);
      if (data.byteLength < 512) return null;
      const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, data);
      } finally {
        fileIo.closeSync(file);
      }
      return path;
    } catch (e) {
      return null;
    }
  }

  /** 返回 false 表示当前无法云端播放，由 Tts 回退系统音色。 */
  static async speak(text: string, language: string): Promise<boolean> {
    if (!language.startsWith('zh')) return false;
    const path = await CloudVoice.ensureCached(text);
    if (path === null) return false;
    return await CloudVoice.playFile(path);
  }

  static async playCached(text: string): Promise<boolean> {
    try {
      const path = CloudVoice.fileOf(text);
      if (!fileIo.accessSync(path)) return false;
      return await CloudVoice.playFile(path);
    } catch (e) {
      return false;
    }
  }

  static async playPreview(data: ArrayBuffer): Promise<boolean> {    if (CloudVoice.ctx === null || data.byteLength < 512) return false;
    const path = `${CloudVoice.cacheDir()}/preview_${Date.now()}.mp3`;
    try {
      const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, data);
      } finally {
        fileIo.closeSync(file);
      }
      return await CloudVoice.playFile(path);
    } catch (e) {
      return false;
    }
  }

  private static async playFile(path: string): Promise<boolean> {
    CloudVoice.stop();
    try {
      const player = await media.createAVPlayer();
      CloudVoice.player = player;
      return await new Promise<boolean>((resolve) => {
        let settled = false;
        let timer = -1;
        const finish = (ok: boolean): void => {
          if (settled) return;
          settled = true;
          if (timer >= 0) {
            clearTimeout(timer);
            timer = -1;
          }
          try {
            player.release();
          } catch (e) {
            // ignore
          }
          if (CloudVoice.player === player) CloudVoice.player = null;
          resolve(ok);
        };
        timer = setTimeout(() => finish(false), 30000);
        player.on('stateChange', (state: string) => {
          if (state === 'initialized') {
            player.prepare().catch(() => finish(false));
          } else if (state === 'prepared') {
            player.play().catch(() => finish(false));
          } else if (state === 'completed') {
            finish(true);
          } else if (state === 'error') {
            finish(false);
          }
        });
        player.url = `file://${path}`;
      });
    } catch (e) {
      return false;
    }
  }

  static stop(): void {
    if (CloudVoice.player !== null) {
      try {
        CloudVoice.player.stop();
      } catch (e) {
        // ignore
      }
      try {
        CloudVoice.player.release();
      } catch (e) {
        // ignore
      }
      CloudVoice.player = null;
    }
  }

  /** 下载常用语离线包（问候/提醒/复测/就医提示）。 */
  static async downloadPack(prompts: string[], onProgress: (done: number, total: number) => void): Promise<number> {
    let done = 0;
    for (const prompt of prompts) {
      const path = await CloudVoice.ensureCached(prompt);
      if (path !== null) done++;
      onProgress(done, prompts.length);
    }
    return done;
  }

  static packPrompts(): string[] {
    return [
      '早上好，我是小安。今天也要记得按时吃药。',
      '该测血压了，请静坐五分钟后测量。',
      '该测血氧了，请保持手指温暖、安静呼吸。',
      '该起身活动一下了，走几步、伸伸腰。',
      '今天的水喝得有点少，记得少量多次补水。',
      '如果出现胸痛、呼吸困难或意识异常，请立即拨打 120。',
      '如果您感到不适，请先坐下休息，并联系家人。',
      '今天的康养记录已保存，坚持下去会更好。'
    ];
  }
}
