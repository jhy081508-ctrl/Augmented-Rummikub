# 무량공처 모션 · 4.9

**도감 → 최강 고죠 사토루 → 미리보기 → 연출 재생**을 누르면 개인용 파일에 담긴 6초 장면이 시작됩니다. Studio에서 플레이 중에는 **F8 → 고죠 사토루 → 대사 듣기**도 사용할 수 있습니다. 미리보기를 닫으면 재생을 멈추고 텍스처를 해제합니다. 도감을 열어 둔 채 기기를 돌려도 장면과 대사를 처음부터 시작하지 않습니다.

## 실전에서 보이는 순간

- **C051 완성** 시 무량공처 장면과 조합 효과를 보여 줍니다.
- **C051의 반전 술식**과 **A164 영역 전개**에서 같은 대사를 사용합니다. 무하한 방어와 적청 융합 등은 기존의 짧은 기술 연출을 유지합니다. 한 매치에서 같은 녹음은 모든 좌석을 합쳐 최대 두 번 들립니다. 미리보기는 이 횟수를 쓰지 않습니다.
- 보드 안에 16대9 그림을 맞추고 원본 비율을 유지합니다. 첫 0.26초 동안 배경음을 낮추고 그 뒤부터 음성 재생 위치를 따릅니다. 녹음 4.04초 지점에 유리가 깨지는 순간과 작은 타격음을 맞춥니다. 음성을 끄거나 로드에 실패해도 장면이 끝납니다.
- 모션 자료가 없거나 기기에서 텍스처를 만들 수 없으면 기존 카드로 돌아갑니다. 동작 줄이기 설정도 존중합니다. 타일, 승점, 서버의 턴 처리에는 관여하지 않습니다.

## 파일 구성

저장소의 `play/RummyChaos.rbxl`에는 재생 코드와 공용 문장이 들어 있습니다. 개인 원화, 영상 프레임, 녹음 ID는 들어 있지 않습니다. 로컬 개인용 빌드에는 프레임이 포함되므로 별도 동영상 업로드가 필요 없습니다. 대사는 기존 Roblox 오디오 ID와 재생 권한을 사용합니다.

- PC는 1024×576에서 기본 24 fps, 눈과 파편이 빠르게 움직이는 구간은 48 fps입니다. 터치 기기와 큰 텍스처를 할당할 수 없는 PC는 512×288에서 24 fps를 사용합니다.
- 두 크기 모두 같은 색상 사전을 사용합니다. 화면을 그릴 때 현재 프레임의 가로 픽셀 묶음만 풀어 하나의 `EditableImage`에 씁니다. 프레임을 건너뛰어도 직전 화면에 의존하지 않습니다.
- 개인용 파일의 `ReplicatedStorage.ChaosMotion`에는 두 해상도의 압축본이 함께 들어갑니다. 이 폴더는 접속자에게 복제됩니다. 개인용 빌드의 원화와 프레임은 외부에 공개하지 않을 자료라면 로컬에서만 사용하세요.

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
