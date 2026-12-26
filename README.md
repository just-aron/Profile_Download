# KaTalkPlus

카카오톡용 통합 UIKit 트윅입니다. `.dylib` 1개만 주입하면 아래 기능을 모두 사용할 수 있습니다.

- **프로필 사진·배경 사진·영상(MP4) 원본 저장**
- **리퀴드 글래스(Liquid Glass) 플로팅 탭바** (iOS 26 네이티브 `UIGlassEffect` / 구버전은 `UIBlurEffect` 폴백)
- **탭바 항목 표시 커스텀** (홈은 필수, 채팅·오픈채팅·쇼핑·설정 중 원하는 탭만 선택해 표시)
- **홈 탭 길게 누르기 설정 화면** (실시간 ON/OFF 및 여백·높이 슬라이더)
- **광고 배너 제거** (설정에서 ON/OFF, 앱 재실행 후 적용. 26.10.0 클래스 이름 기준)
- **지금 뜨는 커뮤니티 숨기기** (오픈채팅 탭, 기본 OFF, 앱 재실행 후 적용)
- **소식·숏폼 전환 끄기** (선택된 친구·오픈채팅 탭을 다시 눌러도 전환하지 않음)
- **입력 중 표시 숨기기** (상대방에게 입력 중 신호를 보내지 않음. 26.10.0 전용, 앱 재실행 후 적용)
- **삭제된 메시지 보기** (모두에게서 삭제된 메시지를 남기고 글에는 `[삭제됨]` 표시. 설정에서 ON/OFF, 앱 재실행 후 적용)
- **MultiKaTalkFix 통합** (오픈채팅 프로필 사진/캐시 Fake App Group 디렉터리 자동 생성, Keychain 접근 그룹 우회, `NSURLSessionConfiguration`/`NSUserDefaults`/`INPreferences` 우회)
- 의존성: `UIKit`, `Foundation`, `CoreGraphics`, `QuartzCore`, `AVFoundation`, `CoreMedia`, `Security`, `Intents` (Substrate / ElleKit 불필요)
- 지원: iOS 14.0+ / `arm64`

## GitHub Actions로 `.dylib` 빌드하는 방법

1. GitHub 저장소에 아래 파일들을 그대로 업로드합니다.
   - `KaTalkPlus.m`
   - `MultiKaTalkFix.m`
   - `AdBlock.c`
   - `KeepDeleted.c`
   - `HideTyping.c`
   - `fishhook.c`
   - `fishhook.h`
   - `.github/workflows/build.yml`
2. **Actions** 탭에서 **`Build KaTalkPlus.dylib` → `Run workflow`**를 눌러 빌드합니다.
3. 빌드가 끝나면 **Releases 탭**(또는 Actions 하단 **Artifacts**)에서 **`KaTalkPlus.dylib`**를 다운로드해 IPA 주입기로 카카오톡 IPA에 주입합니다. (기존 `MultiKaTalkFix.dylib`는 중복 훅 방지를 위해 빼고 주입하세요.)

## 사용 방법

- **설정 화면 열기**: 탭바의 가장 왼쪽 **홈(친구) 탭 버튼을 0.6초 길게 누르면** 햅틱 피드백과 함께 `KaTalkPlus 설정` 화면이 열립니다.
  - 사진·영상 저장 ON/OFF, 한 손가락 / 두 손가락 길게 누르기, 영상(MP4) 저장 포함 여부
  - 리퀴드 글래스 탭바 ON/OFF, 좌우 여백(`6~28pt`), 캡슐 높이(`48~64pt`) 실시간 조절
  - 탭바 항목 표시: **홈 (친구)** 고정 표시, **채팅 / 오픈채팅 (지금) / 쇼핑 / 설정 (더보기)** 개별 ON/OFF (숨긴 탭이 선택 중이면 홈 탭으로 자동 이동)
  - 기본값으로 초기화
- **사진·영상 원본 저장**:
  - **한 손가락 길게 누르기 (0.65초)**: 전체화면 프로필 사진 / 배경 사진 / 영상 뷰어에서 화면을 길게 누르면 `영상 저장 (MP4 · 가로×세로)` 또는 `원본 저장 (가로×세로)` 액션 시트가 뜹니다.
  - **두 손가락 길게 누르기 (0.50초)**: 위에 버튼·오버레이가 겹쳐 있어 한 손가락으로 잡히지 않을 때, 현재 화면의 영상·고해상도 이미지 목록에서 골라 저장할 수 있습니다.
