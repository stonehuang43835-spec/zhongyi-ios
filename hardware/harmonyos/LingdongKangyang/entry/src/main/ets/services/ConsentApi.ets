/**
 * 知情同意（独立页数据层，contract 与真实后端路径一致）
 * - GET /api/v1/clinical/consent/versions
 * - GET /api/v1/clinical/consent/history?consent_type=...&limit=...
 * 说明：同意/撤销/状态继续用 ApiClient 现有 acceptConsent/revokeConsent/consentStatus，
 * 本文件只补充「版本」与「历史」两个只读接口，避免改动 Api.ets 主类。
 */
import { http } from '@kit.NetworkKit';
import { BASE_URL } from './Api';

export interface ConsentVersion {
  version?: string;
  title?: string;
  content?: string;
  effective_at?: string;
  updated_at?: string;
}

export interface ConsentHistoryItem {
  id?: string;
  consent_type?: string;
  version?: string;
  accepted?: boolean;
  accepted_at?: string;
  revoked_at?: string;
  created_at?: string;
  status?: string; // active | revoked | inactive
}

interface ConsentVersionsData {
  items?: ConsentVersion[];
  versions?: ConsentVersion[];
}

interface ConsentVersionsEnvelope {
  Data?: ConsentVersionsData | ConsentVersion[];
  data?: ConsentVersionsData | ConsentVersion[];
}

interface ConsentHistoryData {
  items?: ConsentHistoryItem[];
  count?: number;
  consent_type?: string;
  limit?: number;
}

interface ConsentHistoryEnvelope {
  Data?: ConsentHistoryData;
  data?: ConsentHistoryData;
}

export class ConsentApi {
  private static async get(token: string, path: string): Promise<string> {
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = { 'Content-Type': 'application/json' };
      if (token.length > 0) {
        headers['Authorization'] = `Bearer ${token}`;
      }
      const response = await request.request(BASE_URL + path, {
        method: http.RequestMethod.GET,
        header: headers,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 20000
      });
      const text = response.result as string;
      if (response.responseCode < 200 || response.responseCode >= 300) {
        throw new Error(`HTTP ${response.responseCode}: ${text}`);
      }
      return text;
    } finally {
      request.destroy();
    }
  }

  /** 同意书版本列表（当前版本 + 内容 + 生效时间）。 */
  static async versions(token: string): Promise<ConsentVersion[]> {
    const text = await ConsentApi.get(token, '/api/v1/clinical/consent/versions');
    const envelope = JSON.parse(text) as ConsentVersionsEnvelope;
    const data = envelope.Data ?? envelope.data;
    if (Array.isArray(data)) {
      return data as ConsentVersion[];
    }
    const obj = data as ConsentVersionsData | undefined;
    return obj?.items ?? obj?.versions ?? [];
  }

  /** 同意历史（只读、倒序；不伪造历史）。 */
  static async history(token: string, consentType: string = 'health_consultation',
    limit: number = 10): Promise<ConsentHistoryItem[]> {
    const path = `/api/v1/clinical/consent/history?consent_type=${encodeURIComponent(consentType)}&limit=${limit}`;
    const text = await ConsentApi.get(token, path);
    const envelope = JSON.parse(text) as ConsentHistoryEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.items ?? [];
  }
}
