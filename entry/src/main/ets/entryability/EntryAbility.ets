import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { router } from '@kit.ArkUI';

const TAG: string = 'EntryAbility';

class RouteParams {
  uri: string;
  constructor(uri: string) {
    this.uri = uri;
  }
}

export default class EntryAbility extends UIAbility {
  private launchedUri: string = '';

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, TAG, 'Ability onCreate');
    const uri: string = this.getFileUriFromWant(want);
    if (uri) {
      this.launchedUri = uri;
    }
  }

  onDestroy(): void {
    hilog.info(0x0000, TAG, 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(0x0000, TAG, 'Ability onWindowStageCreate');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, TAG, 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(0x0000, TAG, 'Content loaded successfully');

      if (this.launchedUri) {
        AppStorage.setOrCreate('fileUri', this.launchedUri);
        const options: router.RouterOptions = {
          url: 'pages/Index',
          params: new RouteParams(this.launchedUri)
        };
        router.pushUrl(options);
      }
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(0x0000, TAG, 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(0x0000, TAG, 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(0x0000, TAG, 'Ability onBackground');
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, TAG, 'Ability onNewWant');
    const uri: string = this.getFileUriFromWant(want);
    if (uri) {
      AppStorage.setOrCreate('fileUri', uri);
      const options: router.RouterOptions = {
        url: 'pages/Index',
        params: new RouteParams(uri)
      };
      router.pushUrl(options);
    }
  }

  private getFileUriFromWant(want: Want): string {
    if (want.uri) {
      return want.uri;
    }
    if (!want.parameters) {
      return '';
    }
    const stream: Object | undefined = want.parameters['ability.params.stream'];
    if (Array.isArray(stream) && stream.length > 0) {
      const first: Object = stream[0] as Object;
      if (typeof first === 'string') {
        return first;
      }
    }
    return '';
  }
}
