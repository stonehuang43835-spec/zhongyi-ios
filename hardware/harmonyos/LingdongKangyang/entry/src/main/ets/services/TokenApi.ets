/**
 * 会员 TOKEN 包数据层（真实后端路径，docs/membership-token-design.md）
 * - GET  /api/v1/membership/token-products
 * - GET  /api/v1/membership/token-status
 * - GET  /api/v1/membership/usage
 * - GET  /api/v1/membership/orders
 * - POST /api/v1/membership/token-orders            (body: {product_code})
 * - POST /api/v1/membership/token-orders/{id}/pay
 * 超额：HTTP 402 body {code:'TokenRequired', feature, required_tokens, balance, packs, message}
 */
import { http } from '@kit.NetworkKit';
import { BASE_URL } from './Api';

export interface TokenProduct {
  id?: string;
  code?: string;
  name?: string;
  price_cents?: number;
  price_yuan?: string;
  tokens?: number;
  valid_days?: number;
  daily_limit?: number;
  chat_equiv?: number;
  report_equiv?: number;
  analysis_equiv?: number;
  unit_price?: string;
  note?: string;
}

export interface TokenLedgerItem {
  id?: string;
  delta?: number;
  total?: number;
  reason?: string;
  reference?: string;
  order_id?: string;
  created_at?: string;
}

export interface TokenExpiringBatch {
  tokens_remaining?: number;
  expires_at?: string;
}

export interface TokenStatus {
  balance?: number;
  total_purchased?: number;
  total_used?: number;
  daily_used?: number;
  daily_limit?: number;
  recent_ledger?: TokenLedgerItem[];
  expiring_batches?: TokenExpiringBatch[];
  updated_at?: string;
}

export interface TokenOrder {
  id?: string;
  order_no?: string;
  product_code?: string;
  price_cents?: number;
  price_yuan?: string;
  tokens?: number;
  status?: string;
  payment_method?: string;
  created_at?: string;
  paid_at?: string;
}

export interface PlanQuotaInfo {
  plan_type?: string;
  plan_used?: number;
  plan_limit?: number;
  plan_remaining?: number;
  plan_purchase_count?: number;
  plan_expires_at?: string;
}

export interface MembershipUsage {
  plan_quota?: PlanQuotaInfo;
  token?: TokenStatus;
  orders?: TokenOrder[];
}

export interface TokenRequiredInfo {
  feature?: string;
  required_tokens?: number;
  balance?: number;
  packs?: TokenProduct[];
  message?: string;
  purchase_url?: string;
}

interface TokenProductsEnvelope {
  Data?: TokenProduct[] | MembershipProductsData;
  data?: TokenProduct[] | MembershipProductsData;
}

interface MembershipProductsData {
  items?: TokenProduct[];
  products?: TokenProduct[];
}

interface TokenStatusEnvelope {
  Data?: TokenStatus;
  data?: TokenStatus;
}

interface TokenOrdersEnvelope {
  Data?: TokenOrder[];
  data?: TokenOrder[];
}

interface TokenOrderListData {
  items?: TokenOrder[];
}

interface TokenOrderListEnvelope {
  Data?: TokenOrder[] | TokenOrderListData;
  data?: TokenOrder[] | TokenOrderListData;
}

interface UsageEnvelope {
  Data?: MembershipUsage;
  data?: MembershipUsage;
}

interface TokenRequiredPayload {
  code?: string;
  feature?: string;
  required_tokens?: number;
  balance?: number;
  packs?: TokenProduct[];
  message?: string;
  purchase_url?: string;
}

export class TokenApi {
  private static async request(token: string, path: string, method: string,
    body: string): Promise<string> {
    const request = http.createHttp();
    try {
      const headers: Record<string, string> = {};
      headers['Content-Type'] = 'application/json';
      if (token.length > 0) {
        headers['Authorization'] = `Bearer ${token}`;
      }
      const methodType: http.RequestMethod = method === 'POST' ?
        http.RequestMethod.POST : http.RequestMethod.GET;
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

  /** 5 档 TOKEN 产品（10/20/30/50/100 元）。 */
  static async products(token: string): Promise<TokenProduct[]> {
    const text = await TokenApi.request(token, '/api/v1/membership/token-products', 'GET', '');
    const envelope = JSON.parse(text) as TokenProductsEnvelope;
    const data = envelope.Data ?? envelope.data;
    if (Array.isArray(data)) {
      return data as TokenProduct[];
    }
    const obj = data as MembershipProductsData | undefined;
    return obj?.items ?? obj?.products ?? [];
  }

  /** TOKEN 余额/累计购买/累计消耗/流水/到期批次。 */
  static async status(token: string): Promise<TokenStatus> {
    const text = await TokenApi.request(token, '/api/v1/membership/token-status', 'GET', '');
    const envelope = JSON.parse(text) as TokenStatusEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 会员用量（套餐额度 + TOKEN 余额 + 订单）。 */
  static async usage(token: string): Promise<MembershipUsage> {
    const text = await TokenApi.request(token, '/api/v1/membership/usage', 'GET', '');
    const envelope = JSON.parse(text) as UsageEnvelope;
    return envelope.Data ?? envelope.data ?? {};
  }

  /** 订单（套餐 + TOKEN）。 */
  static async orders(token: string): Promise<TokenOrder[]> {
    const text = await TokenApi.request(token, '/api/v1/membership/orders', 'GET', '');
    const envelope = JSON.parse(text) as TokenOrderListEnvelope;
    const data = envelope.Data ?? envelope.data;
    if (Array.isArray(data)) {
      return data as TokenOrder[];
    }
    const obj = data as TokenOrderListData | undefined;
    return obj?.items ?? [];
  }

  /** 创建 TOKEN 订单（pending）。 */
  static async createOrder(token: string, productCode: string): Promise<TokenOrder> {
    const body = JSON.stringify({ product_code: productCode } as CreateOrderBody);
    const text = await TokenApi.request(token, '/api/v1/membership/token-orders', 'POST', body);
    const envelope = JSON.parse(text) as TokenStatusEnvelope;
    return envelope.Data as TokenOrder ?? {};
  }

  /** 支付（开发期 mock 支付；线上由支付回调置 paid）。 */
  static async payOrder(token: string, orderId: string): Promise<TokenOrder> {
    const text = await TokenApi.request(token,
      `/api/v1/membership/token-orders/${orderId}/pay`, 'POST', '');
    const envelope = JSON.parse(text) as TokenStatusEnvelope;
    return envelope.Data as TokenOrder ?? {};
  }
}

interface CreateOrderBody {
  product_code: string;
}

/** 本地 5 档兜底（后端未就绪/离线时展示，标 mock；价格元、点数与后端一致）。 */
export function tokenPacksFallback(): TokenProduct[] {
  const packs: TokenProduct[] = [];
  packs.push(makePack('token_10', '10 元', 1000, 20, 365, 20));
  packs.push(makePack('token_20', '20 元', 2000, 45, 365, 45));
  packs.push(makePack('token_30', '30 元', 3000, 72, 365, 72));
  packs.push(makePack('token_50', '50 元', 5000, 130, 365, 130));
  packs.push(makePack('token_100', '100 元', 10000, 280, 365, 280));
  return packs;
}

function makePack(code: string, name: string, priceCents: number, tokens: number,
  validDays: number, dailyLimit: number): TokenProduct {
  const pack: TokenProduct = {
    code: code,
    name: name,
    price_cents: priceCents,
    price_yuan: `${priceCents / 100}`,
    tokens: tokens,
    valid_days: validDays,
    daily_limit: dailyLimit
  };
  return pack;
}

/** 402 响应识别：Error 文本包含 HTTP 402 或 TokenRequired 即视为额度不足。 */
export function isTokenRequiredError(error: Object): boolean {
  const text = `${error}`;
  return text.indexOf('HTTP 402') >= 0 || text.indexOf('TokenRequired') >= 0 ||
    text.indexOf('token_required') >= 0;
}

/** 从 Error 文本解析 402 体（失败返回空对象，UI 可回退到本地 5 档）。 */
export function parseTokenRequired(error: Object): TokenRequiredInfo {
  const text = `${error}`;
  const brace = text.indexOf('{');
  if (brace < 0) {
    return {};
  }
  try {
    const payload = JSON.parse(text.substring(brace)) as TokenRequiredPayload;
    const info: TokenRequiredInfo = {
      feature: payload.feature ?? '',
      required_tokens: payload.required_tokens ?? payload.code === 'TokenRequired' ? (payload.required_tokens ?? 0) : 0,
      balance: payload.balance ?? 0,
      packs: payload.packs ?? tokenPacksFallback(),
      message: payload.message ?? '',
      purchase_url: payload.purchase_url ?? ''
    };
    return info;
  } catch (e) {
    return {};
  }
}

/** 功能点数映射（后端未给 required_tokens 时的兜底）。 */
export function tokenFeaturePoints(feature: string): number {
  if (feature === 'analysis') {
    return 5;
  }
  if (feature === 'report') {
    return 10;
  }
  return 1;
}
