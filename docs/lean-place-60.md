# 러미 카오스 6.0 맵 용량 관리

v11 기본판은 정지 일러스트, 꾸미기, 특수 타일, 다국어 문구의 저장 방식을 바꾼 버전이다. v10과 같은 콜라보 연출 파일을 사용한다. 새 기능을 추가할 때는 기본판을 기준으로 삼으면 된다.

| 빌드 | 로컬 rbxl 크기 | 100 MiB 기준 여유 | v10 대비 절감 |
|---|---:|---:|---:|
| v10 | 104,406,557 B | 0.43 MiB | — |
| v11 | 96,180,448 B | 8.28 MiB | 7.88% |
| v11-lean | 91,694,156 B | 12.55 MiB | 12.18% |

Roblox [장소 파일 안내](https://create.roblox.com/docs/projects/place-files)의 한도와 비교한 로컬 파일 수치다. Studio에서 다시 저장하거나 게시하면 직렬화 방식에 따라 용량이 달라질 수 있다. 라이브 서버 게시와 실기기 성능 측정은 하지 않았다.

## 어떤 데이터가 달라졌나

- 41개 정지 이미지 묶음을 확인하고, 이득이 큰 20개에만 인접 픽셀 간의 차이를 기록했다. 색, 투명도, 크기를 모두 보존한다. 최종 파일 포장 전 8,109,680바이트를 절약했다.
- 원본 한국어와 기존 45개 언어의 774개 문구를 유지했다. 영어는 즉시 사용할 수 있고 다른 44개 언어는 각각 별도의 압축 데이터로 둔다. 클라이언트가 선택한 언어만 필요할 때 풀고, 요청한 언어를 읽을 수 없으면 영어를 사용한다. 중복된 번역 이벤트 연결을 제거했다.
- 일부 배경 이미지 로딩은 약 2ms마다 다음 프레임으로 넘길 수 있게 했다. 펼친 이미지가 사용하는 메모리는 해상도에 따라 결정되며 파일 절감률과 동일하게 줄어들지는 않는다.
- 추가 압축판은 콜라보의 색상표와 프레임 저장 순서를 바꿔 4,486,292바이트를 더 절약했다. 해상도, 48Hz 시간축, 대사와의 동기화 지점, 개별 프레임은 동일하다. 한 번에 읽는 압축 해제 페이지의 최대 크기가 384KiB에서 768KiB로 증가한다.

## 다시 빌드하기

프로젝트 최상위에서 실행한다. Node.js의 Zstd 지원과 설치된 Rojo를 사용한다. 다음 명령은 작업 폴더에서 새 로컬 파일을 만들며 원본 파일을 덮어쓰지 않는다.

```powershell
$before = 'C:/Users/user/Desktop/1/RummyChaos-6.0.0/RummyChaos-6.0.0-v10.rbxl'
$main = node scripts/cutins.cjs --place --lean-art "--from-place=$before"
if ($LASTEXITCODE -ne 0) { throw '기본판 빌드 실패' }
node scripts/verify-lean.cjs $before $main
if ($LASTEXITCODE -ne 0) { throw '기본판 원본 대조 실패' }
Write-Output $main
```

추가 압축판은 같은 원본에서 별도로 만든다.

```powershell
$extra = node scripts/cutins.cjs --place --lean "--from-place=$before"
if ($LASTEXITCODE -ne 0) { throw '추가 압축판 빌드 실패' }
node scripts/verify-lean.cjs $before $extra --lean
if ($LASTEXITCODE -ne 0) { throw '추가 압축판 원본 대조 실패' }
Write-Output $extra
```

`--from-place`는 개인 일러스트와 연출, 녹음 ID를 가져온다. 게임 코드와 규칙은 작업 폴더의 `src`에서 읽는다. 이후 게임 규칙이나 번역을 수정하면 이전 버전과 대조하는 검사에 차이가 표시되는 게 정상이다. 기본판은 원본에 들어 있는 연출 저장 형식을 그대로 가져오므로 v10과 동일한 형식을 유지하려면 v10 또는 v11 기본판을 사용한다.

## 검사 결과

- 두 빌드의 스크립트 각각 79개를 작업 파일과 대조했고 서버 규칙, 결제, 캐릭터 데이터와 녹음 ID가 포함된 73개 스크립트는 v10과 동일했다.
- 정지 이미지 26,043,152픽셀과 언어별 항목 34,830개를 대조했다. 콜라보 10종의 표시 프레임 1,826개와 정지 구간을 포함한 2,442개 시점을 검사했다.
- Luau에서 두 저장 형식의 모든 표시 프레임을 앞뒤로 탐색했다. 모의 UI로 손패, 오디오, 연출의 화면 회전과 자원 해제, 중복 재생 방지를 확인했다. 6.0 규칙 검사와 봇 대전 36개도 통과했다.

```powershell
node --test tests/pixel-codec.cjs tests/motion-pages.cjs
node scripts/seasonSix.cjs tools/luau.exe
$env:NODE_PATH = (Resolve-Path tools/node_modules).Path
$stage = Split-Path -Parent $main
$env:UI_SOURCE = Join-Path $stage 'src'
$env:PREVIEW_ATLAS = Join-Path $stage 'assets/packed'
node scripts/ui.cjs tools/luau.exe --motion-check --audit
node scripts/ui.cjs tools/luau.exe --cutin-check --audit
node scripts/ui.cjs tools/luau.exe --audio-check
node scripts/ui.cjs tools/luau.exe --rack-check --audit
```
