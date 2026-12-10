import { notificationManager } from '@kit.NotificationKit';
import { wantAgent, common, WantAgent } from '@kit.AbilityKit';

const BUNDLE_NAME: string = 'com.lingdong.kangyang.voice';
const ABILITY_NAME: string = 'EntryAbility';

/**
 * 本地通知（HarmonyOS NotificationKit）。
 * - publishAlert：异常/邀请提醒，点击带 dshPage 跳转。
 * - publishReminder：每日提醒，带「忽略 / 已完成 / 稍后15分钟 / 切换睡眠状态」操作按钮；
 *   按钮参数经 wantAgent 回到 EntryAbility，再交给页面消费。
 */
export class Notify {
  static async isEnabled(): Promise<boolean> {
    try {
      return await notificationManager.isNotificationEnabled();
    } catch (e) {
      return false;
    }
  }

  static async requestPermission(context: common.UIAbilityContext): Promise<boolean> {
    try {
      if (await notificationManager.isNotificationEnabled()) {
        return true;
      }
      await notificationManager.requestEnableNotification(context);
      return await notificationManager.isNotificationEnabled();
    } catch (e) {
      return false;
    }
  }

  private static hash(value: string): number {
    let hash = 0;
    for (let i = 0; i < value.length; i++) {
      hash = (hash * 31 + value.charCodeAt(i)) | 0;
    }
    return Math.abs(hash) % 100000;
  }

  /**
   * 通知正文绝不允许出现原始 JSON。旧版把对象数组元素直接拼进通知，
   * 会显示 {"id":...,"title":...}；这里能解析就取 title/message，解析失败返回空。
   */
  private static clean(raw: string, fallback: string): string {
    const value = (raw ?? '').trim();
    if (value.length === 0) return fallback;
    if (!value.startsWith('{') && !value.startsWith('[')) return value;
    try {
      const parsed = JSON.parse(value) as Record<string, Object>;
      if (value.startsWith('[')) return '';
      const title = String(parsed.title ?? '').trim();
      const message = String(parsed.message ?? parsed.content ?? parsed.text ?? parsed.body ?? '').trim();
      if (title.length === 0 && message.length === 0) return fallback;
      return title.length > 0 && message.length > 0 && title !== message ? `${title}：${message}` : (title || message);
    } catch (e) {
      return fallback;
    }
  }

  private static async openAgent(page: string): Promise<WantAgent> {
    const info: wantAgent.WantAgentInfo = {
      wants: [{
        bundleName: BUNDLE_NAME,
        abilityName: ABILITY_NAME,
        parameters: { 'dshPage': page }
      }],
      actionType: wantAgent.OperationType.START_ABILITY,
      requestCode: 100,
      actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
    };
    return await wantAgent.getWantAgent(info);
  }

  private static async actionAgent(action: string, reminderId: string,
    checkinType: string, requestCode: number): Promise<WantAgent> {
    const info: wantAgent.WantAgentInfo = {
      wants: [{
        bundleName: BUNDLE_NAME,
        abilityName: ABILITY_NAME,
        parameters: {
          'reminderAction': action,
          'reminderId': reminderId,
          'checkinType': checkinType
        }
      }],
      actionType: wantAgent.OperationType.START_ABILITY,
      requestCode: requestCode,
      actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
    };
    return await wantAgent.getWantAgent(info);
  }

  static async publishAlert(title: string, text: string, page: string): Promise<boolean> {
    try {
      title = Notify.clean(title, '康养提醒');
      text = Notify.clean(text, '点开查看详情');
      const agent = await Notify.openAgent(page.length > 0 ? page : 'dailyCare');
      const content: notificationManager.NotificationContent = {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: {
          title: title,
          text: text
        }
      };
      const request: notificationManager.NotificationRequest = {
        id: 1001,
        content: content,
        wantAgent: agent,
        tapDismissed: true
      };
      await notificationManager.publish(request);
      return true;
    } catch (e) {
      return false;
    }
  }

  /** 家庭健康异常预警：按 alert_id 生成唯一通知 id，多条预警互不覆盖，点击直达预警页。 */
  static async publishFamilyAlert(title: string, text: string, alertId: string,
    page: string = 'familyAlerts'): Promise<boolean> {
    try {
      title = Notify.clean(title, '家庭健康预警');
      text = Notify.clean(text, '点开查看家庭预警');
      const agent = await Notify.openAgent(page.length > 0 ? page : 'familyAlerts');
      const content: notificationManager.NotificationContent = {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: {
          title: title,
          text: text
        }
      };
      const request: notificationManager.NotificationRequest = {
        id: 3000 + Notify.hash(alertId.length > 0 ? alertId : text),
        content: content,
        wantAgent: agent,
        tapDismissed: true
      };
      await notificationManager.publish(request);
      return true;
    } catch (e) {
      return false;
    }
  }

  static async publishReminder(title: string, text: string, reminderId: string,
    checkinType: string, sleepLike: boolean, doneLabel: string, snoozeLabel: string,
    sleepLabel: string, ignoreLabel: string, page: string = 'dailyCare'): Promise<boolean> {
    try {
      title = Notify.clean(title, '康养提醒');
      text = Notify.clean(text, '点开查看康养提醒');
      const base = Notify.hash(reminderId) + 2000;
      const open = await Notify.openAgent(page.length > 0 ? page : 'dailyCare');
      const ignore = await Notify.actionAgent('ignore', reminderId, checkinType, base + 1);
      const snooze = await Notify.actionAgent('snooze', reminderId, checkinType, base + 2);
      const buttons: notificationManager.NotificationActionButton[] = [
        { title: snoozeLabel, wantAgent: snooze },
        { title: doneLabel, wantAgent: await Notify.actionAgent('done', reminderId, checkinType, base + 3) }
      ];
      if (sleepLike) {
        buttons.push({ title: sleepLabel, wantAgent: await Notify.actionAgent('sleep', reminderId, checkinType, base + 4) });
      }
      buttons.push({ title: ignoreLabel, wantAgent: ignore });
      const content: notificationManager.NotificationContent = {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: {
          title: title,
          text: text
        }
      };
      const request: notificationManager.NotificationRequest = {
        id: base,
        content: content,
        wantAgent: open,
        actionButtons: buttons,
        tapDismissed: true
      };
      await notificationManager.publish(request);
      return true;
    } catch (e) {
      return false;
    }
  }
}
