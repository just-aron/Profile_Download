# ProfilePhotoSaver

카카오톡 등 iOS 앱에서 프로필 사진이나 배경 사진을 전체화면으로 열었을 때, 현재 화면에 로드된 원본 해상도 이미지를 사진첩에 바로 저장해 주는 범용 UIKit 트윅입니다.

- 의존성: `UIKit`, `Foundation`만 사용 (Substrate / ElleKit 불필요)
- 지원: iOS 14.0+ / `arm64`

## GitHub Actions로 `.dylib` 빌드하는 방법

1. GitHub에 새 저장소(Public 또는 Private)를 만듭니다.
2. 이 폴더의 파일들을 저장소 루트에 그대로 업로드합니다.
   - `ProfilePhotoSaver.m`
   - `.github/workflows/build.yml` (숨김 폴더이므로 업로드 시 포함 여부 확인)
3. GitHub 저장소의 **Actions** 탭으로 이동합니다.
   - push 직후 자동으로 빌드가 시작되며, 수동 실행이 필요하면 왼쪽에서 **Build ProfilePhotoSaver.dylib** → **Run workflow**를 누릅니다.
4. 빌드가 완료되면 해당 실행 항목을 눌러 하단 **Artifacts**에서 **`ProfilePhotoSaver-dylib`**를 다운로드하고 압축을 풉니다.
5. 나온 `ProfilePhotoSaver.dylib` 파일을 사용 중인 IPA 주입기로 카카오톡 IPA에 주입합니다.

## 사용 방법

- **한 손가락 길게 누르기 (0.65초)**: 전체화면 프로필 사진 / 배경 사진 뷰어에서 이미지를 길게 누르면 `원본 저장 (가로×세로)` 액션 시트가 뜹니다.
- **두 손가락 길게 누르기 (0.50초)**: 이미지 위에 버튼이나 오버레이가 덮여 있어 한 손가락으로 잡히지 않을 때, 화면을 두 손가락으로 길게 누르면 현재 화면의 고해상도 이미지 목록(최대 6개, 해상도 순)에서 골라 저장할 수 있습니다.
- 저장이 끝나면 화면 하단에 `사진첩에 저장되었습니다` 토스트가 표시됩니다.
