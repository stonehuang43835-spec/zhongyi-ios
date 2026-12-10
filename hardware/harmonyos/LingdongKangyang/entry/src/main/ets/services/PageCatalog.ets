/**
 * 鸿蒙侧页面目录（静态清单，逐项对齐 Android ServiceHubActivity / ClinicalToolsActivity，
 * 后端无可聚合接口时由客户端提供，避免空接口占位）。
 * UI 由 parity 渲染；本文件只提供数据，不依赖 Api.ets。
 */

export interface CatalogEntry {
  key: string;        // 稳定 key（与 Android item key 对齐）
  label: string;      // 中文标题（UI 可再按语言 key 映射）
  icon?: string;      // 图标资源名（可选）
  route: string;      // 鸿蒙页面标识（Index.ets 的 page 值）
  desc?: string;
  enabled?: boolean;
}

export interface CatalogSection {
  key: string;
  title: string;
  items: CatalogEntry[];
}

/** 临床工具（对齐 Android ClinicalToolsActivity 工具入口，逐项与 Android key 一致）。 */
export function clinicalTools(): CatalogEntry[] {
  const tools: CatalogEntry[] = [
    { key: 'clinical_consult', label: '健康问询', route: 'clinical', desc: '症状采集与初步建议' },
    { key: 'clinical_soap', label: '健康记录', route: 'soap', desc: '结构化病历记录' },
    { key: 'clinical_mental', label: '心理量表', route: 'mental', desc: '情绪与压力评估' },
    { key: 'clinical_checkups', label: '检查报告', route: 'checkups', desc: '报告解析与医学解读' },
    { key: 'clinical_documents', label: '健康文档', route: 'documents', desc: '文档归档与解析' },
    { key: 'clinical_tongue', label: '舌象分析', route: 'tongue', desc: '舌象拍摄与提示' },
    { key: 'clinical_ecg', label: '心电测量', route: 'ecg', desc: '心电记录与 AI 解读' },
    { key: 'clinical_women', label: '女性健康', route: 'women', desc: '周期与女性健康' },
    { key: 'clinical_trends', label: '趋势分析', route: 'trends', desc: '指标趋势与异常' },
    { key: 'clinical_timeline', label: '健康时间线', route: 'timeline', desc: '档案事件时间线' },
    { key: 'clinical_history', label: '历史记录', route: 'history', desc: '历史健康记录' },
    { key: 'clinical_goals', label: '目标与任务', route: 'goals', desc: '健康目标管理' }
  ];
  return tools;
}

/** 统一服务入口（对齐 Android ServiceHubActivity 分组与入口）。 */
export function serviceHubSections(includeCoach: boolean = false): CatalogSection[] {
  const sections: CatalogSection[] = [
    {
      key: 'my_care', title: '我的康养',
      items: [
        { key: 'svc_records', label: '健康档案', route: 'records', desc: '家庭成员、体检、报告与档案完善' },
        { key: 'svc_onboarding', label: '完善资料', route: 'onboarding', desc: '向导式补齐个人 / 家庭 / 健康信息' },
        { key: 'svc_membership', label: '会员中心', route: 'membership', desc: '查看套餐、权益与升级' },
        { key: 'svc_escalations', label: '需要支持与转接', route: 'escalations', desc: '递交转人工 / 安全求助申请' },
        { key: 'svc_invites', label: '邀请家人', route: 'inviteLanding', desc: '分享家庭邀请，按人数核定名额' }
      ]
    },
    {
      key: 'ask_care', title: '问询与康养',
      items: [
        { key: 'svc_care', label: '康养关怀', route: 'care', desc: '本周小结 · 报平安 · 家人留言与节日' },
        { key: 'svc_tongue', label: '舌象观察', route: 'tongue', desc: '拍一张舌面照片，生成日常调养参考' }
      ]
    },
    {
      key: 'health_manage', title: '健康管理',
      items: [
        { key: 'svc_goals', label: '计划与任务', route: 'goals', desc: '健康目标、每日任务与完成情况' },
        { key: 'svc_devices', label: '设备与数据', route: 'devices', desc: '手环连接、同步与数据' },
        { key: 'svc_history', label: '历史问询', route: 'history', desc: '查看和清理过往问询' }
      ]
    },
    {
      key: 'safety', title: '安全与隐私',
      items: [
        { key: 'svc_consent', label: '知情同意', route: 'consentPrivacy', desc: '查看、接受或撤回同意' },
        { key: 'svc_privacy', label: '隐私与数据', route: 'consentPrivacy', desc: '导出或删除我的数据' }
      ]
    }
  ];
  return sections;
}
