import { AbilityConstant, ConfigurationConstant, UIAbility, Want, abilityAccessCtrl } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { VPBleSDK, SDKConfig, LogLevel } from '@veepoo/vpble-sdk';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window, KeyboardAvoidMode, promptAction } from '@kit.ArkUI';
import { BackBridge } from '../services/BackBridge';
import { PendingNav } from '../services/PendingNav';
import { WakeWordService } from '../services/WakeWordService';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  private windowStage: window.WindowStage | null = null;

  private applyWant(want: Want): void {
    try {
      const uri = want.uri ?? '';
      const uriIndex = uri.indexOf('code=');
      if (uriIndex >= 0) {
        let code = uri.substring(uriIndex + 5);
        const amp = code.indexOf('&');
        if (amp >= 0) {
          code = code.substring(0, amp);
        }
        if (code.length > 0) {
          PendingNav.inviteCode = code.toUpperCase();
        }
      }
      const params = want.parameters;
      if (!params) return;
      const page = params['dshPage'];
      if (typeof page === 'string' && page.length > 0) {
        PendingNav.page = page;
      }
      const inviteCode = params['code'];
      if (typeof inviteCode === 'string' && inviteCode.length > 0) {
        PendingNav.inviteCode = inviteCode.toUpperCase();
      }
      const reminderAction = params['reminderAction'];
      if (typeof reminderAction === 'string' && reminderAction.length > 0) {
        PendingNav.reminderAction = reminderAction;
      }
      const reminderId = params['reminderId'];
      if (typeof reminderId === 'string' && reminderId.length > 0) {
        PendingNav.reminderId = reminderId;
      }
      const checkinType = params['checkinType'];
      if (typeof checkinType === 'string' && checkinType.length > 0) {
        PendingNav.checkinType = checkinType;
      }
    } catch (err) {
      hilog.warn(DOMAIN, 'testTag', 'applyWant failed: %{public}s', JSON.stringify(err));
    }
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.applyWant(want);
    PendingNav.notify();
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
  }

  onDestroy(): void {
    WakeWordService.stop();
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  /** 读取用户开关与唤醒词，启动后台语音唤醒（默认开启）。 */
  private async startWakeWord(): Promise<void> {
    try {
      const store = await preferences.getPreferences(this.context, 'wake_phrases');
      const enabled = await store.get('enabled', true) as boolean;
      if (!enabled) {
        hilog.info(DOMAIN, 'testTag', 'wake word disabled by user');
        return;
      }
      const wake = await store.get('wake', '你好小安') as string;
      await WakeWordService.start(this.context, wake, 'zh-CN');
    } catch (error) {
      hilog.warn(DOMAIN, 'testTag', 'start wake word failed: %{public}s', JSON.stringify(error));
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.windowStage = windowStage;
    try {
      const config: SDKConfig = {
        context: this.context,
        debugMode: false,
        logging: { enable: true, level: LogLevel.INFO, consoleOutput: true },
      };
      VPBleSDK.getInstance().init(config);
      abilityAccessCtrl.createAtManager().requestPermissionsFromUser(this.context, [
        'ohos.permission.ACCESS_BLUETOOTH',
        'ohos.permission.APPROXIMATELY_LOCATION',
        'ohos.permission.LOCATION',
        'ohos.permission.MICROPHONE',
      ]).then(() => {
        this.startWakeWord();
      }).catch((err: Error) => {
        hilog.warn(DOMAIN, 'testTag', 'request BLE/MIC permissions failed: %{public}s', err.message);
        this.startWakeWord();
      });
    } catch (err) {
      hilog.warn(DOMAIN, 'testTag', 'init VPBleSDK failed: %{public}s', JSON.stringify(err));
    }
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    try {
      const mainWindow = windowStage.getMainWindowSync();
      mainWindow.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    } catch (error) {
      hilog.warn(DOMAIN, 'testTag', 'Failed to set keyboard avoid mode: %{public}s', JSON.stringify(error));
    }
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  /**
   * 系统返回键：先让页面处理（回首页/关闭子页），页面不能处理时弹退出确认。
   */
  onBackPressed(): boolean {
    try {
      if (BackBridge.handler && BackBridge.handler()) {
        return true;
      }
    } catch (err) {
      hilog.warn(DOMAIN, 'testTag', 'BackBridge failed: %{public}s', JSON.stringify(err));
    }
    this.showExitDialog();
    return true;
  }

  private showExitDialog(): void {
    try {
      if (!this.windowStage) {
        this.context.terminateSelf();
        return;
      }
      const uiContext = this.windowStage.getMainWindowSync().getUIContext();
      const resourceManager = this.context.resourceManager;
      const options: promptAction.ShowDialogOptions = {
        title: resourceManager.getStringByNameSync('h2_exit_title'),
        message: resourceManager.getStringByNameSync('h2_exit_message'),
        buttons: [
          { text: resourceManager.getStringByNameSync('hui_4d0b4688c787'), color: '#666666' },
          { text: resourceManager.getStringByNameSync('h2_exit_ok'), color: '#7C4DFF' }
        ]
      };
      uiContext.getPromptAction().showDialog(options).then((result) => {
        if (result.index === 1) {
          this.context.terminateSelf();
        }
      }).catch((err: Error) => {
        hilog.warn(DOMAIN, 'testTag', 'show exit dialog failed: %{public}s', JSON.stringify(err));
      });
    } catch (err) {
      hilog.warn(DOMAIN, 'testTag', 'exit dialog failed: %{public}s', JSON.stringify(err));
      this.context.terminateSelf();
    }
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onNewWant');
    this.applyWant(want);
    PendingNav.notify();
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}