# 러미 카오스 5.3.6

## 게임 열기

Roblox Studio에서 `RummyChaos-5.3.6.rbxl`을 열면 그림과 연출이 들어 있는 게임을 확인할 수 있습니다. 5.3.5 파일은 그대로 보관했습니다. 이 빌드는 로컬 파일이며 새로 게시하지 않았습니다.

## 콜라보 연출

- **야가미 라이토**　처음 공책을 펼치고 적는 장면은 유지했습니다. 종이가 넘어가면 라이토와 류크가 함께 등장합니다. 류크의 눈빛에서 라이토의 얼굴로 다가가고, 약 3.75초에 펜 끝과 붉은 빛이 지나간 뒤 두 인물을 다시 보여 줍니다.
- **태양의 신 니카**　달 앞에 떠오른 실루엣에서 웃는 얼굴로 다가갑니다. 약 3.1초에 구름이 화면을 덮으면서 두 번째 그림으로 바뀌고, 약 4.23초에 빛과 파편이 퍼집니다. 이전 연출과 도감 그림을 교체했습니다.
- **스쿠나**　복마어주자 글씨가 보드 여백에 겹쳐 보이지 않게 했습니다. 짧은 연출에서도 글자를 한 번만 그립니다.

라이토는 208장, 니카는 214장을 사용하며 두 장면 모두 5.5초입니다. 그림에 기술명이 나타나는 순간 설명란 제목은 **판승 조건**으로 바뀝니다. 기존 음성, 효과음, 승리 조건과 발동 시점은 유지됩니다. 도감의 작은 그림과 큰 그림, 모션을 줄인 화면도 같은 새 그림을 사용합니다.

## 손패와 플레이 기록

두 줄 손패에서 선택할 때 타일 위치는 유지됩니다. 눌렀던 칸 안에서 손가락이 조금 움직여도 체크할 수 있습니다. 드래그 중에는 이동 중인 패만 보이며 놓기 전에 취소하면 원래 자리에 다시 보입니다. 같은 색과 숫자의 두 타일은 따로 선택됩니다.

플레이 기록에는 이번 판의 행동을 최신순으로 표시합니다. 휴대폰에서는 메뉴를 열고, PC에서는 보드 옆을 확인하세요. 짧은 창에서는 표시할 수 있는 행 수가 줄어듭니다.

## 미리보기

`ArtistKit/index.html`에서 세로, 가로, PC를 선택하면 각 화면에서 두 연출을 재생할 수 있습니다. 왼쪽과 오른쪽 방향키로 장면을 넘깁니다. 맨 위의 영상 링크를 선택하면 그림만 따로 볼 수 있습니다. 미리보기는 저장한 프레임과 게임 UI 코드를 사용해 만든 무음 예시입니다. 실제 기기 녹화는 포함하지 않았습니다.

## 소스와 재빌드

`SourceKit`에는 공개용 소스, 테스트, 변경 패치가 들어 있습니다. 개인용 일러스트와 녹음 설정은 별도로 보관합니다. 그림과 음성 연결을 유지해 다음 버전을 만들 때는 완성된 5.3.6 파일을 입력으로 사용하세요.

```powershell
node scripts/cutins.cjs --slim --place "--from-place=C:/Users/user/Desktop/1/RummyChaos-5.3.6/RummyChaos-5.3.6.rbxl"
```

위 명령은 Rojo와 Zstandard를 지원하는 Node.js가 준비된 개발 폴더에서 사용합니다. 원본 PNG에서 두 연출을 다시 그릴 때에는 `scripts/illustrated-takes.cjs`에 캐릭터 키, 로컬 원화 폴더, 출력 폴더, 기준 게임 파일을 차례로 전달합니다. 키는 `light`와 `luffy`입니다. 원화 파일명은 `verdict.png`, `dawn-moon.png`, `dawn-break.png`입니다. `MOTION_PACK` 환경 변수로 패커 실행 파일을 지정할 수 있습니다. 새 인코딩에는 캔버스 모듈과 전용 패커가 필요합니다.

```powershell
node scripts/illustrated-takes.cjs light assets/collab/private/encore tools/retakes-536 previous.rbxl
node scripts/illustrated-takes.cjs luffy assets/collab/private/encore tools/retakes-536 previous.rbxl
node scripts/cutins.cjs --slim --place --from-place=previous.rbxl --retakes=tools/retakes-536 --only=light,luffy
```

세 명령의 `previous.rbxl`은 같은 기준 파일이어야 합니다. 기준 파일과 새 그림, 연출 중 하나라도 저장된 지문과 다르면 적용 전에 빌드를 중단합니다.
