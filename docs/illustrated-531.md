# 5.3.1 개인 일러스트 빌드

**이 문서와 소스는 개발용입니다.** 실행할 때는 별도 제공한 `RummyChaos-5.3.1-Illustrated.rbxl`을 엽니다. 이미지 폴더는 실행에 필요하지 않습니다. 녹음은 기존 Roblox 오디오 ID와 이용 권한을 사용합니다. 배포·실결제는 수행하지 않습니다.

## 같은 파일에서 이어서 빌드

PowerShell을 프로젝트 루트에서 열고 아래 명령을 사용합니다. 배포본을 복사해 온 경우 SourceKit의 상위 폴더에 맵을 둡니다. Node.js 26.13과 Rojo 7.8.1로 실행했습니다. Rojo는 PATH 또는 프로젝트의 `tools/rojo.exe`에서 찾습니다.

```powershell
$map = (Resolve-Path '../RummyChaos-5.3.1-Illustrated.rbxl').Path
node scripts/cutins.cjs --place --slim "--from-place=$map"
```

출력 마지막 줄에 `tools/cutins-.../RummyChaos-Personal.rbxl`이 표시됩니다. 별도의 작업 폴더를 만들며 원본 파일을 덮어쓰지 않습니다. 엔진과 UI 코드는 현재 프로젝트에서 가져옵니다. 맵에서 읽은 코드를 실행하지 않습니다. 기존 인물 10명, 영상, 녹음 슬롯, 로비 그림, 일러스트 세 장이 포함됩니다. 캐릭터별 좌표는 이번 판형의 고정된 값으로 새로 만듭니다. 다른 판형을 쓸 때는 좌표와 버전을 함께 관리하세요.

## 일러스트 교체

PNG에서 다시 만들 때는 `pngjs@7.0.0`과 `@napi-rs/canvas@0.1.80`이 필요합니다. 두 모듈이 프로젝트에 없으면 별도 도구 폴더에 설치할 수 있습니다.

```powershell
npm install --prefix tools --no-save pngjs@7.0.0 @napi-rs/canvas@0.1.80
$env:NODE_PATH = (Resolve-Path 'tools/node_modules').Path
$art = (Resolve-Path '../ArtistKit/original').Path
node scripts/cutins.cjs --place --slim "--from-place=$map" "--characters=$art"
```

- `ensemble-original.png`은 1672×941 원화입니다. `gojo-reactions.png`은 정사각형 두 칸을 이은 2대1 투명 이미지입니다. 이 보조 파일을 생략하면 원화 기반 14개 표정과 8개 타일만 들어갑니다.
- 고정 좌표와 타일 마감은 `scripts/character-art.cjs`에 있습니다. 숫자와 색상 기호는 `src/client/Kit.luau`에서 별도 레이어로 그립니다. 손패 타일 크기와 입력 범위는 기존 값을 따릅니다.
- 새 스킨은 타일에만 장착합니다. 일반 감정 표현 1–16번은 유지되며, 화면에 표시되는 순서와 서버로 보내는 번호를 구분합니다. 새 그림은 관리자 미리보기용으로 설정했고 원본 프로젝트의 `CharacterPacks.luau`는 비어 있습니다. 공개 빌드 검사에서 개인 데이터가 있으면 실패합니다.
- `--slim`은 같은 크기와 타임라인을 유지하면서 사용하지 않는 사전 항목을 비우고 최대 12프레임, 384KiB 이내로 묶습니다. 한 페이지씩 읽습니다. 구버전 M1, M2도 재생합니다. M3가 더 커지는 트랙은 M2로 둡니다.

## 코드와 검사

SourceKit은 수정된 작업 트리의 게임 소스와 빌드용 기본 텍스처입니다. 함께 든 `changes.patch`는 저장소 커밋 `ea2a3fc6e33c496cab0f72d81c1ed262da92ce10`부터의 변경분을 별도 보관한 것으로, 기존 5.3.1 시네마틱 작업도 포함합니다. SourceKit 자체에는 패치를 다시 적용할 필요가 없습니다. 개인정보가 담긴 개인 맵이나 원화를 공개 브랜치에 넣지 마세요.

아래 명령으로 로컬 검사할 수 있습니다. `$stage`에 직전 빌드가 출력한 맵의 상위 폴더를 지정합니다. Luau CLI는 `tools/luau.exe` 경로를 사용했습니다.

```powershell
$stage = (Get-ChildItem -Path tools -Directory -Filter 'cutins-*' | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
$env:UI_SOURCE = Join-Path $stage 'src'
$env:PREVIEW_ATLAS = Join-Path $stage 'assets/packed'
node scripts/server.cjs tools/luau.exe
node scripts/ui.cjs tools/luau.exe --wardrobe --device=pc,iphone-landscape,iphone-portrait --dump
node scripts/preview.cjs wardrobe- swatch-
node --test tests/motion-pages.cjs tests/place-media.cjs tests/retake-motion.cjs
```

전체 소스에서 개인 일러스트를 뺀 기본 프로젝트도 따로 빌드할 수 있습니다. 기본 프로젝트를 열면 개인 영상과 녹음은 비어 있습니다. 개인 버전을 확인할 때는 위 맵 파일을 사용하세요.
