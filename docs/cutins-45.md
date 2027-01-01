# 5.3.1 캐릭터별 공통 컷인

[플레이 방법](../README.md) · [Studio 파일](../play/RummyChaos.rbxl) · [음성 연결표](collab-sound.md)

**Studio에서 Play를 시작하고 F8을 누르면 10명 중 한 명을 골라 볼 수 있습니다.** 공개본에는 색과 효과를 구분할 수 있는 공통 실루엣이 들어 있습니다. 개인 그림과 녹음 ID는 포함하지 않습니다.

[![공개본의 10종 미리보기 모의 렌더링](cutins-45.png)](cutins-45.png)

## 5.3 원화 모션

개인판에서 **도감 → 미리보기 → 연출 재생**을 선택하면 실제 매치와 같은 그림과 대사를 확인할 수 있습니다. 5.3.1에서는 사이타마, 루피, 탄지로와 스쿠나, 밤가이의 연출을 다듬었습니다. 스쿠나의 미소와 마지막 참격, 밤가이의 용과 발차기, 고죠와 성진우의 전체 장면은 기존 프레임을 유지합니다.

| 장면 | 바뀐 동작 |
| --- | --- |
| 스쿠나 | 합장 뒤 눈을 뜨는 순간에 잠시 다가갔다가, 참격 직전에 턱선과 손이 함께 보이는 거리로 돌아옵니다. |
| 밤가이 | 원화의 눈과 균열에 빛이 차오릅니다. 발차기 뒤에는 용과 기술명을 남기고 얼굴에 얹은 빛이 잦아듭니다. |
| 루피 | 웃음에 맞춰 턱과 어깨, 구름이 차례로 움직입니다. 마지막 대사에서 역광이 걷히고 바다에 해가 떠오릅니다. |
| 나루토 | 주인공의 눈이 열리면 양옆에 분신이 시차를 두고 등장합니다. |
| 라이토 | 고개와 머리카락에 시차를 주고 펜촉이 획을 따라 움직입니다. |
| 질리언 | 시계의 움직임에 관성을 주고 손끝에 전류가 흐릅니다. |
| 탄지로 | 눈에 비친 불꽃에서 칼을 쥔 손까지 시야가 넓어집니다. 원화의 불길이 검을 따라 한 번 휘돌고 잔불 사이로 기술명이 드러납니다. |
| 사이타마 | 원화 속 팔과 장갑을 한 장으로 유지합니다. 눈빛을 잠시 잡은 뒤 먹선이 짙어지고 충격에 구름층이 위아래로 갈라집니다. |

**다른 PC에서 이어가기**에는 가장 최근의 개인용 `.rbxl` 한 개가 필요합니다. 이 파일을 `assets/collab/private/previous.rbxl`로 복사한 뒤 아래 명령을 실행하면 기존 10종을 그대로 가져옵니다. 개인용 그림과 녹음 ID는 GitHub 공개판에 포함되지 않습니다.

```powershell
node scripts/cutins.cjs --place --from-place=assets/collab/private/previous.rbxl
```

### 일부 장면 다시 만들기

원화를 다시 렌더링할 때는 Node.js 24 이상과 Rojo, `@napi-rs/canvas`, `pngjs` 및 [모션 인코더](motion-49.md#게시용-게임-파일-만들기)가 필요합니다. 원화 위치는 개인판의 구도에 맞춰져 있습니다.

**5.3 개인판에서 5.3.1의 다섯 장면만 교체**하려면 원본을 `assets/collab/private/previous.rbxl`에 복사하고 다음 명령을 실행합니다. `--only`로 지정한 장면은 모두 같은 원본에서 만들어야 합니다. 나머지 다섯 장면과 녹음 설정은 원본에서 가져옵니다.

```powershell
$env:NODE_PATH = (Resolve-Path tools/node_modules).Path
$source = 'assets/collab/private/previous.rbxl'
$shots = 'sukuna','guy','saitama','tanjiro','luffy'
node scripts/retake-motion.cjs $source tools/retakes-531 @shots
if ($LASTEXITCODE -ne 0) { throw '렌더링 실패' }
node scripts/cutins.cjs --place "--from-place=$source" --retakes=tools/retakes-531 "--only=$($shots -join ',')"
```

한 장면만 고칠 때는 `$shots = @('saitama')`처럼 바꿉니다. 이미 완성한 5.3.1을 다른 PC로 옮길 때는 앞의 복원 명령만 사용합니다.

**5.2.1 개인판의 원화로 8종을 모두 다시 렌더링**하려면 아래 명령을 사용합니다.

```powershell
$env:NODE_PATH = (Resolve-Path tools/node_modules).Path
$source = 'assets/collab/private/previous-5.2.1.rbxl'
node scripts/retake-motion.cjs $source tools/retakes
if ($LASTEXITCODE -ne 0) { throw '렌더링 실패' }
node scripts/cutins.cjs --place "--from-place=$source" --retakes=tools/retakes
```

같은 원본에서 한 장면만 수정했다면 `node scripts/retake-motion.cjs $source tools/retakes sukuna`처럼 마지막에 이름을 붙여 해당 장면만 갱신합니다. 조립할 때 8개 파일의 무결성과 원본 일치 여부를 함께 검사합니다. 결과물은 별도 폴더에 만들어지고 원래 장소는 유지됩니다.

## 미리보기 조작

- 인물을 고른 뒤 **기술 변경**을 눌러 콜라보와 단독 증강을 순서대로 봅니다.
- **다시 재생**이나 모의 손패를 누르면 처음부터 재생합니다. **10종 연속**은 현재 선택한 위치에서 한 바퀴 돌고 멈춥니다. 속도는 1배, 0.5배, 0.25배, 1.5배, 2배로 바뀝니다.
- **누락 테스트**는 연결된 이미지를 일시적으로 숨깁니다. **원화 복귀**로 되돌립니다. 저사양, 모션 감소, PC, 폰 가로, 폰 세로도 독립적으로 선택할 수 있습니다.
- 미리보기 효과음은 처음에 꺼져 있습니다. 해당 계열에 녹음이 연결돼 있으면 **대사 듣기**가 나타납니다. 경기 중 스킬 음성이 켜져 있어야 들립니다. 이 버튼으로 듣는 대사는 매치별 횟수를 쓰지 않습니다.
- **연출실**에서 이전 두 페이지의 상세 연출도 볼 수 있습니다. F8이나 Esc로 닫습니다. Studio 밖에서는 이 메뉴를 만들지 않습니다.

## 실전 연결표

[Profiles](../src/client/Activation/Profiles.luau)에서 각 줄의 ID가 한 프로필을 공유합니다. 첫 ID는 완성 조합입니다. 같은 계열은 그림, 모션, 시간, 효과음, 대표 대사를 공유합니다. 제목은 [게임 도감](../CATALOG.md)의 현재 이름입니다. 부제와 결과에는 실제 시전자와 발동 기술, 공개된 판정값만 씁니다.

| 그룹 | 콜라보 | 단독 증강 | 공통 동작 | 대표 녹음 키 |
| --- | --- | --- | --- | --- |
| 성진우 `jinwoo` | C052 그림자 군주 성진우 | A159 나 혼자만 레벨업 · A160 그림자 추출 | 눈빛과 그림자 군단 | A160 |
| 고죠 사토루 `gojo` | C051 최강 고죠 사토루 | A161 반전 술식 · A162 무하한 주술 · A163 허식 무라사키 · A164 영역 전개 | 눈빛, 회전 궤도와 유리 균열 | A164 |
| 마이트 가이 `guy` | C053 마이트 가이 · 밤가이 | A167 팔문둔갑 수련 후 제8문에서 재생 | 개방과 충격파 | NightGate |
| 야가미 라이토 `light` | C056 최후의 한 줄 | A166 데스노트 | 노트 필기와 암전 | A166_verdict |
| 사이타마 `saitama` | C059 단 한 방 | A170 진심 펀치 | 흑백 명암과 펀치 충격파 | A170 |
| 나루토 `naruto` | C060 백영진 | A172 그림자 분신술 | 차크라와 나선 구체 | A172 |
| 탄지로 `tanjiro` | C057 홍련 검무 | A168 히노카미 카구라 | 검의 궤적과 원형 화염 | A168 |
| 질리언 `zilean` | C038 질리언 · 시간의 특이점 | A053 달빛 봉인 · A054 섬광 베기 · A060 시간 정지 | 시침 정지와 역회전 | C038 |
| 루피 `luffy` | C058 태양의 신 니카 | A169 고무고무 총 | 두 번의 북소리와 구름 반동 | A169 |
| 스쿠나 `sukuna` | C055 잔월 연참 | A165 술식 해체 | 영역과 연속 참격 | A165 |

5.2부터는 실제 연출에 연결된 10개 그룹만 표시합니다. 밤가이는 제8문 개방 시점에 C053으로 재생합니다. A167과 A171은 독립적인 컷인 ID에 포함되지 않습니다.

## 표시와 판정

[Controller](../src/client/Activation/Controller.luau)에서 기존 이벤트의 순번과 결과를 받아 [Casts](../src/client/Activation/Casts.luau)가 한 번의 광역 공격과 여러 대상, 같은 계열의 보조 결과를 묶습니다. 같은 스냅샷과 시전자 안에서 콜라보가 우선입니다. 새 캐릭터 연출은 재생 중인 한 장 외에 최대 두 장을 기다립니다. 질리언의 시간 초과로 승리가 확정되면 표시 중인 시계를 승리 자막으로 갱신합니다. 라이토가 숫자를 기록할 때 상대에게 기록한 숫자를 보여 주지 않습니다.

[Cutin](../src/client/Activation/Cutin.luau)과 [Motifs](../src/client/Activation/Motifs.luau)는 기존 클라이언트 프레임 신호를 사용합니다. 처음 0.15초 동안 배경이 열리고 0.55초까지 원화가 들어옵니다. 0.87초 전후에 주 효과가 나타나고 1.15초부터 1.55초까지 사라집니다. 손패와 버튼은 그대로 누를 수 있습니다. 단축된 내 턴에는 기존 긴급 표시 규칙에 따라 연출 레이어를 숨깁니다. 모션 감소 시 한 프레임을 고정하며 터치 장치에서는 추가 잔상과 장식 수를 줄입니다.

획득, 연계, 해금과 일반 타일 배치에는 각자의 기존 표시 규칙이 적용됩니다. 연출은 서버에 요청을 보내거나 턴 시간을 변경하지 않습니다. 실전 대사는 다른 대사와 겹치지 않으며 같은 녹음의 재생 시도는 전 좌석과 라운드를 합쳐 매치당 최대 두 번입니다. 1.55초가 지나도 시작된 대사는 끝까지 재생할 수 있습니다.

## 개인용 에셋 연결

- 직접 제공받아 사용할 수 있는 투명 PNG 한 장씩을 준비합니다. 1024×1024 이상, 상반신 중심과 가장자리 여백을 권장합니다. 눈, 손, 무기 레이어는 선택 사항입니다.
- Roblox에서 승인된 이미지가 있으면 [Portraits](../src/client/Activation/Portraits.luau)의 해당 그룹에 `id`, `width`, `height`를 지정합니다. 이미지의 실제 픽셀 크기를 입력하세요. `aim`은 두 눈의 중심, `glints`는 두 눈 각각의 좌표입니다. 왼쪽 위가 (0, 0), 오른쪽 아래가 (1, 1)입니다. 그림이 바뀌면 좌표를 조정하거나 `glints`를 생략합니다.
- [Recordings](../src/client/Activation/Recordings.luau)의 대표 키에 해당 경험에서 재생할 수 있는 녹음 ID를 설정합니다. 긴 ID는 숫자 문자열로 보관할 수 있습니다. 0, 로딩 실패, 권한이 없는 음성은 건너뜁니다.
- 이미지가 준비되지 않았으면 기다리지 않고 실루엣을 사용합니다. 실루엣 시트마저 없으면 기본 도형을 그립니다. 실제 승인은 Roblox에서 따로 확인합니다.

### 개인판에서 연출 이어받기

PC를 옮길 때는 10종의 연출이 모두 재생되는 개인판을 보관합니다. Node.js 24 이상과 Rojo가 있는 새 작업 폴더에서 다음 명령으로 이전 파일의 미디어와 현재 버전의 게임 코드를 합칩니다. 아래 경로는 옮겨 온 파일 위치에 맞춥니다.

```powershell
node scripts/cutins.cjs --place "--from-place=C:\Games\RummyChaos-Personal.rbxl"
```

- 새 파일 경로가 마지막 줄에 나옵니다. 원본을 덮어쓰거나 Roblox에 게시하지 않습니다. 완성된 개인판만 있으면 기존 작업 PC의 렌더링 도구나 동영상 원본은 필요 없습니다.
- 매번 같은 자료를 쓰려면 `assets/collab/private/previous.rbxl`에 개인판을 복사해 둡니다. `--place`는 명시적으로 지정한 파일, 이 사본, 기존 로컬 원본 순으로 찾습니다. 선택한 사본에 10종의 프레임이나 원화가 빠졌으면 빌드를 중지합니다. 처음부터 인코딩하는 `--compact`는 이 사본을 읽지 않습니다.
- 현재 버전에서 쓰는 프레임과 그림, 도감 좌표, 숫자로 된 녹음 ID만 이어받습니다. 이전 스크립트를 실행하지 않습니다. 이전 개인판에 로비 일러스트가 있으면 함께 사용합니다. 새 로비 PNG가 있으면 아래 방식으로 교체합니다.
- 녹음 변경이 필요할 때만 음성표 파일을 추가합니다. 음성표의 항목이 이전 ID보다 우선하며 0은 해당 음성을 끕니다. 최종 재생은 Roblox의 오디오 권한에 따릅니다.
- 파일에는 개인용 자료가 들어 있으니 공개 저장소에 올리지 마세요. Studio 플레이에서 **도감 → 미리보기 → 연출 재생**으로 확인할 수 있습니다.

### 로컬 Studio용 사본

개인 로비 그림은 `assets/collab/private/ink-table.png`에 둡니다. 원본이 16대9이고 오른쪽 약 1/4이 비어 있는 구도를 기준으로 합니다. 빌드가 오른쪽의 빈 부분을 제외한 가로 80%를 읽어 임시 폴더의 기존 배경 자리에 넣습니다. 원본과 공개판 이미지는 유지됩니다.

이미 준비된 로컬 자료만 묶으려면 다음 명령을 실행하세요. 마지막 줄에 새 개인용 파일의 경로가 나옵니다. 음성표가 없으면 두 번째 줄의 음성표 인자를 생략할 수 있습니다. 자동 게시하지 않습니다.

```powershell
$env:NODE_PATH = (Resolve-Path tools/node_modules).Path
node scripts/cutins.cjs assets/collab/private/Recordings.luau --place
```

기존 `assets/collab/private/shared/<group>.m2`가 있으면 PC와 모바일이 한 벌을 공유합니다. 없는 경우 로컬 M1 자료를 확인합니다. 사용 가능한 클립이 없는 캐릭터는 기존 연출을 사용합니다. 전체 원본을 새로 인코딩하는 `--compact`는 [모션 빌드 안내](motion-49.md)를 참고하세요.

그룹 이름으로 저장한 PNG를 `assets/collab/source/<group>.png`에 둡니다. [개인 빌드 스크립트](../scripts/cutins.cjs)는 원본을 읽어 별도 작업 폴더의 시트로 묶습니다. 녹음표 인자를 생략하면 현재 프로젝트 설정을 사용합니다. 이 폴더와 원본 폴더는 Git에서 제외합니다.

Node.js 24, Rojo, `@napi-rs/canvas`, `pngjs`가 있는 환경의 PowerShell 예시입니다.

```powershell
$localProject = node scripts/cutins.cjs
rojo build "$localProject/default.project.json" -o "$localProject/Personal.rbxl"
rojo build "$localProject/default.project.json" -o "$localProject/Personal.rbxlx"
$check = (Resolve-Path scripts/verify.cjs).Path
Push-Location -LiteralPath $localProject
try { node $check Personal.rbxlx } finally { Pop-Location }
```

이 방식은 그림을 업로드하지 않습니다. 4.7부터는 개인용 복사본을 불러온 클라이언트에서도 [그림을 표시할 수 있습니다](reveals-47.md). 파일에 원본 그림 데이터가 포함되므로 사본을 공개하거나 커밋하지 마세요. 외부 공개 전에는 사용 권한과 플랫폼 승인을 확인하세요.

## 검사

```text
luau tests/cutins.luau
node --test tests/place-media.cjs
node scripts/ui.cjs --cutin-check
node scripts/ui.cjs --cutin-check --fallback
node scripts/ui.cjs --audio-check
node scripts/ui.cjs --fx-check
node scripts/ui.cjs --fx-check --fallback
node scripts/ui.cjs --audit
rojo build -o tools/check.rbxlx
node scripts/verify.cjs tools/check.rbxlx --public
```

- `--cutin-check`는 각 기기에서 10종 310프레임, 실제 엔진의 25개 ID와 관전자를 포함한 91개 시점, 중복 수신, 전체 순환, 닫기, 리스폰 및 연결 해제를 검사합니다. 마지막 기기에서는 모의 이미지의 성공, 대기, 거부와 예외도 검사합니다.
- `--cutins`는 PC와 폰 가로·세로의 108장에 대한 UI 데이터를 기록합니다. `node scripts/preview.cjs gallery-45_ cast- cutin-`으로 모의 화면을 렌더링합니다. `--cutin-reel`은 24fps용 프레임을 기록합니다. `CUTIN_DEVICE`는 `pc`, `iphone-landscape`, `iphone-portrait` 중 하나입니다. 입력 시트 경로는 `PREVIEW_ATLAS`로 설정할 수 있습니다.
- `--public`은 개인 그림 시트와 설정된 녹음·이미지 ID가 포함된 파일을 거부합니다. 공개본 검사 전에 개인용 환경 변수를 제거하세요.

이 검사는 Luau CLI와 모의 Roblox 서비스로 실행합니다. 실제 기기의 렌더링 성능, Studio의 권한과 네트워크에 따른 소리 재생은 별개입니다.
