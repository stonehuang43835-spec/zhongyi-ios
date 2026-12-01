import { webSocket } from '@kit.NetworkKit';
import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';

/** 服务端下行事件，契约见 docs/voice-realtime-protocol.md。 */
export interface RealtimeEvent {
  type: string;
  text?: string;
  data?: string;
  append?: boolean;
  date?: string;
  ms?: number;
}

export type RealtimeHandler = (event: RealtimeEvent) => void;

export interface RealtimeOptions {
  context: common.UIAbilityContext;
  token: string;
  memberId: string;
  language: string;
}

const SAMPLE_RATE: number = 16000;

/**
 * HarmonyOS 实时语音客户端：16k PCM 上行 + 按句 mp3 下行播放。
 * 事件语义与 Android `RealtimeVoiceActivity` 对齐，不另起协议。
 */
export class RealtimeVoice {
  private ws: webSocket.WebSocket | null = null;
  private capturer: audio.AudioCapturer | null = null;
  private player: media.AVPlayer | null = null;
  private playerFd: number = -1;
  private handler: RealtimeHandler | null = null;
  private queue: string[] = [];
  private playing: boolean = false;
  private connected: boolean = false;
  private stopped: boolean = false;
  private context: common.UIAbilityContext | null = null;
  private seq: number = 0;

  setHandler(handler: RealtimeHandler): void {
    this.handler = handler;
  }

  private emit(event: RealtimeEvent): void {
    if (this.handler !== null) {
      this.handler(event);
    }
  }

  private static buildUrl(token: string, memberId: string, language: string): string {
    const base: string = 'wss://tend.ldityun.com/api/v1/voice/realtime';
    return `${base}?token=${encodeURIComponent(token)}&member_id=${encodeURIComponent(memberId)}` +
      `&lang=${encodeURIComponent(language)}`;
  }

  async start(options: RealtimeOptions): Promise<void> {
    if (this.connected) return;
    this.stopped = false;
    this.context = options.context;
    try {
      await this.startCapture();
    } catch (error) {
      const err = error as BusinessError;
      this.emit({ type: 'error', text: `麦克风启动失败：${err.message}` });
      await this.stop();
      return;
    }
    await this.connect(RealtimeVoice.buildUrl(options.token, options.memberId, options.language));
  }

  private async connect(url: string): Promise<void> {
    const socket = webSocket.createWebSocket();
    this.ws = socket;
    socket.on('open', () => {
      this.connected = true;
      this.emit({ type: 'status', text: '实时语音已连接，我在听' });
    });
    socket.on('message', (error: BusinessError, value: string | ArrayBuffer) => {
      if (error) return;
      if (typeof value === 'string') {
        this.handle(value);
      }
    });
    socket.on('close', () => {
      this.connected = false;
      this.emit({ type: 'closed' });
    });
    socket.on('error', (error: BusinessError) => {
      this.emit({ type: 'error', text: `连接异常：${error.message}` });
    });
    return new Promise<void>((resolve) => {
      socket.connect(url, (error: BusinessError) => {
        if (error) {
          this.emit({ type: 'error', text: `连接失败：${error.message}` });
        }
        resolve();
      });
    });
  }

  private async startCapture(): Promise<void> {
    const options: audio.AudioCapturerOptions = {
      streamInfo: {
        samplingRate: audio.AudioSamplingRate.SAMPLE_RATE_16000,
        channels: audio.AudioChannel.CHANNEL_1,
        sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
        encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW
      },
      capturerInfo: {
        source: audio.SourceType.SOURCE_TYPE_VOICE_RECOGNITION,
        capturerFlags: 0
      }
    };
    const capturer = await audio.createAudioCapturer(options);
    this.capturer = capturer;
    capturer.on('readData', (buffer: ArrayBuffer) => {
      if (this.connected && this.ws !== null) {
        try {
          this.ws.send(buffer);
        } catch (ignored) {
        }
      }
    });
    await capturer.start();
  }

  private handle(payload: string): void {
    let event: RealtimeEvent;
    try {
      event = JSON.parse(payload) as RealtimeEvent;
    } catch (error) {
      return;
    }
    switch (event.type) {
      case 'audio':
        if (event.data !== undefined && event.data.length > 0) {
          this.queue.push(event.data);
          this.playNext();
        }
        break;
      case 'closed':
        this.emit(event);
        this.stop();
        break;
      default:
        this.emit(event);
        break;
    }
  }

  private async playNext(): Promise<void> {
    if (this.playing || this.queue.length === 0 || this.stopped) return;
    const base64: string | undefined = this.queue.shift();
    if (base64 === undefined || this.context === null) return;
    this.playing = true;
    try {
      const bytes: Uint8Array = new util.Base64Helper().decodeSync(base64);
      const path: string = `${this.context.cacheDir}/realtime_${this.seq++}.mp3`;
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, bytes.buffer as ArrayBuffer);
      fs.closeSync(file);

      const player = await media.createAVPlayer();
      this.player = player;
      const read = fs.openSync(path, fs.OpenMode.READ_ONLY);
      this.playerFd = read.fd;
      player.on('stateChange', (state: string) => {
        if (state === 'initialized') {
          player.prepare();
        } else if (state === 'prepared') {
          player.play();
        } else if (state === 'completed') {
          this.releasePlayer();
          this.playNext();
        }
      });
      player.on('error', () => {
        this.releasePlayer();
        this.playNext();
      });
      player.fdSrc = { fd: read.fd };
    } catch (error) {
      const err = error as BusinessError;
      this.emit({ type: 'error', text: `播放失败：${err.message}` });
      this.playing = false;
      this.releasePlayer();
    }
  }

  private releasePlayer(): void {
    this.playing = false;
    const player = this.player;
    this.player = null;
    if (player !== null) {
      try {
        player.release();
      } catch (ignored) {
      }
    }
    if (this.playerFd >= 0) {
      try {
        fs.closeSync(this.playerFd);
      } catch (ignored) {
      }
      this.playerFd = -1;
    }
  }

  /** 用户插话：停播并让服务端放弃本轮回答。 */
  interrupt(): void {
    this.queue = [];
    this.releasePlayer();
    if (this.ws !== null && this.connected) {
      try {
        this.ws.send('{"type":"interrupt"}');
      } catch (ignored) {
      }
    }
    this.emit({ type: 'status', text: '我在听' });
  }

  async stop(): Promise<void> {
    this.stopped = true;
    this.queue = [];
    this.releasePlayer();
    if (this.capturer !== null) {
      try {
        this.capturer.off('readData');
        await this.capturer.stop();
        await this.capturer.release();
      } catch (ignored) {
      }
      this.capturer = null;
    }
    if (this.ws !== null) {
      try {
        this.ws.close();
      } catch (ignored) {
      }
      this.ws = null;
    }
    this.connected = false;
  }
}
