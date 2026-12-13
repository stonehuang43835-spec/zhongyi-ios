import { webSocket } from '@kit.NetworkKit';
import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

/**
 * Qwen-Audio-Live 实时语音会话（2026-12-12，主线）。
 *
 * 用户要求：手机端（安卓/苹果/鸿蒙）语音沟通主线先用 QWEN，腾讯 TTS 只做兜底。
 *
 * 协议与 Android `QwenVoiceSession` 完全一致（后端 `/api/v1/voice/qwen`）：
 * - 上行：16k 单声道 PCM 二进制帧（约 25ms/帧）；也可发 JSON `{type:'user_text'}`；
 * - 下行：`audio_start{rate}` / `audio_chunk{data:base64}` / `audio_end` /
 *         `asr{append,text}` / `reply{append,text}` / `end` / `error`。
 *
 * 与 `RealtimeVoice`（走 /voice/realtime + 腾讯 TTS）的区别：Qwen 是端到端语音，
 * 首音更快、支持原生双工打断；失败时调用方回退 `RealtimeVoice`。
 */

export interface QwenEvent {
  type: string;
  text?: string;
  append?: boolean;
  rate?: number;
  data?: string;
}

export type QwenHandler = (event: QwenEvent) => void;

export interface QwenOptions {
  context: common.UIAbilityContext;
  token: string;
  memberId: string;
  language: string;
}

export class QwenVoice {
  private ws: webSocket.WebSocket | null = null;
  private capturer: audio.AudioCapturer | null = null;
  private player: media.AVPlayer | null = null;
  private handler: QwenHandler | null = null;
  private connected: boolean = false;
  private stopped: boolean = false;
  private starting: boolean = false;

  setHandler(handler: QwenHandler): void {
    this.handler = handler;
  }

  private emit(event: QwenEvent): void {
    if (this.handler !== null) {
      this.handler(event);
    }
  }

  isConnected(): boolean {
    return this.connected;
  }

  private static buildUrl(token: string, memberId: string, language: string): string {
    const base: string = 'wss://tend.ldityun.com/api/v1/voice/qwen';
    return `${base}?token=${encodeURIComponent(token)}&member_id=${encodeURIComponent(memberId)}` +
      `&lang=${encodeURIComponent(language)}`;
  }

  /** 建立会话；返回 false 表示 Qwen 不可用，调用方应回退腾讯 TTS。 */
  async start(options: QwenOptions): Promise<boolean> {
    if (this.connected) return true;
    if (this.starting) return false;
    this.starting = true;
    this.stopped = false;
    this.context = options.context;
    try {
      const ok = await this.connect(QwenVoice.buildUrl(options.token, options.memberId,
        options.language));
      if (!ok) {
        this.starting = false;
        await this.stop();
        return false;
      }
      try {
        await this.startCapture();
      } catch (error) {
        const err = error as BusinessError;
        console.warn(`[QwenVoice] mic failed: ${err.message}`);
        this.starting = false;
        await this.stop();
        return false;
      }
      this.starting = false;
      return true;
    } catch (error) {
      const err = error as BusinessError;
      console.warn(`[QwenVoice] start failed: ${err.message}`);
      this.starting = false;
      await this.stop();
      return false;
    }
  }

  /**
   * 已废弃：Qwen Live 该端点**只接受音频输入**，发送文本会被忽略，
   * 并且会让会话空转到 6 分钟超时（2026-12-12 实测）。
   * 需要让模型听到某句话，只能把它作为音频上行。
   */
  sendText(text: string): boolean {
    const socket = this.ws;
    if (socket === null || !this.connected) return false;
    try {
      socket.send(JSON.stringify({ type: 'user_text', text: text }));
      return true;
    } catch (error) {
      const err = error as BusinessError;
      console.warn(`[QwenVoice] sendText failed: ${err.message}`);
      return false;
    }
  }

  private async connect(url: string): Promise<boolean> {
    return new Promise<boolean>((resolve) => {
      let settled = false;
      const finish = (ok: boolean): void => {
        if (settled) return;
        settled = true;
        resolve(ok);
      };
      try {
        const socket = webSocket.createWebSocket();
        this.ws = socket;
        socket.on('open', () => {
          this.connected = true;
          this.emit({ type: 'status', text: 'Qwen 实时语音已连接' });
          finish(true);
        });
        socket.on('message', (error: BusinessError, value: string | ArrayBuffer) => {
          if (error) return;
          if (typeof value === 'string') {
            this.handleMessage(value);
          }
        });
        socket.on('close', () => {
          this.connected = false;
          this.emit({ type: 'closed' });
        });
        socket.on('error', (error: BusinessError) => {
          console.warn(`[QwenVoice] socket error: ${error.message}`);
          this.connected = false;
          finish(false);
        });
        socket.connect(url, (error: BusinessError) => {
          if (error) {
            console.warn(`[QwenVoice] connect failed: ${error.message}`);
            finish(false);
          }
        });
        setTimeout(() => { finish(this.connected); }, 6000);
      } catch (error) {
        const err = error as BusinessError;
        console.warn(`[QwenVoice] create socket failed: ${err.message}`);
        finish(false);
      }
    });
  }

  private handleMessage(raw: string): void {
    let event: QwenEvent;
    try {
      event = JSON.parse(raw) as QwenEvent;
    } catch (error) {
      return;
    }
    const type = event.type ?? '';
    switch (type) {
      case 'audio_start':
        this.initPlayer(event.rate ?? 24000);
        break;
      case 'audio_chunk':
        this.enqueueAudio(event.data ?? '');
        break;
      case 'audio_end':
        this.markEnd();
        break;
      case 'asr':
        this.emit({ type: 'asr', text: event.text ?? '', append: event.append === true });
        break;
      case 'reply':
        this.emit({ type: 'reply', text: event.text ?? '', append: event.append === true });
        break;
      case 'status':
        this.emit({ type: 'status', text: event.text ?? '' });
        break;
      case 'end':
        this.stop();
        this.emit({ type: 'closed' });
        break;
      case 'error':
        console.warn(`[QwenVoice] server error: ${event.text ?? ''}`);
        this.emit({ type: 'error', text: event.text ?? 'qwen_error' });
        break;
      default:
        break;
    }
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
      if (!this.connected || this.ws === null) return;
      try {
        // Qwen 要求上行不超过 1.2 倍实时；按原始帧发送即可（约 20-25ms/帧）。
        this.ws.send(buffer);
      } catch (ignored) {
      }
    });
    await capturer.start();
  }

  /** 下行音频：累积 PCM，一轮结束后写入缓存文件用 AVPlayer 播放。 */
  private audioChunks: ArrayBuffer[] = [];
  private playerReady: boolean = false;
  private playerRate: number = 24000;
  private context: common.UIAbilityContext | null = null;
  private seq: number = 0;
  private playerFd: number = -1;

  setContext(context: common.UIAbilityContext): void {
    this.context = context;
  }

  private initPlayer(rate: number): void {
    this.playerRate = rate;
    this.audioChunks = [];
    this.playerReady = true;
  }

  private enqueueAudio(base64: string): void {
    if (!this.playerReady || base64.length === 0) return;
    try {
      const bytes: Uint8Array = new util.Base64Helper().decodeSync(base64);
      if (bytes.byteLength > 0) {
        this.audioChunks.push(bytes.buffer as ArrayBuffer);
      }
    } catch (error) {
      // 单帧损坏不影响后续
    }
  }

  private markEnd(): void {
    const chunks = this.audioChunks;
    this.audioChunks = [];
    if (chunks.length === 0) return;
    let total = 0;
    for (const chunk of chunks) {
      total += chunk.byteLength;
    }
    const merged = new Uint8Array(total);
    let offset = 0;
    for (const chunk of chunks) {
      merged.set(new Uint8Array(chunk), offset);
      offset += chunk.byteLength;
    }
    this.playPcm(merged.buffer as ArrayBuffer, this.playerRate);
  }

  /** 播放一轮 PCM（24k 单声道 16bit）。 */
  private async playPcm(pcm: ArrayBuffer, rate: number): Promise<void> {
    if (this.context === null) return;
    try {
      this.releasePlayer();
      const path: string = `${this.context.cacheDir}/qwen_${this.seq++}.pcm`;
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, pcm);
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
        }
      });
      player.on('error', () => {
        this.releasePlayer();
      });
      player.fdSrc = { fd: read.fd };
    } catch (error) {
      const err = error as BusinessError;
      console.warn(`[QwenVoice] playPcm failed: ${err.message}`);
      this.releasePlayer();
    }
  }

  private releasePlayer(): void {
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

  async stop(): Promise<void> {
    this.stopped = true;
    this.connected = false;
    const socket = this.ws;
    this.ws = null;
    if (socket !== null) {
      try {
        socket.close();
      } catch (ignored) {
      }
    }
    const capturer = this.capturer;
    this.capturer = null;
    if (capturer !== null) {
      try {
        await capturer.stop();
        await capturer.release();
      } catch (ignored) {
      }
    }
    this.releasePlayer();
    this.audioChunks = [];
    this.playerReady = false;
  }
}
