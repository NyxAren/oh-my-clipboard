<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="oh-my-clipboard 圖示">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  輕巧、免費、開源的 macOS 剪貼簿工具。<br>
  <a href="README.md">English</a> · <b>繁體中文</b> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.de.md">Deutsch</a>
</p>

---

按 ⇧⌘V，從螢幕底部叫出所有複製過的內容，選一張卡片就貼回剛才在用的 app。歷史只存在你的 Mac 上。

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-zh-Hant-dark.jpg">
    <img src="docs/shots/shelf-zh-Hant-light.jpg" width="860" alt="螢幕底部的卡片面板">
  </picture>
</p>

[網站](https://nyxaren.github.io/oh-my-clipboard/)

## 少即是多

oh-my-clipboard 只做一件事：記住你複製過的東西，讓你再貼一次。功能剛好夠每天用，不放你永遠用不到的東西。

- **免費、開源**：不用註冊帳號、不用訂閱、沒有廣告
- **輕巧**：下載約 3 MB，用 Apple 自己的框架打造，唯一的第三方元件是負責更新的 Sparkle
- **隱私**：不上雲端、不蒐集使用資料，歷史永遠留在你的 Mac 上

## 功能

- **卡片面板**：從螢幕底部叫出，每張卡片的色帶是來源 app 的顏色
- **自訂快捷鍵**：預設 ⇧⌘V，可以在設定裡錄成任何你想要的組合
- **貼回原本的 app**：↩ 貼上，⇧↩ 貼成純文字，⌘1–⌘9 直接貼前九張
- **邊打邊搜尋**，可以加篩選條件：`app:safari`、`type:image`（`text`、`rich`、`link`、`image`、`file`）、`date:today`（`yesterday`、`7d`、`30d`、`2026-05`）
- **空白鍵預覽**；⌘C 只複製不貼上；⌫ 刪除，⌘Z 復原
- **重視隱私**：不記錄密碼管理器和標記為機密的內容，可以自己排除任何 app，超過保留期限的歷史會自動刪除
- **音效**：複製成功、從面板貼上時各有一個聲音（可以關掉）
- **自動更新**：列出更新內容，按一下就下載並安裝；也可以選擇接收預先發行版
- **八種介面語言**：English、繁體中文、简体中文、日本語、한국어、Español、Français、Deutsch。預設跟著 Mac 的語言，也可以在 設定 › 一般 › 語言 另外選（跟「系統設定 › 一般 › 語言與地區 › 應用程式」是同一個設定）

## 需求

- macOS 26 以上
- 自己 build 的話需要 Command Line Tools（`xcode-select --install`），不需要完整的 Xcode

## 安裝

**每台 Mac 只選一種裝法**（原因見[不要混用兩種裝法](#不要混用兩種裝法)）。

### A. 下載發布版

1. 到 [Releases](https://github.com/NyxAren/oh-my-clipboard/releases) 下載最新的 `.dmg`，把 oh-my-clipboard 拖進「應用程式」。
2. app 還沒經過 Apple 公證，第一次打開會被 Gatekeeper 擋下：到「系統設定 › 隱私權與安全性」最下面按「強制打開」。

### B. 自己 build

```zsh
scripts/make-cert.sh   # 建立本機的簽章憑證，每台 Mac 只要跑一次
scripts/bundle.sh      # build、裝到 ~/Applications 並啟動；拉了新程式碼之後再跑一次就會更新
```

### 裝好之後

到「系統設定 › 隱私權與安全性 › 輔助使用」打開 oh-my-clipboard，不然選了卡片也沒辦法貼回原本的 app。

## 更新

app 每天檢查一次有沒有新版本。有的話會跳出視窗列出更新內容，按「安裝更新」就會自動下載、替換 app 並重新啟動，歷史與設定都會保留。選單列選單裡的「檢查更新…」也可以隨時手動檢查。

想試用預先發行版，到 設定 › 關於 打開「包含預先發行版本」。

更新透過 [Sparkle](https://sparkle-project.org) 發送，安裝前會先驗證簽章。檢查時會從 `nyxaren.github.io` 下載更新清單、從 GitHub 下載更新檔，送出的只有 app 名稱與版本號，不會送出任何剪貼內容或個人資料。不想自動檢查，可以在同一個地方關掉「自動檢查更新」。

## 不要混用兩種裝法

- 輔助使用的權限是認 app 的**簽章憑證**，不是認名稱。發布版和你自己 build 的版本，是用不同的憑證簽的。
- 所以從發布版改成自己 build（或反過來），系統會把它當成另一個 app：輔助使用的開關可能還顯示打開，卻貼不上。
- `bundle.sh` 裝在 `~/Applications`，dmg 是拖到 `/Applications`。兩邊都放的話，登入時自動啟動的可能是舊的那份。
- 如果真的換了裝法：到輔助使用把 oh-my-clipboard **移除再重新加入**，並刪掉另一個位置的舊 app。

## 搬移歷史與設定到另一台 Mac

1. 兩台都先從選單列結束 oh-my-clipboard。
2. 歷史：複製整個 `~/Library/Application Support/OhMyClipboard/` 資料夾（`clips.sqlite`、`clips.sqlite-wal`、`clips.sqlite-shm` 要一起搬）。
3. 設定：

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 舊的 Mac
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 新的 Mac
   ```

歷史裡可能有密碼：用 AirDrop 或隨身碟傳，不要經過雲端硬碟，傳完刪掉中間檔。

## 參與貢獻

歡迎到 [Issues](https://github.com/NyxAren/oh-my-clipboard/issues) 回報問題或提出想法。開 pull request 之前：

- 小修正以外的改動，先開 issue 討論做法。
- 改了什麼行為，就加上或更新對應的測試，並確認 `scripts/test.sh` 全部通過。
- 一個 pull request 只做一件事，說明改了什麼、怎麼確認的。
- 改到介面的話，附上改動前後的淺色、深色截圖（`scripts/shelf-snapshot.sh` 會產生每種語言的截圖）。
- 英文與繁體中文以外的翻譯（app 與 README）是機器翻譯的。如果你的母語是其中一種、覺得哪裡不自然，非常歡迎幫忙修正。

## 開發

```zsh
scripts/test.sh                          # 單元測試（可加 --filter 名稱只跑一部分）
scripts/e2e-capture.sh                   # 端到端測試：只用私有剪貼簿和暫存資料庫
scripts/shelf-snapshot.sh <輸出資料夾>    # 用假資料畫面板與設定視窗，每種語言各一組截圖
```

程式裡的介面文字用英文寫，翻譯放在 `Sources/ClipMac/Resources/<語言>.lproj/`。新增或修改字串時，每個語言資料夾的 `Localizable.strings` 都要一併更新，測試會檢查每個字串在每種語言都有翻譯。不會翻的語言也可以先開 pull request 並註明，我們再補上。

app 執行檔帶 `--watch-pasteboard` 時一定要同時給暫存的 `--db`，不然會直接拒絕啟動，避免測試時寫進真正的歷史資料。

## 授權

[MIT](LICENSE)。更新功能使用 [Sparkle](https://sparkle-project.org)，同樣是 MIT 授權。
