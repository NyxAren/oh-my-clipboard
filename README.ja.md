<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="oh-my-clipboard アイコン">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  軽くて無料、オープンソースの macOS クリップボードマネージャ。<br>
  <a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a> · <b>日本語</b> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.de.md">Deutsch</a>
</p>

> このドキュメントは機械翻訳です。不自然な表現や誤りを見つけたら、Issue や pull request で教えてください。

---

⇧⌘V を押すと、これまでコピーした内容が画面下部にカードで並びます。カードを選べば、直前に使っていた App にそのままペーストできます。履歴はあなたの Mac の中だけに保存されます。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-en-dark.jpg">
    <img src="docs/shots/shelf-en-light.jpg" width="860" alt="画面下部のカードの棚">
  </picture>
</p>

[ウェブサイト](https://nyxaren.github.io/oh-my-clipboard/)

## Less is more

oh-my-clipboard がすることはひとつだけ。コピーしたものを覚えておいて、もう一度ペーストできるようにすることです。毎日使うのにちょうど足りる機能だけを入れ、使わない機能は入れていません。

- **無料・オープンソース**：アカウント登録なし、サブスクリプションなし、広告なし
- **軽量**：ダウンロードは約 3 MB。Apple のフレームワークで作られていて、サードパーティのコンポーネントはアップデートを担う Sparkle だけです
- **プライバシー**：クラウド同期も利用状況の収集もなし。履歴が Mac の外に出ることはありません

## 機能

- **カードのシェルフ**が画面下部に表示され、カードの色帯でコピー元の App がわかります
- **好きなショートカット**：デフォルトは ⇧⌘V。設定でほかの組み合わせを登録できます
- **元の App にペースト**：↩ でペースト、⇧↩ でプレーンテキストとしてペースト、⌘1〜⌘9 で先頭 9 枚を直接ペースト
- **入力しながら検索**。`app:safari`、`type:image`（`text`、`rich`、`link`、`image`、`file`）、`date:today`（`yesterday`、`7d`、`30d`、`2026-05`）で絞り込めます
- **スペースキーでプレビュー**。⌘C でペーストせずにコピー、⌫ で削除、⌘Z で取り消し
- **プライバシー重視**：パスワードマネージャと機密扱いの内容は記録しません。任意の App を除外でき、保存期間を過ぎた履歴は自動的に削除されます
- **効果音**：コピーしたとき、シェルフからペーストしたときに音が鳴ります（オフにできます）
- **自動アップデート**：更新内容を表示し、クリックひとつでダウンロードとインストールを行います。プレリリース版を含めることもできます
- **8 つの言語**：English、繁體中文、简体中文、日本語、한국어、Español、Français、Deutsch。デフォルトでは Mac の言語に従い、設定 › 一般 › 言語 で変更できます

## 動作環境

- macOS 26 以降
- ソースからビルドする場合は Command Line Tools（`xcode-select --install`）が必要です。Xcode 本体は不要です

## インストール

**1 台の Mac につきどちらか一方の方法を選んでください**（理由は[インストール方法を混在させない](#mixing)を参照）。

### A. リリース版をダウンロード

1. [Releases](https://github.com/NyxAren/oh-my-clipboard/releases) から最新の `.dmg` をダウンロードし、oh-my-clipboard を「アプリケーション」にドラッグします。
2. まだ Apple の公証を受けていないため、初回は Gatekeeper にブロックされます。「システム設定 › プライバシーとセキュリティ」の一番下で「このまま開く」をクリックしてください。

### B. ソースからビルド

```zsh
scripts/make-cert.sh   # ローカルのコード署名証明書を作成（Mac ごとに 1 回）
scripts/bundle.sh      # ビルドして ~/Applications にインストールし起動。新しいコードを取得したら再実行すると更新されます
```

### インストール後

「システム設定 › プライバシーとセキュリティ › アクセシビリティ」で oh-my-clipboard をオンにしてください。オフのままだと、カードを選んでも元の App にペーストできません。

## アップデート

App は 1 日に 1 回、新しいバージョンがあるか確認します。見つかると更新内容のウインドウが表示され、「アップデートをインストール」をクリックすると、ダウンロード、App の置き換え、再起動まで自動で行います。履歴と設定はそのまま残ります。メニューバーのメニューの「アップデートを確認…」でいつでも手動で確認できます。

プレリリース版を試したい場合は、設定 › 情報 で「プレリリース版を含める」をオンにします。

アップデートは [Sparkle](https://sparkle-project.org) で配信され、インストール前に署名を検証します。確認の際は `nyxaren.github.io` からアップデートの一覧を、GitHub からアップデート本体をダウンロードし、送信するのは App 名とバージョンのみです。クリップボードの内容や個人情報は一切送信しません。自動確認が不要なら、同じ場所で「アップデートを自動的に確認」をオフにできます。

<a id="mixing"></a>
## インストール方法を混在させない

- アクセシビリティの許可は App の名前ではなく**署名証明書**に結び付いています。リリース版と自分でビルドした版は、別の証明書で署名されています。
- そのため、リリース版から自分のビルドに（またはその逆に）切り替えると、macOS は別の App として扱います。アクセシビリティのスイッチがオンに見えても、ペーストできません。
- `bundle.sh` は `~/Applications` に、`.dmg` は `/Applications` にインストールします。両方あると、ログイン時に古いほうが起動することがあります。
- 切り替えた場合は、アクセシビリティから oh-my-clipboard を**削除して追加し直し**、もう一方の場所にある古い App を削除してください。

## 履歴と設定を別の Mac に移す

1. 両方の Mac で、メニューバーから oh-my-clipboard を終了します。
2. 履歴：`~/Library/Application Support/OhMyClipboard/` フォルダごとコピーします（`clips.sqlite`、`clips.sqlite-wal`、`clips.sqlite-shm` は必ず一緒に移してください）。
3. 設定：

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 古い Mac で
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 新しい Mac で
   ```

履歴にはパスワードが含まれている可能性があります。クラウドストレージではなく AirDrop や USB ドライブで転送し、終わったら途中のファイルを削除してください。

## コントリビュート

バグ報告やアイデアは [Issues](https://github.com/NyxAren/oh-my-clipboard/issues) へどうぞ。pull request を送る前に：

- 小さな修正以外は、先に issue を立てて進め方を相談してください。
- 変更した動作にはテストを追加・更新し、`scripts/test.sh` がすべて通ることを確認してください。
- 1 つの pull request には 1 つの変更だけを含め、何をしたか、どう確認したかを書いてください。
- UI を変更した場合は、ライトモードとダークモードの変更前後のスクリーンショットを添付してください（`scripts/shelf-snapshot.sh` で全言語分を生成できます）。
- 英語と繁体字中国語以外の翻訳（App と README）は機械翻訳です。ネイティブの方による修正を歓迎します。

## 開発

```zsh
scripts/test.sh                        # ユニットテスト（--filter <名前> で一部だけ実行）
scripts/e2e-capture.sh                 # プライベートなペーストボードと一時データベースを使う E2E テスト
scripts/shelf-snapshot.sh <出力先>      # サンプルデータでシェルフと設定ウインドウを全言語分描画
```

UI の文字列はコード内に英語で書き、翻訳は `Sources/ClipMac/Resources/<言語>.lproj/` に置きます。文字列を追加・変更したときは、すべての言語フォルダの `Localizable.strings` も更新してください。すべての文字列がすべての言語に翻訳されているか、テストで確認しています。翻訳できない言語があっても、その旨を書いて pull request を送ってください。こちらで補います。

App の実行ファイルを `--watch-pasteboard` 付きで起動する場合、一時的な `--db` も指定しないと起動を拒否します。テストが本物の履歴に書き込まないようにするためです。

## ライセンス

[MIT](LICENSE)。アップデートには [Sparkle](https://sparkle-project.org) を使っています（こちらも MIT ライセンス）。
