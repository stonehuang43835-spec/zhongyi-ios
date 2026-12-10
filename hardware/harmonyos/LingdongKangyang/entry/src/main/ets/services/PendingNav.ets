/**
 * 通知/外部 Want 触发的待跳转页面（EntryAbility 写入，Index 消费）。
 * handler 用于 App 已在前台时（onNewWant）立刻消费深链/通知目标。
 */
export class PendingNav {
  static page: string = '';
  static inviteCode: string = '';
  static reminderAction: string = '';
  static reminderId: string = '';
  static checkinType: string = '';
  static handler: (() => void) | null = null;

  static notify(): void {
    if (PendingNav.handler !== null) {
      try {
        PendingNav.handler();
      } catch (e) {
        // ignore
      }
    }
  }
}
