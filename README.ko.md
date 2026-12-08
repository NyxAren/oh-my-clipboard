<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="oh-my-clipboard 아이콘">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  가볍고 무료인 오픈 소스 macOS 클립보드 관리자.<br>
  <a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <b>한국어</b> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.de.md">Deutsch</a>
</p>

> 이 문서는 기계 번역입니다. 어색하거나 틀린 부분을 발견하면 Issue나 pull request로 알려 주세요.

---

⇧⌘V를 누르면 지금까지 복사한 모든 내용이 화면 아래쪽에 카드로 나타납니다. 카드를 고르면 방금 쓰던 앱에 바로 붙여넣습니다. 기록은 사용자의 Mac에만 저장됩니다.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-en-dark.jpg">
    <img src="docs/shots/shelf-en-light.jpg" width="860" alt="화면 아래쪽의 카드 목록">
  </picture>
</p>

[웹사이트](https://nyxaren.github.io/oh-my-clipboard/)

## 적을수록 좋다

oh-my-clipboard는 한 가지 일만 합니다. 복사한 것을 기억해 두었다가 다시 붙여넣을 수 있게 해 주는 것입니다. 매일 쓰기에 딱 필요한 기능만 넣었고, 쓰지 않을 기능은 넣지 않았습니다.

- **무료, 오픈 소스**: 계정도, 구독도, 광고도 없습니다
- **가벼움**: 다운로드 크기는 약 3MB이며, Apple 프레임워크로 만들었습니다. 서드파티 구성 요소는 업데이트를 맡는 Sparkle뿐입니다
- **개인정보 보호**: 클라우드 동기화도, 사용 데이터 수집도 없습니다. 기록은 Mac 밖으로 나가지 않습니다

## 기능

- **카드 선반**이 화면 아래쪽에 나타나며, 카드의 색 띠로 복사한 앱을 알 수 있습니다
- **원하는 단축키**: 기본값은 ⇧⌘V이며, 설정에서 다른 조합을 등록할 수 있습니다
- **원래 앱에 붙여넣기**: ↩로 붙여넣기, ⇧↩로 일반 텍스트로 붙여넣기, ⌘1–⌘9로 앞의 카드 9장을 바로 붙여넣기
- **입력하면서 검색**하고 `app:safari`, `type:image`(`text`, `rich`, `link`, `image`, `file`), `date:today`(`yesterday`, `7d`, `30d`, `2026-05`)로 필터링할 수 있습니다
- **스페이스 바로 미리 보기**, ⌘C로 붙여넣지 않고 복사, ⌫로 삭제, ⌘Z로 실행 취소
- **개인정보 우선**: 암호 관리자와 기밀로 표시된 내용은 기록하지 않습니다. 원하는 앱을 제외할 수 있고, 보관 기간이 지난 기록은 자동으로 삭제됩니다
- **효과음**: 복사에 성공했을 때와 선반에서 붙여넣을 때 소리가 납니다(끌 수 있음)
- **자동 업데이트**: 변경 사항을 보여 주고, 클릭 한 번으로 내려받아 설치합니다. 사전 출시 버전을 포함할 수도 있습니다
- **8개 언어**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch. 기본적으로 Mac의 언어를 따르며, 설정 › 일반 › 언어에서 바꿀 수 있습니다

## 요구 사항

- macOS 26 이상
- 소스에서 빌드하려면 Command Line Tools(`xcode-select --install`)가 필요합니다. 전체 Xcode는 필요 없습니다

## 설치

**Mac 한 대에는 한 가지 방법만 사용하세요**(이유는 [설치 방법을 섞지 마세요](#mixing) 참고).

### A. 릴리스 다운로드

1. [Releases](https://github.com/NyxAren/oh-my-clipboard/releases)에서 최신 `.dmg`를 내려받아 oh-my-clipboard를 응용 프로그램 폴더로 드래그합니다.
2. 아직 Apple의 공증을 받지 않아 처음 열 때 Gatekeeper가 막습니다. **시스템 설정 › 개인정보 보호 및 보안** 맨 아래에서 **그래도 열기**를 클릭하세요.

### B. 소스에서 빌드

```zsh
scripts/make-cert.sh   # 로컬 코드 서명 인증서 만들기(Mac마다 한 번)
scripts/bundle.sh      # 빌드하고 ~/Applications에 설치한 뒤 실행. 새 코드를 받은 뒤 다시 실행하면 업데이트됩니다
```

### 설치한 뒤

**시스템 설정 › 개인정보 보호 및 보안 › 손쉬운 사용**에서 oh-my-clipboard를 켜 주세요. 켜지 않으면 카드를 골라도 원래 앱에 붙여넣을 수 없습니다.

## 업데이트

앱은 하루에 한 번 새 버전이 있는지 확인합니다. 새 버전이 있으면 변경 사항을 보여 주는 창이 나타나고, **업데이트 설치**를 누르면 내려받기, 앱 교체, 재실행까지 자동으로 진행됩니다. 기록과 설정은 그대로 유지됩니다. 메뉴 막대 메뉴의 **업데이트 확인…**으로 언제든지 직접 확인할 수도 있습니다.

사전 출시 버전을 써 보려면 설정 › 정보에서 **사전 출시 버전 포함**을 켜세요.

업데이트는 [Sparkle](https://sparkle-project.org)로 배포되며, 설치 전에 서명을 검증합니다. 확인할 때는 `nyxaren.github.io`에서 업데이트 목록을, GitHub에서 업데이트 파일을 내려받으며, 앱 이름과 버전 외에는 아무것도 보내지 않습니다. 클립보드 내용이나 개인 정보는 Mac 밖으로 나가지 않습니다. 같은 곳에서 **자동으로 업데이트 확인**을 끌 수 있습니다.

<a id="mixing"></a>
## 설치 방법을 섞지 마세요

- 손쉬운 사용 권한은 앱 이름이 아니라 **서명 인증서**에 연결됩니다. 릴리스 빌드와 직접 빌드한 앱은 서로 다른 인증서로 서명됩니다.
- 그래서 릴리스에서 직접 빌드로(또는 그 반대로) 바꾸면 macOS는 다른 앱으로 취급합니다. 손쉬운 사용 스위치가 켜져 보여도 붙여넣기가 되지 않습니다.
- `bundle.sh`는 `~/Applications`에, `.dmg`는 `/Applications`에 설치합니다. 둘 다 있으면 로그인할 때 오래된 쪽이 실행될 수 있습니다.
- 방법을 바꿨다면 손쉬운 사용에서 oh-my-clipboard를 **제거한 뒤 다시 추가**하고, 다른 위치에 있는 앱을 삭제하세요.

## 기록과 설정을 다른 Mac으로 옮기기

1. 두 Mac 모두 메뉴 막대에서 oh-my-clipboard를 종료합니다.
2. 기록: `~/Library/Application Support/OhMyClipboard/` 폴더 전체를 복사합니다(`clips.sqlite`, `clips.sqlite-wal`, `clips.sqlite-shm`은 반드시 함께 옮겨야 합니다).
3. 설정:

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 기존 Mac에서
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # 새 Mac에서
   ```

기록에는 암호가 들어 있을 수 있습니다. 클라우드 저장소 대신 AirDrop이나 USB 드라이브로 옮기고, 끝나면 중간 파일을 삭제하세요.

## 기여하기

버그 신고와 아이디어는 [Issues](https://github.com/NyxAren/oh-my-clipboard/issues)에 남겨 주세요. pull request를 열기 전에:

- 작은 수정이 아니라면 먼저 issue를 열어 방향을 함께 정해 주세요.
- 바꾼 동작에 대한 테스트를 추가하거나 고치고, `scripts/test.sh`가 모두 통과하는지 확인해 주세요.
- pull request 하나에는 변경 하나만 담고, 무엇을 바꿨는지와 어떻게 확인했는지 적어 주세요.
- UI를 바꿨다면 라이트 모드와 다크 모드에서 변경 전후 스크린숏을 첨부해 주세요(`scripts/shelf-snapshot.sh`가 모든 언어로 만들어 줍니다).
- 영어와 번체 중국어 외의 번역(앱과 README)은 기계 번역입니다. 원어민의 수정을 환영합니다.

## 개발

```zsh
scripts/test.sh                        # 단위 테스트(--filter <이름>으로 일부만 실행)
scripts/e2e-capture.sh                 # 개인 페이스트보드와 임시 데이터베이스를 쓰는 엔드투엔드 테스트
scripts/shelf-snapshot.sh <출력 폴더>    # 샘플 데이터로 선반과 설정 윈도우를 모든 언어로 렌더링
```

인터페이스 문자열은 코드에 영어로 쓰고, 번역은 `Sources/ClipMac/Resources/<언어>.lproj/`에 둡니다. 문자열을 추가하거나 바꾸면 모든 언어 폴더의 `Localizable.strings`도 함께 고쳐 주세요. 모든 문자열이 모든 언어로 번역되었는지 테스트가 확인합니다. 번역할 수 없는 언어가 있어도 pull request를 열고 그 사실을 알려 주세요. 저희가 채우겠습니다.

앱 실행 파일을 `--watch-pasteboard`와 함께 실행할 때 임시 `--db`를 함께 지정하지 않으면 실행을 거부합니다. 테스트가 실제 기록에 쓰지 않도록 하기 위해서입니다.

## 라이선스

[MIT](LICENSE). 업데이트에는 [Sparkle](https://sparkle-project.org)을 사용하며, Sparkle도 MIT 라이선스입니다.
