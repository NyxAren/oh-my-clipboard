<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="oh-my-clipboard 图标">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  轻巧、免费、开源的 macOS 剪贴板工具。<br>
  <a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <b>简体中文</b> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.de.md">Deutsch</a>
</p>

> 这份说明是机器翻译的。如果发现不通顺或错误的地方，欢迎通过 Issue 或 pull request 告诉我们。

---

按 ⇧⌘V，从屏幕底部调出所有复制过的内容，选一张卡片就粘贴回刚才在用的 App。历史只保存在你的 Mac 上。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-en-dark.jpg">
    <img src="docs/shots/shelf-en-light.jpg" width="860" alt="屏幕底部的卡片面板">
  </picture>
</p>

[网站](https://nyxaren.github.io/oh-my-clipboard/)

## 少即是多

oh-my-clipboard 只做一件事：记住你复制过的东西，让你再粘贴一次。功能刚好够每天用，不放你永远用不到的东西。

- **免费、开源**：不用注册账号、不用订阅、没有广告
- **轻巧**：下载约 3 MB，用 Apple 自己的框架打造，唯一的第三方组件是负责更新的 Sparkle
- **隐私**：不上云、不收集使用数据，历史永远留在你的 Mac 上

## 功能

- **卡片面板**：从屏幕底部调出，每张卡片的色带是来源 App 的颜色
- **自定义快捷键**：默认 ⇧⌘V，可以在设置里录成任何你想要的组合
- **粘贴回原来的 App**：↩ 粘贴，⇧↩ 粘贴为纯文本，⌘1–⌘9 直接粘贴前九张
- **边输入边搜索**，可以加筛选条件：`app:safari`、`type:image`（`text`、`rich`、`link`、`image`、`file`）、`date:today`（`yesterday`、`7d`、`30d`、`2026-05`）
- **空格键预览**；⌘C 只拷贝不粘贴；⌫ 删除，⌘Z 撤销
- **重视隐私**：不记录密码管理器和标记为机密的内容，可以自行排除任何 App，超过保留期限的历史会自动删除
- **音效**：拷贝成功、从面板粘贴时各有一个声音（可以关闭）
- **自动更新**：列出更新内容，点一下就下载并安装；也可以选择接收预发布版本
- **八种界面语言**：English、繁體中文、简体中文、日本語、한국어、Español、Français、Deutsch。默认跟随 Mac 的语言，也可以在 设置 › 通用 › 语言 另外选择

## 系统要求

- macOS 26 或更高版本
- 自己构建需要 Command Line Tools（`xcode-select --install`），不需要完整的 Xcode

## 安装

**每台 Mac 只选一种安装方式**（原因见[不要混用两种安装方式](#mixing)）。

### A. 下载发布版

1. 到 [Releases](https://github.com/NyxAren/oh-my-clipboard/releases) 下载最新的 `.dmg`，把 oh-my-clipboard 拖进“应用程序”。
2. App 尚未经过 Apple 公证，第一次打开会被 Gatekeeper 拦下：到“系统设置 › 隐私与安全性”最下方点“仍要打开”。

### B. 自己构建

```zsh
scripts/make-cert.sh   # 创建本机的签名证书，每台 Mac 只需运行一次
scripts/bundle.sh      # 构建、安装到 ~/Applications 并启动；拉取新代码后再运行一次即可更新
```

### 安装之后

到“系统设置 › 隐私与安全性 › 辅助功能”打开 oh-my-clipboard，否则选了卡片也无法粘贴回原来的 App。

## 更新

App 每天检查一次有没有新版本。有的话会弹出窗口列出更新内容，点“安装更新”就会自动下载、替换 App 并重新启动，历史与设置都会保留。菜单栏菜单里的“检查更新…”也可以随时手动检查。

想试用预发布版本，到 设置 › 关于 打开“包含预发布版本”。

更新通过 [Sparkle](https://sparkle-project.org) 发送，安装前会先验证签名。检查时会从 `nyxaren.github.io` 下载更新列表、从 GitHub 下载更新文件，发送的只有 App 名称与版本号，不会发送任何剪贴内容或个人数据。不想自动检查，可以在同一个地方关闭“自动检查更新”。

<a id="mixing"></a>
## 不要混用两种安装方式

- 辅助功能权限认的是 App 的**签名证书**，不是名称。发布版和你自己构建的版本是用不同证书签名的。
- 所以从发布版换成自己构建（或反过来），系统会把它当成另一个 App：辅助功能的开关可能仍显示打开，却粘贴不了。
- `bundle.sh` 安装在 `~/Applications`，dmg 是拖到 `/Applications`。两边都有的话，登录时自动启动的可能是旧的那份。
- 如果真的换了安装方式：到辅助功能把 oh-my-clipboard **移除再重新添加**，并删除另一个位置的旧 App。

## 把历史与设置迁移到另一台 Mac

1. 两台都先从菜单栏退出 oh-my-clipboard。
2. 历史：复制整个 `~/Library/Application Support/OhMyClipboard/` 文件夹（`clips.sqlite`、`clips.sqlite-wal`、`clips.sqlite-shm` 要一起迁移）。
3. 设置：

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 旧的 Mac
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 新的 Mac
   ```

历史里可能有密码：用隔空投送或 U 盘传输，不要经过云盘，传完删除中间文件。

## 参与贡献

欢迎到 [Issues](https://github.com/NyxAren/oh-my-clipboard/issues) 报告问题或提出想法。提交 pull request 之前：

- 小修正以外的改动，先开 issue 讨论做法。
- 改了什么行为，就添加或更新对应的测试，并确认 `scripts/test.sh` 全部通过。
- 一个 pull request 只做一件事，说明改了什么、怎么确认的。
- 改到界面的话，附上改动前后的浅色、深色截图（`scripts/shelf-snapshot.sh` 会生成每种语言的截图）。
- 英文与繁体中文以外的翻译（App 与 README）是机器翻译的，欢迎母语者帮忙修正。

## 开发

```zsh
scripts/test.sh                          # 单元测试（可加 --filter 名称只运行一部分）
scripts/e2e-capture.sh                   # 端到端测试：只用私有剪贴板和临时数据库
scripts/shelf-snapshot.sh <输出文件夹>    # 用示例数据绘制面板与设置窗口，每种语言一组截图
```

代码里的界面文字用英文编写，翻译放在 `Sources/ClipMac/Resources/<语言>.lproj/`。新增或修改字符串时，每个语言文件夹的 `Localizable.strings` 都要一并更新，测试会检查每个字符串在每种语言都有翻译。不会翻译的语言也可以先开 pull request 并注明，我们再补上。

App 可执行文件带 `--watch-pasteboard` 时必须同时给出临时的 `--db`，否则会直接拒绝启动，避免测试时写入真正的历史数据。

## 许可证

[MIT](LICENSE)。更新功能使用 [Sparkle](https://sparkle-project.org)，同样是 MIT 许可。
