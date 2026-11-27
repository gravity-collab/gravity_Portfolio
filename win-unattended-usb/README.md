# win-unattended-usb

USB 하나로 Windows 10/11을 클릭 없이 설치하고, 첫 로그인 때 필요한 앱까지 자동으로 깔아 주는 응답 파일(`autounattend.xml`) 모음입니다.

## 하는 일

- 설치 언어와 시간대를 한국어/한국 표준시로 설정합니다.
- 디스크 0번을 자동으로 파티션합니다 (EFI / MSR / NTFS).
- 로컬 계정을 만들고, OOBE 단계(온라인 계정, 무선 연결, 개인정보 화면)를 건너뜁니다.
- 설치 후 첫 로그인은 자동 로그온으로 한 번만 진행합니다.
- 그 로그인에서 `firstlogon.ps1`이 winget으로 앱을 설치합니다. 기본값은 카카오톡과 Chrome입니다.
- 로그인할 때 Microsoft 추천 화면이 덜 뜨도록 레지스트리 값 2개를 조정합니다.

## firstlogon.ps1 설계 포인트

첫 로그인 직후에는 winget(App Installer)이 아직 등록되지 않아서 `winget` 명령이 바로 잡히지 않는 경우가 많습니다. 그래서 스크립트가 이런 순서로 움직입니다.

- `RegisterByFamilyName`으로 App Installer 등록을 재시도합니다.
- 3분이 지나도 winget이 없으면 Microsoft 공식 경로에서 VCLibs, UI.Xaml 2.8, App Installer를 받아 직접 설치하는 폴백으로 넘어갑니다.
- 전체 대기 시간은 15분을 넘기지 않습니다.
- 세션 중에 바뀐 PATH를 다시 읽고, `WindowsApps` 경로도 직접 뒤져서 winget 실행 파일을 찾습니다.
- 다운로드 전에 TLS 1.2를 켭니다.
- 모든 단계를 `C:\setup-log.txt`에 남깁니다. 문제가 생기면 이 파일부터 보면 됩니다.

응답 파일의 첫 로그인 명령은 모든 드라이브 루트에서 `firstlogon.ps1`을 찾아 실행합니다. 그래서 USB가 몇 번 드라이브 문자를 받든 상관없습니다.

## 폴더 구조

```
win-unattended-usb/
├── win10/
│   └── autounattend.xml   # Windows 10 22H2용
├── win11/
│   └── autounattend.xml   # Windows 11용
├── firstlogon.ps1         # 두 버전 공용 앱 설치 스크립트
└── README.md
```

## 사용법

1. Rufus로 Windows ISO를 USB에 굽습니다. 이때 Rufus의 "Windows 사용자 환경" 옵션 체크박스는 전부 해제하세요. 응답 파일과 충돌합니다.
2. 설치할 버전 폴더(`win10` 또는 `win11`)의 `autounattend.xml`과 `firstlogon.ps1`을 USB 루트에 복사합니다.
3. `autounattend.xml`의 `CHANGE-ME` 비밀번호를 원하는 값으로 바꿉니다.
4. 대상 PC에는 설치할 SSD 하나만 연결한 채로, 부팅 메뉴에서 `UEFI:`로 시작하는 USB 항목을 골라 부팅합니다.

## 바꿔 쓰기

- 비밀번호와 계정명: `LocalAccount`와 `AutoLogon` 두 곳에 같은 값을 넣어야 합니다.
- 컴퓨터 이름: `ComputerName` (Windows 11 파일 기본값은 `WIN11-PC`)
- 설치할 앱: `firstlogon.ps1`의 winget ID 배열을 고치면 됩니다. ID는 `winget search 앱이름`으로 확인할 수 있습니다.

## 주의

> **디스크 0번이 통째로 지워집니다.** PC에 따라 0번이 백업용 HDD일 수 있으니, 설치 전에 대상 SSD 외의 디스크는 모두 분리하세요.

- 비밀번호가 파일에 평문으로 남습니다. 설치가 끝나면 비밀번호를 바꾸고, 수정한 응답 파일은 USB에서 지우는 편이 좋습니다.
- 파일 안의 제품 키(`VK7JG-...`)는 Microsoft가 공개한 Pro 에디션 일반 설치 키입니다. 에디션을 고르는 용도일 뿐이고 정품 인증은 되지 않습니다.
- Windows 11의 TPM/보안 부팅 우회는 넣지 않았습니다. 요구 사양을 충족하는 PC를 기준으로 합니다.

## 검증 상태

- Windows 11: VirtualBox VM에서 무인 설치부터 앱 설치까지 끝나는 것을 확인했습니다. 실제 기기에 USB로 설치해 본 것은 아직 아닙니다.
- Windows 10 22H2: VM에서 확인한 구성에 실기기용 보완(winget 폴백 등)만 더한 상태이고, 실기기 검증은 아직입니다.

실기기 결과가 나오면 이 섹션을 갱신하겠습니다.

## 라이선스

MIT (저장소 루트의 [LICENSE](../LICENSE))
