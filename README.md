# RunningPacer ⌚️

애플워치 **스탠드얼론(watchOS) 앱**. 러닝 또는 걷기 중 GPS로 페이스를 측정하고,
**일정 거리 또는 일정 시간마다 목표 페이스 대비 현재 페이스를 한국어 음성으로 안내**한다.

> ⚠️ **이 프로젝트는 Windows에서 작성되었지만, 애플워치 앱은 반드시 macOS + Xcode로 빌드·서명해야 실기기에 올릴 수 있습니다.**
> 아래 "Mac 없이 빌드하기" 섹션을 참고하세요.

---

## 기능

- 러닝 / 걷기 모드 선택
- GPS(CoreLocation) 기반 실시간 거리·순간 페이스·평균 페이스
- HealthKit 워크아웃 세션으로 백그라운드 실행 유지 + 심박수 + 건강 앱 저장
- **코칭 대상 선택: 페이스 / 심박 존 / 페이스+심박**
- 목표 페이스 설정(스텝퍼), 안내 기준을 **거리마다** 또는 **시간마다** 선택
- **심박 존**: 최대 심박(maxHR) 대비 표준 5존(Z1 50–60% … Z5 90–100%). 최대 심박·목표 존 설정
- 안내 방식 선택: **음성 / 햅틱 / 음성+햅틱 / 끔**
- 목표 대비 코칭
  - 페이스 음성 예: *"1.0 킬로미터 지점, 현재 페이스 6분 20초, 목표보다 20초 느립니다. 속도를 조금 올리세요"*
  - 심박 음성 예: *"심박수 165, 현재 존 4, 목표보다 높습니다. 강도를 낮추세요"*
  - 햅틱: 맞음 `.success` / 낮음(페이스 느림·심박 낮음) `.directionUp`×2 / 높음 `.directionDown`
  - 심박이 코칭 대상이면 햅틱은 심박 존을 우선 반영
- **즉시 경고**: 구간(거리/시간) 도달 전이라도 목표를 벗어난 상태가 지속되면 짧게 경고. 예: *"강도를 낮추세요"*
  - 임계값 **설정에서 조절**: 이탈 지속(3–30초) · 쿨다운(10–120초) · 페이스 허용오차(±5–60초/km). 워밍업 15초는 고정
- **심박 존별 머문 시간**: 세션 중 존별 막대 페이지 + 종료 시 요약 화면(거리·시간·평균·존별 시간)
  - 존별 시간·최대심박·목표 존을 **건강 앱 워크아웃 메타데이터로 저장** (`HKWorkoutBuilder.addMetadata`)
- 세션 화면: 현재 페이스(목표 대비 색상), 거리, 시간, 평균, 심박 / 일시정지·재개·종료

## 프로젝트 구조

```
RunningPacer/
├── project.yml                       # XcodeGen 스펙 (여기서 .xcodeproj 생성)
├── .github/workflows/build.yml       # 클라우드 Mac 자동 빌드
└── RunningPacerWatch/
    ├── Info.plist
    ├── RunningPacer.entitlements      # HealthKit
    ├── RunningPacerApp.swift          # @main 진입점
    ├── Models/
    │   ├── WorkoutMode.swift          # 러닝/걷기
    │   ├── PaceFormatter.swift        # 페이스 표시·음성 문자열
    │   ├── HeartRateZones.swift       # 최대 심박 기준 5존 계산
    │   ├── WorkoutSummary.swift       # 종료 요약 스냅샷
    │   └── AppSettings.swift          # 설정 + 실행 구성(PacerConfig)
    ├── Managers/
    │   ├── WorkoutManager.swift       # HealthKit + CoreLocation + 안내 로직
    │   ├── VoiceCoach.swift           # AVSpeechSynthesizer 음성 안내
    │   └── HapticCoach.swift          # WKInterfaceDevice 햅틱 안내
    └── Views/
        ├── RootView.swift             # 시작 / 세션 / 요약 전환
        ├── StartView.swift            # 모드 선택 + 시작
        ├── SettingsView.swift         # 코칭 대상 / 목표 / 안내 설정
        ├── SessionView.swift          # 실시간 지표 + 존별 시간 + 제어
        ├── SummaryView.swift          # 종료 요약
        ├── ZoneBarsView.swift         # 존별 시간 막대
        └── ZoneStyle.swift            # 존 색상
```

---

## Mac 없이 빌드하기 (권장 순서)

이 프로젝트에는 `.xcodeproj`가 포함돼 있지 않습니다. 대신 **XcodeGen**의 `project.yml`로
Mac에서 즉석 생성합니다. 방법은 세 가지입니다.

### 1) GitHub Actions (무료, 가장 쉬움 — 컴파일 검증용)
1. 이 폴더를 GitHub 저장소에 푸시합니다.
2. `.github/workflows/build.yml`이 자동 실행되어, GitHub의 macOS 러너가 빌드합니다.
3. Actions 탭에서 초록불이면 코드가 정상 컴파일된 것입니다.
   - ⚠️ 시뮬레이터 빌드(서명 없음)까지만 검증합니다. **실기기 설치는 불가**합니다.

### 2) Xcode Cloud / 클라우드 Mac 대여 (실기기 배포까지)
- **MacinCloud / MacStadium** 같은 원격 Mac을 시간제로 빌려 Xcode를 원격으로 사용합니다.
- 원격 Mac에서:
  ```bash
  brew install xcodegen
  xcodegen generate
  open RunningPacer.xcodeproj
  ```
  이후 Xcode에서 본인 Apple ID(무료 개발자 계정도 가능)로 서명 후 워치에 설치합니다.

### 3) 실제 Mac이 생기면
```bash
brew install xcodegen   # 최초 1회
xcodegen generate
open RunningPacer.xcodeproj
```
Xcode → Signing & Capabilities에서 팀(Team) 선택 → 워치를 페어링한 아이폰을 연결하고 Run.

---

## 실기기에서 확인해야 할 것 (시뮬레이터로는 검증 불가)

- **GPS 페이스**: watchOS 시뮬레이터에는 실제 GPS가 없습니다. 실외 실기기 필수.
- **음성 안내 라우팅**: 워치 스피커 또는 AirPods로 나오는지.
- **백그라운드 유지**: 손목을 내렸을 때 세션이 계속 도는지 (`workout-processing` 배경 모드).
- **권한 팝업**: 건강 데이터 · 위치 권한 최초 승인.

## 알려진 한계 / 다음 단계 아이디어

- 운동 경로(HKWorkoutRoute) 저장 미구현 — 필요 시 `CLLocation`을 route builder로 추가.
- 목표 페이스는 단일 값 — 인터벌(구간별 목표) 훈련은 확장 지점.
- 아이폰 컴패니언 앱 없음(워치 전용). 기록 상세 보기를 폰에서 하려면 추가 타겟 필요.
- 실기기 테스트 전까지 HealthKit/CoreLocation 동작은 **미검증**입니다.
