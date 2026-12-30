# 무량공처 모션 · 4.9

**도감 → 최강 고죠 사토루 → 미리보기 → 연출 재생**을 누르면 개인용 파일에 담긴 6초 장면이 시작됩니다. Studio에서 플레이 중에는 **F8 → 고죠 사토루 → 대사 듣기**도 사용할 수 있습니다. 미리보기를 닫으면 재생을 멈추고 텍스처를 해제합니다. 도감을 열어 둔 채 기기를 돌려도 장면과 대사를 처음부터 시작하지 않습니다.

## 실전에서 보이는 순간

- **C051 완성** 시 무량공처 장면과 조합 효과를 보여 줍니다.
- **C051의 반전 술식**과 **A164 영역 전개**에서 같은 대사를 사용합니다. 무하한 방어와 적청 융합 등은 기존의 짧은 기술 연출을 유지합니다. 한 매치에서 같은 녹음은 모든 좌석을 합쳐 최대 두 번 들립니다. 미리보기는 이 횟수를 쓰지 않습니다.
- 보드 안에 16대9 그림을 맞추고 원본 비율을 유지합니다. 첫 0.26초 동안 배경음을 낮추고 그 뒤부터 음성 재생 위치를 따릅니다. 녹음 4.04초 지점에 유리가 깨지는 순간과 작은 타격음을 맞춥니다. 음성을 끄거나 로드에 실패해도 장면이 끝납니다.
- 모션 자료가 없거나 기기에서 텍스처를 만들 수 없으면 기존 카드로 돌아갑니다. 동작 줄이기 설정도 존중합니다. 타일, 승점, 서버의 턴 처리에는 관여하지 않습니다.

## 파일 구성

저장소의 `play/RummyChaos.rbxl`에는 재생 코드와 공용 문장이 들어 있습니다. 개인 원화, 영상 프레임, 녹음 ID는 들어 있지 않습니다. 로컬 개인용 빌드에는 프레임이 포함되므로 별도 동영상 업로드가 필요 없습니다. 대사는 기존 Roblox 오디오 ID와 재생 권한을 사용합니다.

- M2 게시용 파일은 PC와 모바일에서 같은 프레임을 씁니다. 루피·나루토·탄지로·사이타마·스쿠나는 640×360, 나머지 다섯 연출은 576×324로 묶습니다. 기본 24fps에서 지정한 구간만 최대 48fps로 전환합니다. 5.3부터 모바일은 화면 갱신이 안정되면 중간 프레임을 표시하고 느려지면 기본 속도로 돌아갑니다. 대사와 효과음은 기존 48Hz 타임라인을 따릅니다.
- M1 보관본에는 PC와 모바일 해상도가 따로 들어 있습니다. 두 형식 모두 재생할 프레임의 가로 픽셀 묶음만 풀어 하나의 `EditableImage`에 씁니다. 프레임을 건너뛰어도 직전 화면에 의존하지 않습니다.
- 개인용 파일의 `ReplicatedStorage.ChaosMotion`이 접속자에게 복제됩니다. 원화와 프레임은 게시해도 되는 자료만 사용하세요.

## 게시용 게임 파일 만들기

이 프로젝트에서 쓰는 Node.js 24와 Rojo, FFmpeg, C++17 컴파일러가 필요합니다. 최초 한 번 `scripts/motion-pack.cpp`를 컴파일해 Windows에서는 `tools/compact-pack.exe`, 그 외에는 `tools/compact-pack`에 둡니다. 실행 파일 경로는 환경 변수 `ROJO`, `FFMPEG`, `MOTION_PACK`으로 직접 지정할 수 있습니다.

```powershell
npm install --prefix tools @napi-rs/canvas pngjs
$env:NODE_PATH = (Resolve-Path tools/node_modules).Path
node scripts/cutins.cjs assets/collab/private/Recordings.luau --compact
```

마지막 줄의 경로가 새 로컬 `.rbxl`입니다. Rojo가 만든 큰 속성 블록을 Zstd로 다시 압축하고 복원 결과를 대조한 뒤 [Roblox의 게시 한도](https://create.roblox.com/docs/projects/place-files)인 104,857,600바이트 미만일 때만 파일을 내보냅니다. Studio에서 기존 장소를 직접 게시하거나 덮어쓰지 않습니다.

- 루피·나루토·탄지로·사이타마는 `assets/collab/source`의 얼굴 원화를 사용합니다. 스쿠나는 같은 폴더의 `sukuna.jpg`와 `sukuna-grin.jpg`를 함께 사용합니다. 이 다섯 연출은 `scripts/cinematics`에서 직접 렌더링하므로 기존 전투 영상이 섞이지 않습니다.
- 나머지 연출은 `assets/collab/private/<이름>.mp4` 또는 `assets/collab/private/packed`의 기존 M1에서 읽습니다. 열 편의 원화와 모션 자료를 로컬에 준비하세요.
- `--compact`를 생략하면 아래 절차처럼 Rojo 프로젝트 경로를 출력합니다. 해당 모드는 `assets/collab/private/shared/<이름>.m2`가 있으면 우선 사용하고, 없으면 기존 M1 자료를 사용합니다. 연출 코드를 고친 후에는 `--compact`로 다시 렌더링합니다.

## 개인용 빌드 재생성

로컬의 `assets/collab/source/gojo.png`, `assets/collab/private/gojo-motion.bin`과 별도 녹음 설정의 `A164` 항목을 사용합니다. Node.js 24 이상과 Rojo가 필요합니다. 저장소 루트에서 실행합니다. 예시의 녹음 설정 파일 경로는 로컬 파일에 맞게 지정합니다.

```powershell
npm install --prefix tools @napi-rs/canvas pngjs
$env:NODE_PATH = (Resolve-Path tools/node_modules).Path
$recordings = 'assets/collab/private/Recordings.luau'
$copy = node scripts/cutins.cjs $recordings
if ($LASTEXITCODE -ne 0) { throw '개인용 자료 조립 실패' }
rojo build "$copy/default.project.json" -o tools/RummyChaos-Personal.rbxl
```

### 모션 원본을 교체할 때

이미 `gojo-motion.bin`이 있으면 이 단계는 생략합니다. 6초, 48 fps, 16대9 영상이 입력입니다. 원본 영상의 오디오는 추출하지 않습니다. C++17과 FFmpeg가 있는 환경에서 실행합니다.

```sh
ffmpeg -i assets/collab/private/gojo.mp4 -an -vf "scale=1024:576:flags=lanczos:in_color_matrix=bt709:out_range=full,format=rgba" -f rawvideo tools/gojo.rgba
c++ -O3 -std=c++17 scripts/motion-pack.cpp -o tools/motion-pack
tools/motion-pack tools/gojo.rgba assets/collab/private/gojo-motion.bin 288
```

Windows의 Visual Studio 개발자 명령 프롬프트에서는 `cl /std:c++17 /EHsc /O2 /Fetools\motion-pack.exe /Fotools\motion-pack.obj scripts\motion-pack.cpp`로 컴파일할 수 있습니다. 새 파일을 만든 뒤 개인용 빌드를 다시 생성합니다.

## 자동 확인

- `node scripts/ui.cjs --motion-check`로 합성 프레임의 색상, 화면 비율, 음성 동기화, 재생 횟수, 화면 회전, 메모리 부족, 누락된 프레임과 종료 처리를 검사합니다.
- `node scripts/verify.cjs tools/check.rbxlx --public`으로 공개 XML 파일에 개인 자료가 들어가지 않았는지 확인합니다. 개인용 XML은 빌드에 사용한 임시 폴더에서 검증 스크립트와 XML의 절대 경로를 지정하고 `--public`을 생략합니다. 이때 실제 압축 데이터를 풀어 프레임 수와 길이를 검사합니다.
