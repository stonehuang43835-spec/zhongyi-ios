/**
 * 康养师注册 + 升级工单（真实后端路径）
 * - GET/PUT /api/v1/professional/profile
 * - POST    /api/v1/professional/profile/submit
 * - GET/POST /api/v1/clinical/escalations
 * - GET/PATCH /api/v1/clinical/escalations/{ticket_id}
 * - POST    /api/v1/clinical/escalations/{ticket_id}/notes
 * - POST    /api/v1/clinical/escalations/{ticket_id}/assign
 * 说明：请求体以 JSON 字符串传入，避免 UI 与后端字段强耦合；响应解析为显式接口。
 */
import { http } from '@kit.NetworkKit';
import { rcp } from '@kit.RemoteCommunicationKit';
import { BASE_URL, EscalationTicket } from './Api';

export interface ProfessionalProfile {
  id?: string;
  status?: string;          // none | draft | pending | approved | rejected
  status_reason?: string;
  submitted_at?: string;
  approved_at?: string;
  display_name?: string;
  title?: string;
  specialties?: string[];
  introduction?: string;
  price_cents?: number;
  updated_at?: string;
}

export interface EscalationNote {
  id?: string;
  author?: string;
  content?: string;
  created_at?: string;
}

export interface EscalationDetail {
  ticket?: EscalationTicket;
  notes?: EscalationNote[];
  assignee?: string;
  updated_at?: string;
}

export interface ProfessionalConsultation {
  id?: string;
  status?: string;
  title?: string;
  question?: string;
  user_name?: string;
  member_name?: string;
  created_at?: string;
  updated_at?: string;
}

export interface ProfessionalMessage {
  id?: string;
  role?: string;
  sender?: string;
  content?: string;
  created_at?: string;
}

export interface ProfessionalConsultationDetail {
  consultation?: ProfessionalConsultation;
  messages?: ProfessionalMessage[];
}

export interface EscalationStats {
  total?: number;
  open?: number;
  in_progress?: number;
  closed?: number;
  overdue?: number;
}

interface ProfessionalProfileEnvelope {
  Data?: ProfessionalProfile;
  data?: ProfessionalProfile;
}

interface EscalationListData {
  items?: EscalationTicket[];
}

interface EscalationListEnvelope {
  Data?: EscalationListData;
  data?: EscalationListData;
}

interface EscalationDetailEnvelope {
  Data?: EscalationDetail;
  data?: EscalationDetail;
}

interface ProfessionalConsultationData {
  items?: ProfessionalConsultation[];
}

interface ProfessionalConsultationEnvelope {
  Data?: ProfessionalConsultationData;
  data?: ProfessionalConsultationData;
}

interface EscalationStatsEnvelope {
  Data?: EscalationStats;
  data?: EscalationStats;
}

interface ProfessionalConsultationDetailEnvelope {
  Data?: ProfessionalConsultationDetail;
  data?: ProfessionalConsultationDetail;
}

export class ProfessionalApi {
  private static async request(token: string, path: string, method: string,
    body: string): Promise<string> {
    if (method === 'PATCH') {
      return ProfessionalApi.patch(token, path, body);
    }
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = {};
      headers['Content-Type'] = 'application/json';
      if (token.length > 0) {
        headers['Authorization'] = `Bearer ${token}`;
      }
      let methodType: http.RequestMethod = http.RequestMethod.GET;
      if (method === 'POST') {
        methodType = http.RequestMethod.POST;
      } else if (method === 'PUT') {
        methodType = http.RequestMethod.PUT;
      }
      const response = await request.request(BASE_URL + path, {
        method: methodType,
        header: headers,
        extraData: body.length > 0 ? body : undefined,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 30000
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


  /** PATCH（http.RequestMethod 无 PATCH，用 rcp 实现）。 */
  private static async patch(token: string, path: string, body: string): Promise<string> {
    const session = rcp.createSession();
    try {
      const headers: Record<string, string> = {};
      headers['Content-Type'] = 'application/json';
      if (token.length > 0) {
        headers['Authorization'] = `Bearer ${token}`;
      }
      const request = new rcp.Request(BASE_URL + path, 'PATCH', headers, body);
      const response = await session.fetch(request);
      const text = response.toString() ?? '';
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw new Error(`HTTP ${response.statusCode}: ${text}`);
      }
      return text;
    } finally {
      session.close();
    }
  }

  /** 康养师资料 + 认证状态（未申请时 status=none）。 */
  static async profile(token: string): Promise<ProfessionalProfile> {
    const text = await ProfessionalApi.request(token, '/api/v1/professional/profile', 'GET', '');
    const envelope = JSON.parse(text) as ProfessionalProfileEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 保存草稿（bodyJson 由表单序列化，字段按后端契约）。 */
  static async save(token: string, bodyJson: string): Promise<ProfessionalProfile> {
    const text = await ProfessionalApi.request(token, '/api/v1/professional/profile', 'PUT', bodyJson);
    const envelope = JSON.parse(text) as ProfessionalProfileEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 提交认证审核。 */
  static async submit(token: string): Promise<ProfessionalProfile> {
    const text = await ProfessionalApi.request(token,
      '/api/v1/professional/profile/submit', 'POST', '');
    const envelope = JSON.parse(text) as ProfessionalProfileEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 工单统计（工作台概览）。 */
  static async escalationStats(token: string): Promise<EscalationStats> {
    const text = await ProfessionalApi.request(
      token, '/api/v1/clinical/escalations/stats?scope=all', 'GET', '');
    const envelope = JSON.parse(text) as EscalationStatsEnvelope;
    return (envelope.Data ?? envelope.data) ?? {};
  }

  /** 专业端咨询列表（康养师工作台）。 */
  static async consultations(token: string, limit: number = 50): Promise<ProfessionalConsultation[]> {
    const text = await ProfessionalApi.request(
      token, `/api/v1/professional/consultations?limit=${limit}`, 'GET', '');
    const envelope = JSON.parse(text) as ProfessionalConsultationEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  /** 专业端咨询详情 + 消息。 */
  static async consultationDetail(token: string, consultationId: string): Promise<ProfessionalConsultationDetail> {
    const text = await ProfessionalApi.request(
      token, `/api/v1/professional/consultations/${encodeURIComponent(consultationId)}`, 'GET', '');
    const envelope = JSON.parse(text) as ProfessionalConsultationDetailEnvelope;
    return (envelope.Data ?? envelope.data) ?? {};
  }

  /** 康养师回复。 */
  static async consultationReply(token: string, consultationId: string, content: string): Promise<void> {
    const body = JSON.stringify({ content: content });
    await ProfessionalApi.request(
      token, `/api/v1/professional/consultations/${encodeURIComponent(consultationId)}/messages`, 'POST', body);
  }

  /** 结束咨询并给出最终建议。 */
  static async consultationFinalize(token: string, consultationId: string, finalAdvice: string): Promise<void> {
    const body = JSON.stringify({ final_advice: finalAdvice });
    await ProfessionalApi.request(
      token, `/api/v1/professional/consultations/${encodeURIComponent(consultationId)}/finalize`, 'POST', body);
  }

  /** 工单列表（可按状态过滤）。 */
  static async escalationList(token: string, status: string = ''): Promise<EscalationTicket[]> {
    let path = '/api/v1/clinical/escalations';
    if (status.length > 0) {
      path += `?status=${encodeURIComponent(status)}`;
    }
    const text = await ProfessionalApi.request(token, path, 'GET', '');
    const envelope = JSON.parse(text) as EscalationListEnvelope;
    return (envelope.Data ?? envelope.data)?.items ?? [];
  }

  /** 创建工单（bodyJson：subject/description/severity 等按后端契约）。 */
  static async escalationCreate(token: string, bodyJson: string): Promise<EscalationTicket> {
    const text = await ProfessionalApi.request(token, '/api/v1/clinical/escalations', 'POST', bodyJson);
    const envelope = JSON.parse(text) as EscalationDetailEnvelope;
    const data = envelope.Data ?? envelope.data;
    return data?.ticket ?? {};
  }

  /** 工单详情 + 备注列表。 */
  static async escalationDetail(token: string, ticketId: string): Promise<EscalationDetail> {
    const text = await ProfessionalApi.request(token,
      `/api/v1/clinical/escalations/${ticketId}`, 'GET', '');
    const envelope = JSON.parse(text) as EscalationDetailEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 更新工单状态（PATCH {status}）。 */
  static async escalationUpdateStatus(token: string, ticketId: string,
    bodyJson: string): Promise<void> {
    await ProfessionalApi.request(token,
      `/api/v1/clinical/escalations/${ticketId}`, 'PATCH', bodyJson);
  }

  /** 添加工单备注（POST {content}）。 */
  static async escalationNote(token: string, ticketId: string, bodyJson: string): Promise<void> {
    await ProfessionalApi.request(token,
      `/api/v1/clinical/escalations/${ticketId}/notes`, 'POST', bodyJson);
  }

  /** 指派处理人（POST {assignee}）。 */
  static async escalationAssign(token: string, ticketId: string, bodyJson: string): Promise<void> {
    await ProfessionalApi.request(token,
      `/api/v1/clinical/escalations/${ticketId}/assign`, 'POST', bodyJson);
  }
}
