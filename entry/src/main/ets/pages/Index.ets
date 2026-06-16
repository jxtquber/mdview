import { router } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { promptAction } from '@kit.ArkUI';
import { AbilityConstant, Want, common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { picker } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import resourceManager from '@ohos.resourceManager';

class MarkdownParams {
  uri: string;
  constructor(uri: string) {
    this.uri = uri;
  }
}

class LinkBridge {
  private openCallback: (url: string) => void;

  constructor(openCallback: (url: string) => void) {
    this.openCallback = openCallback;
  }

  openLink(url: string): void {
    const lower: string = url.trim().toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      return;
    }
    this.openCallback(url);
  }
}

@Entry
@Component
struct Index {
  @State markdownContent: string = '';
  @State pageTitle: string = 'Markdown Viewer';
  @State showExitDialog: boolean = false;
  @State currentUrl: string = '';
  @State history: string[] = [];
  @State isLoading: boolean = false;
  @State webReady: boolean = false;
  @State isWebPageMode: boolean = false;
  @State webPageTitle: string = '';
  @State pendingWebUrl: string = '';
  private webviewController: webview.WebviewController = new webview.WebviewController();
  private webPageController: webview.WebviewController = new webview.WebviewController();
  private pendingUri: string = '';
  private readonly maxFileSize: number = 5 * 1024 * 1024;
  private markdownItScript: string = '';
  private linkBridge: LinkBridge | undefined = undefined;

  aboutToAppear(): void {
    const params: MarkdownParams = router.getParams() as MarkdownParams;
    if (params && params.uri) {
      this.pendingUri = params.uri;
    } else {
      const uri: string = AppStorage.get<string>('fileUri') as string;
      if (uri) {
        this.pendingUri = uri;
      } else {
        this.markdownContent = '# \u6B22\u8FCE\u4F7F\u7528Markdown\u67E5\u770B\u5668\n\n\u70B9\u51FB\u53F3\u4E0A\u89D2 **\u6253\u5F00\u6587\u4EF6** \u6309\u94AE\u9009\u62E9 `.md` \u6587\u4EF6\uFF0C\n\u6216\u901A\u8FC7\u6587\u4EF6\u7BA1\u7406\u5668\u6253\u5F00\u3002';
        this.pageTitle = 'Markdown Viewer';
      }
    }
  }

  private onWebReady(): void {
    this.webReady = true;
    if (this.pendingUri) {
      this.readMarkdownFile(this.pendingUri);
      this.pendingUri = '';
    } else if (this.markdownContent) {
      this.renderMarkdown();
    }
  }

  private async openFile(): Promise<void> {
    try {
      const context: common.Context = getContext(this) as common.Context;
      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const documentSelectOptions: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      documentSelectOptions.maxSelectNumber = 1;
      documentSelectOptions.fileSuffixFilters = ['.md', '.markdown', '.txt'];
      const result: string[] = await documentPicker.select(documentSelectOptions);
      if (result && result.length > 0) {
        this.readMarkdownFile(result[0]);
      }
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      // 用户取消选择不算错误，不提示
      if (e.code !== 13900042) {
        promptAction.showToast({ message: '\u6253\u5F00\u6587\u4EF6\u5931\u8D25: ' + e.message });
      }
    }
  }

  private readMarkdownFile(uri: string): void {
    let file: fs.File | undefined = undefined;
    try {
      this.isLoading = true;
      file = this.openReadableFile(uri);
      const stat: fs.Stat = fs.statSync(file.fd);
      if (stat.size > this.maxFileSize) {
        promptAction.showToast({ message: '\u6587\u4EF6\u8FC7\u5927\uFF0C\u8BF7\u9009\u62E9 5MB \u4EE5\u5185\u7684 Markdown \u6587\u4EF6' });
        return;
      }
      const buffer: ArrayBuffer = new ArrayBuffer(stat.size);
      const readSize: number = fs.readSync(file.fd, buffer, { length: stat.size });
      const bytes: Uint8Array = new Uint8Array(buffer, 0, readSize);
      const textDecoder: util.TextDecoder = util.TextDecoder.create('utf-8');
      this.markdownContent = textDecoder.decodeToString(bytes);
      this.pageTitle = this.getFileName(uri);
      this.renderMarkdown();
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      promptAction.showToast({ message: '\u65E0\u6CD5\u8BFB\u53D6\u6587\u4EF6: ' + e.message });
    } finally {
      if (file) {
        try {
          fs.closeSync(file);
        } catch (_) {
        }
      }
      this.isLoading = false;
    }
  }

  private openReadableFile(uri: string): fs.File {
    try {
      return fs.openSync(uri, fs.OpenMode.READ_ONLY);
    } catch (err) {
      const fallbackPath: string = this.toLocalPath(uri);
      if (fallbackPath !== uri) {
        return fs.openSync(fallbackPath, fs.OpenMode.READ_ONLY);
      }
      const e: BusinessError = err as BusinessError;
      throw new Error(e.message || 'Open file failed');
    }
  }

  private toLocalPath(uri: string): string {
    if (!uri.startsWith('file://')) {
      return uri;
    }
    const decoded: string = decodeURIComponent(uri);
    const withoutScheme: string = decoded.replace('file://', '');
    if (withoutScheme.startsWith('/')) {
      return withoutScheme;
    }
    return decoded;
  }

  private getFileName(uri: string): string {
    const cleanUri: string = uri.split('?')[0].split('#')[0];
    const parts: string[] = cleanUri.split('/');
    const name: string = parts[parts.length - 1] || 'Markdown Viewer';
    try {
      return decodeURIComponent(name);
    } catch (_) {
      return name;
    }
  }

  private renderMarkdown(): void {
    this.currentUrl = 'markdown';
    this.history = [];
    const safeTitle: string = this.escapeHtml(this.pageTitle);
    const script: string = this.getMarkdownItScript();
    const markdownJson: string = JSON.stringify(this.markdownContent);
    const fallbackContent: string = this.escapeHtml(this.markdownContent);
    const html: string = '<!DOCTYPE html>'
      + '<html lang="zh-CN">'
      + '<head>'
      + '<meta charset="UTF-8">'
      + '<meta name="viewport" content="width=device-width,initial-scale=1.0,maximum-scale=5.0">'
      + '<title>' + safeTitle + '</title>'
      + '<style>'
      + '*{box-sizing:border-box;margin:0;padding:0}'
      + 'body{font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;'
      + 'padding:20px;line-height:1.8;color:#24292e;background:#fff}'
      + 'h1{font-size:2em;border-bottom:1px solid #eaecef;padding-bottom:0.3em;margin:24px 0 16px}'
      + 'h2{font-size:1.5em;border-bottom:1px solid #eaecef;padding-bottom:0.3em;margin:20px 0 12px}'
      + 'h3{font-size:1.25em;margin:18px 0 10px}'
      + 'p{margin:12px 0}'
      + 'a{color:#0366d6;text-decoration:none}'
      + 'a:hover{text-decoration:underline}'
      + 'code{background:#f6f8fa;padding:2px 6px;border-radius:3px;font-size:85%}'
      + 'pre{background:#f6f8fa;padding:16px;border-radius:6px;overflow-x:auto;margin:12px 0}'
      + 'pre code{background:transparent;padding:0;font-size:85%}'
      + 'blockquote{margin:12px 0;padding:0 1em;color:#6a737d;border-left:4px solid #dfe2e5}'
      + 'ul,ol{padding-left:2em;margin:12px 0}'
      + 'li{margin:4px 0}'
      + 'table{border-collapse:collapse;width:100%;margin:12px 0}'
      + 'th,td{border:1px solid #dfe2e5;padding:8px 12px}'
      + 'th{background:#f6f8fa;font-weight:600}'
      + 'img{max-width:100%;height:auto}'
      + 'hr{height:1px;padding:0;margin:24px 0;background:#e1e4e8;border:0}'
      + '</style>'
      + '</head>'
      + '<body>'
      + '<div id="md-content"><pre><code>' + fallbackContent + '</code></pre></div>'
      + '<script>' + script + '<\/script>'
      + '<script>'
      + '(function(){'
      + 'var md=window.markdownit({html:false,linkify:true,typographer:true});'
      + 'var raw=' + markdownJson + ';'
      + 'document.getElementById("md-content").innerHTML=md.render(raw);'
      + 'document.addEventListener("click",function(e){'
      + 'var a=e.target.closest&&e.target.closest("a");'
      + 'if(!a||!a.href){return;}'
      + 'var href=a.href;'
      + 'if(/^https?:\\/\\//i.test(href)){'
      + 'e.preventDefault();'
      + 'if(window.MdViewerBridge&&window.MdViewerBridge.openLink){'
      + 'window.MdViewerBridge.openLink(href);'
      + '}'
      + '}'
      + '});'
      + '})();'
      + '<\/script>'
      + '</body>'
      + '</html>';
    this.webviewController.loadData(this.toBase64(html), 'text/html', 'base64');
  }

  private toBase64(value: string): string {
    const textEncoder: util.TextEncoder = util.TextEncoder.create('utf-8');
    const bytes: Uint8Array = textEncoder.encodeInto(value);
    const base64: util.Base64Helper = new util.Base64Helper();
    return base64.encodeToStringSync(bytes);
  }

  private getMarkdownItScript(): string {
    if (this.markdownItScript) {
      return this.markdownItScript;
    }
    const context: common.Context = getContext(this) as common.Context;
    const manager: resourceManager.ResourceManager = context.resourceManager;
    const bytes: Uint8Array = manager.getRawFileContentSync('markdown-it.min.js');
    const textDecoder: util.TextDecoder = util.TextDecoder.create('utf-8');
    this.markdownItScript = textDecoder.decodeToString(bytes)
      .replace(/<\/script/gi, '<\\/script');
    return this.markdownItScript;
  }

  private escapeHtml(str: string): string {
    return str
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  private goBack(): void {
    if (this.isWebPageMode) {
      this.closeWebPage();
      return;
    }
    if (this.history.length > 0) {
      const prev: string | undefined = this.history.pop();
      if (prev) {
        this.currentUrl = prev;
        if (prev === 'markdown') {
          this.renderMarkdown();
        } else {
          this.webviewController.loadUrl(prev);
        }
      }
    } else {
      router.back();
    }
  }

  private openWebUrl(url: string): void {
    this.isWebPageMode = true;
    this.pendingWebUrl = url;
    this.webPageTitle = this.getHostName(url);
  }

  private closeWebPage(): void {
    this.isWebPageMode = false;
    this.webPageTitle = '';
    this.pendingWebUrl = '';
  }

  private getHostName(url: string): string {
    const withoutScheme: string = url.replace(/^https?:\/\//i, '');
    const parts: string[] = withoutScheme.split('/');
    return parts[0] || '\u7F51\u9875';
  }

  onBackPress(): boolean {
    if (this.showExitDialog) {
      this.showExitDialog = false;
      return true;
    }
    if (this.isWebPageMode) {
      this.closeWebPage();
      return true;
    }
    if (this.history.length > 0) {
      this.goBack();
      return true;
    }
    const len: number = Number(router.getLength());
    if (len > 1) {
      router.back();
      return true;
    }
    this.showExitDialog = true;
    return true;
  }

  @Builder
  exitDialog() {
    Column() {
      Text('\u9000\u51FA\u786E\u8BA4')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .margin({ bottom: 16 })
      Text('\u786E\u5B9A\u8981\u9000\u51FA\u5E94\u7528\u5417\uFF1F')
        .fontSize(16)
        .fontColor('#666')
        .margin({ bottom: 24 })
      Row({ space: 12 }) {
        Button('\u53D6\u6D88')
          .type(ButtonType.Normal)
          .borderRadius(8)
          .backgroundColor('#f0f0f0')
          .fontColor('#333')
          .onClick(() => {
            this.showExitDialog = false;
          })
        Button('\u9000\u51FA')
          .type(ButtonType.Normal)
          .borderRadius(8)
          .backgroundColor('#e34234')
          .fontColor('#fff')
          .onClick(() => {
            this.showExitDialog = false;
            const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
            ctx.terminateSelf();
          })
      }
    }
    .width(280)
    .padding(24)
    .backgroundColor(Color.White)
    .borderRadius(12)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        Row() {
          if (Number(router.getLength()) > 1 || this.history.length > 0) {
            Text('<')
              .fontSize(24)
              .fontColor('#333')
              .margin({ right: 8 })
              .onClick(() => {
                if (this.history.length > 0) {
                  this.goBack();
                } else {
                  router.back();
                }
              })
          }
          Text(this.pageTitle)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.isLoading) {
            LoadingProgress()
              .width(20)
              .height(20)
              .margin({ left: 8 })
          }
          Text('\u21BB')
            .fontSize(22)
            .fontColor('#333')
            .margin({ left: 12 })
            .onClick(() => {
              this.renderMarkdown();
            })
          Button('\u6253\u5F00\u6587\u4EF6')
            .type(ButtonType.Normal)
            .borderRadius(8)
            .backgroundColor('#0366d6')
            .fontColor('#fff')
            .fontSize(14)
            .height(32)
            .margin({ left: 12 })
            .onClick(() => {
              this.openFile();
            })
        }
        .width('100%')
        .height(52)
        .padding({ left: 16, right: 16 })
        .backgroundColor(Color.White)
        .border({ width: { bottom: 1 }, color: '#e8e8e8' })

        Web({ src: 'about:blank', controller: this.webviewController })
          .width('100%')
          .layoutWeight(1)
          .javaScriptAccess(true)
          .onPageEnd(() => {
            if (!this.webReady) {
              this.onWebReady();
            }
          })
          .onControllerAttached(() => {
            if (!this.linkBridge) {
              this.linkBridge = new LinkBridge((url: string): void => {
                this.openWebUrl(url);
              });
              this.webviewController.registerJavaScriptProxy(this.linkBridge, 'MdViewerBridge', ['openLink']);
            }
          })
      }
      .width('100%')
      .height('100%')

      if (this.showExitDialog) {
        this.exitDialog()
      }

      if (this.isWebPageMode) {
        Column() {
          Row() {
            Text(this.webPageTitle)
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Button('\u5173\u95ED')
              .type(ButtonType.Normal)
              .borderRadius(8)
              .backgroundColor('#666')
              .fontColor('#fff')
              .fontSize(14)
              .height(32)
              .margin({ left: 12 })
              .onClick(() => {
                this.closeWebPage();
              })
          }
          .width('100%')
          .height(52)
          .padding({ left: 16, right: 16 })
          .backgroundColor(Color.White)
          .border({ width: { bottom: 1 }, color: '#e8e8e8' })

          Stack({ alignContent: Alignment.Center }) {
            Text('\u6B63\u5728\u6253\u5F00\u7F51\u9875...')
              .fontSize(15)
              .fontColor('#666')
            Web({ src: this.pendingWebUrl, controller: this.webPageController })
              .width('100%')
              .height('100%')
              .javaScriptAccess(true)
          }
          .width('100%')
          .layoutWeight(1)
        }
        .width('100%')
        .height('100%')
        .backgroundColor(Color.White)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#fff')
  }
}
