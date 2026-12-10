import { reminderAgentManager } from '@kit.BackgroundTasksKit';

export interface PublishedSystemReminder {
  reminderId: string;
  systemId: number;
}

export interface SystemReminderItem {
  id: string;
  hour: number;
  minute: number;
  title: string;
  content: string;
}

/**
 * 系统日程提醒（reminderAgentManager）：App 未运行也能提醒。
 * 与 App 内 setTimeout 提醒互为补充；系统提醒的操作按钮仅支持「稍后」，打卡等动作需进 App 完成。
 */
export class SystemReminder {
  private static hash(value: string): number {
    let hash = 0;
    for (let i = 0; i < value.length; i++) {
      hash = (hash * 31 + value.charCodeAt(i)) | 0;
    }
    return Math.abs(hash) % 100000;
  }

  static async publishAll(items: SystemReminderItem[],
    snoozeLabel: string): Promise<PublishedSystemReminder[]> {
    try {
      await reminderAgentManager.cancelAllReminders();
    } catch (e) {
      // 无权限或没有已发布提醒，忽略
    }
    const published: PublishedSystemReminder[] = [];
    for (const item of items) {
      try {
        const request: reminderAgentManager.ReminderRequestAlarm = {
          reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_ALARM,
          hour: item.hour,
          minute: item.minute,
          title: item.title.length > 0 ? item.title : 'Care reminder',
          content: item.content,
          notificationId: SystemReminder.hash(item.id) + 3000,
          wantAgent: {
            pkgName: 'com.lingdong.kangyang.voice',
            abilityName: 'EntryAbility',
            parameters: {
              'dshPage': 'dailyCare',
              'reminderId': item.id,
              'reminderAction': 'open'
            }
          },
          actionButton: [
            { title: snoozeLabel, type: reminderAgentManager.ActionButtonType.ACTION_BUTTON_TYPE_SNOOZE }
          ]
        };
        const systemId = await reminderAgentManager.publishReminder(request);
        published.push({ reminderId: item.id, systemId: systemId });
      } catch (e) {
        // 单条失败不阻塞其它提醒
      }
    }
    return published;
  }

  static async cancel(systemId: number): Promise<void> {
    try {
      await reminderAgentManager.cancelReminder(systemId);
    } catch (e) {
      // 已被系统清理或不存在，忽略
    }
  }

  static async cancelAll(): Promise<void> {
    try {
      await reminderAgentManager.cancelAllReminders();
    } catch (e) {
      // ignore
    }
  }
}
