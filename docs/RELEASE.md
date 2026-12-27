# RUMMY CHAOS 4.0 · 달빛 옥상

[플레이와 조작](../README.md) · [전체 도감](../CATALOG.md) · [Studio 장소 파일](../play/RummyChaos.rbxl)

## 화면 개편

- **전체 화면**. PC와 휴대폰 모두 게임 화면이 창 맨 위부터 끝까지 채웁니다. 좌석, 남은 시간, 차례, 메뉴는 Roblox 버튼과 같은 맨 윗줄에 놓입니다. 휴대폰에서는 배경이 노치와 홈 바 뒤까지 이어지고 Roblox 기본 UI를 전부 끕니다. [Roblox 로고 버튼은 공개된 설정으로 끌 수 없어](https://create.roblox.com/docs/reference/engine/enums/CoreGuiType) 그 버튼의 실제 너비를 읽고 자리를 비웁니다. PC에서는 채팅을 켜 두므로 메뉴와 채팅 버튼 자리까지 비웁니다.
- **홈 화면**. [방 목록](../src/client/Home.luau)을 왼쪽의 큰 판 하나에 모으고 오른쪽에는 그림과 로고를 둡니다. 빈자리가 있는 방이 위에 오고, 인원과 몇 점 내기인지, 추천 조합을 켰는지 한 줄에서 보입니다. 세로 화면은 위에 그림과 로고, 아래에 방 목록을 둡니다.
- **하나로 맞춘 메뉴**. 홈과 경기에서 같은 자리에 같은 메뉴가 나옵니다. 넓은 PC 화면은 표현, 꾸미기, 설정, 도감, 규칙 다섯 개이고 휴대폰, 태블릿과 세로 창은 표현과 메뉴 두 개입니다. 소리는 설정에서 바꿉니다. 관리자에게는 홈과 연습실에서 규칙 자리에 관리자 버튼이 나옵니다.
- **커진 테이블**. PC에서는 남는 높이를 모두 테이블에 씁니다. 1057×543 창에서 테이블 높이가 이전의 약 1.7배입니다. 내 증강은 손패 제목 줄로 옮겼고, 관전할 때는 손패 자리까지 테이블이 됩니다.
- **가로와 세로**. 세로는 점수판, 테이블, 손패, 큰 버튼 세 개 순서입니다. 가로는 점수판과 시계를 맨 윗줄에 합치고 큰 버튼을 오른쪽에 세웁니다. 회전해도 고른 패와 배치는 그대로입니다.
- **덜 헷갈리게**. 지금 쓸 수 있는 편집 버튼만 나타납니다. 낼 수 있는 조합이 있는데 **패 먹기**를 누르면 한 번 더 확인합니다. 빈 테이블에는 두 가지 기본 조합을 타일 그림으로 보여 줍니다.
- **새 그림**. 오래된 카드 클럽을 떠올리며 짙은 옻칠 판, 놋쇠 테두리, 녹색 펠트로 모든 화면을 다시 그렸습니다. 버튼은 금박 선을 두른 차분한 색으로 맞추고, 로고와 타일 숫자, 발동 글자는 새긴 듯한 세리프체로 바꿨습니다. 증강 카드는 실버, 골드, 프리즘, 초월마다 틀이 다릅니다. A159~A172와 C051~C053에는 전용 그림을 넣었습니다.
- **증강 5종과 콜라보 3종**은 발동자에서 실제 표적까지 이어지는 [전용 연출](activation-vfx.md)을 사용합니다. Studio 플레이 중 F8로 확인할 수 있습니다. 모션 줄이기에서는 결과 표시만 짧게 남깁니다. 성진우, 고죠, 손오공 콜라보는 다른 콜라보와 같은 재료 충돌과 제목 띠 안에서 전용 장면을 보여 줍니다.
- **일반 조합과 제출**에서는 칭찬, 축포, 섬광을 없앴습니다. 판이 끝나면 승자와 승점을 작게 표시합니다. 기존 최종 결과 화면은 유지합니다.

## 이번 업데이트

증강 172종 중 50종은 직접 사용하고 122종은 자동 발동합니다. 콜라보 32종은 골드 10종, 프리즘 13종, 초월 9종입니다.

A159~A172와 콜라보 C051~C053은 성장, 손패 반전, 충전과 함정을 다루는 각성 증강입니다. 나 혼자만 레벨업의 경험치와 그림자 추출의 병사는 매치가 끝날 때까지 유지되고 나머지 상태는 판마다 초기화됩니다. 로직은 [Awakened](../src/server/Awakened.luau)에 있습니다.

A151~A158과 [판 중 금고](../README.md)를 추가했습니다. 금고는 판마다 한 번만 열리며, 서버가 손패와 잔액을 확인한 뒤 골드를 차감합니다. 하우스 브레이커와 대륙 횡단 특급은 각 판에서 한 번 발동합니다.

앞서 추가된 A145~A150은 폭탄을 심거나 상대 패를 낚아 조합을 만들 수 있습니다. [트리플 폭파쇼와 달빛 금고 대탈주](../README.md#신규-콜라보)는 각각 한 판에 한 번 발동합니다. 이전에 변경한 턴 시간 관련 증강은 아래에서 확인할 수 있습니다.

| 번호 | 증강 | 새 효과 |
| --- | --- | --- |
| A045 | 반송 딱지 | 다음 직접 공격에서 한 장을 빼서 공격자에게 돌려줍니다. |
| A051 | 짝패 자석 | 고른 패를 남겨 두고 다른 일반 패를 같은 숫자, 다른 색 패로 교환합니다. |
| A055 | 위조 전문가 | 내 일반 패를 상대의 무작위 일반 패와 같은 숫자·색으로 바꿉니다. |
| A056 | 와신상담 | 두 번 연속 기본 턴에 패를 내지 못하면 자유 변환권을 받습니다. |
| A058 | 불꽃놀이 | 조커 없이 같은 색 5연속 이상을 내면 조커 변환과 반자유 변환권을 받습니다. |
| A120 | 동전의 뒷면 | 첫 기본 턴 패스 때 반자유 변환권과 한 장 공격 중 하나가 50%씩 나옵니다. |

- 패를 직접 맞바꾸는 **소매 속 한 수**, 높은 패를 교환하는 **야시장 바꿔치기**, 숫자만 바꾸는 **가면 무도회**와 첫 교란을 무효화하는 **빈 소매**을 추가했습니다. **장발장**은 상대 수동 능력 한 번의 사용 가능 횟수만 이전합니다. 대상이 없으면 반자유 변환권을 받습니다.
- **폭탄 배송**은 기본 턴에만 판당 두 번 발동합니다. **색맹**과 **2장 콤보**의 단독 사용은 턴당 한 묶음, 판당 두 묶음으로 제한합니다. 조커의 축복 → 광대 형제 → 조커 군단은 판 시작 시 일반 패를 각각 1장, 2장, 4장 조커로 바꿉니다. 상위 조합이 앞 단계를 대체합니다.
- **달빛 강탈단**과 **열세 시의 종**은 각각 3개, 4개의 증강이 있어야 발동합니다. 재료 아이콘이 모인 뒤 아이콘과 파동이 퍼지고, 실제로 받은 타일 수는 상대 점수판에 표시합니다. 모션 줄이기 설정에서는 짧은 배너를 사용합니다.
- 기본 턴은 60초, 추가 턴은 30초로 고정했습니다. 판 전체 제한은 480초입니다. 방장이 추천 조합을 켠 방에서만 자기 차례에 초안을 요청할 수 있습니다. 서버가 유효성을 확인한 뒤 요청자에게만 보냅니다.

## 화면과 참고 자료

카드의 광택, 테두리, 발동 입자를 분리하고 타일·테이블·프로필을 따로 입히도록 만들었습니다. 마감과 효과를 조합하는 방식을 [MARVEL SNAP의 카드 업그레이드 안내](https://marvelsnap.com/fntyspltlglpg/)에서 참고했습니다. 완성하기 어려운 조합에 큰 보상을 두고 발동 난도와 효과량을 따로 조절하는 방향은 [전략적 팀 전투 19.2 패치의 프리즘 특성 조정](https://teamfighttactics.leagueoflegends.com/en-ph/news/game-updates/teamfight-tactics-patch-19-2/)을 참고했습니다.

이번 그림은 세 게임의 표현 방식을 본떴습니다. 등급마다 다른 카드 틀은 전략적 팀 전투의 증강 선택, 카드 마감과 타격감은 MARVEL SNAP, 금색 테두리와 발동 컷인은 유희왕 마스터 듀얼입니다. 색과 글자는 1920년대 카드 상자와 클럽 간판처럼 차분하게 맞췄습니다. 이 게임들의 이미지, 로고, 캐릭터는 가져오지 않았습니다.

옥상 배경, 심벌 48개, 고양이 표정 16개, 장식 프레임 18개는 내장 이미지 도구로 만들었습니다. 버튼과 패널, 카드 틀, 이펙트, 로고, 입체 한글, 새 심벌 20개는 [그리기 스크립트](../scripts/art)로 그렸습니다. 글자 모양에는 [Abril Fatface](https://github.com/google/fonts/tree/main/ofl/abrilfatface)(로고와 타일 숫자)와 [나눔명조](https://github.com/google/fonts/tree/main/ofl/nanummyeongjo)(발동 글자)를 썼고 둘 다 SIL Open Font License 1.1 글꼴입니다. [PNG 원본 14장](../assets/original)과 [제작 방법](../assets/prompts.md)을 보관합니다. 테마별로 색과 문양이 달라져도 타일의 네 가지 게임 색과 기호는 유지합니다.

[모바일 입력](../src/client/Mobile.luau)은 한 번에 포인터 하나만 추적합니다. 손패를 바로 끌어 빈 곳에 놓거나 기존 조합에 끼울 수 있습니다. 테이블은 조합이 늘어나면 크기를 자동으로 맞추고 손패는 화살표로 페이지를 넘깁니다. 기기 방향을 따라 화면을 다시 배치하고 이동용 가상 조이스틱을 숨깁니다. [Roblox 화면 방향](https://create.roblox.com/docs/reference/engine/enums/ScreenOrientation)과 [GuiService](https://create.roblox.com/docs/reference/engine/classes/GuiService)를 사용합니다.

## 게시와 권한

이 저장소는 빌드된 장소 파일을 제공합니다. GitHub 머지는 Roblox 경험 게시나 판매 개시를 수행하지 않습니다.

1. **그림 표시**. [Art](../src/client/Art.luau)가 내장된 14개 이미지의 99개 저장 값을 읽습니다. [EncodingService](https://create.roblox.com/docs/reference/engine/classes/EncodingService)로 압축을 풀고 클라이언트에서 필요한 이미지만 한 번씩 만듭니다. 게시 환경의 기본 설정에서는 이미지 생성이 제한됩니다. 경험의 사용 자격과 약관을 확인한 후 Creator Dashboard의 Configure → Settings → Enable Mesh / Image APIs 또는 Studio의 Experience Settings → Security → Allow Mesh / Image APIs 설정을 확인하세요. [Roblox EditableImage 안내](https://create.roblox.com/docs/reference/engine/classes/EditableImage) 14장을 모두 펼치면 RGBA 픽셀 기준 약 27.3MB입니다. 기기의 이미지 메모리가 모자라면 만들지 못한 그림만 기본 도형으로 바뀝니다. Studio에는 이 제한이 없으므로 저사양 휴대폰에서 따로 확인하세요.
2. **호스팅 이미지**. 승인된 Roblox 이미지 ID를 사용하는 경우 `node scripts/atlas.cjs --hosted`로 `tools/hosted`에 같은 크기의 업로드용 PNG를 내보냅니다. 이미지마다 [Art의 hosted](../src/client/Art.luau)에 해당 ID를 지정합니다. 내장 이미지를 만들 수 없으면 기본 도형과 텍스트로 조작을 유지합니다.
3. **관리자**. Studio에서는 전부 체험 가능합니다. 비공개·예약 서버에서는 개인 소유 경험의 제작자 또는 [CommerceConfig](../src/server/CommerceConfig.luau)의 `admins`에 등록한 사용자 ID만 허용합니다. 그룹 소유 경험은 사용자 ID를 명시합니다. 공개 서버에서는 허용 목록과 무관하게 차단합니다. [연습실](../src/server/Lab.luau)의 경기, 이모티콘, 스킨은 본 경기와 분리하며 관리자 착용은 저장하지 않습니다.
4. **모바일 접속**. 게시할 경험에서 휴대폰·태블릿을 지원 장치로 지정합니다. 기기별 여백, 회전 전환, 드래그와 손패 페이지 전환는 실기기에서 확인할 항목입니다.

## 외형과 판매

- 여섯 팩은 각각 타일 3종, 테이블 3종, 프로필 3종, 이모티콘 2종으로 구성이 고정됩니다. 기본 4개 테마와 이모티콘 4종은 무료입니다. 일반 사용자는 판매 준비 중인 외형을 미리 볼 수 있습니다.
- 현재 `salesEnabled = false`이고 여섯 패스 ID가 모두 0입니다. Roblox 구매창이 열리지 않습니다. 나중에 판매하려면 해당 경험의 각 패스 ID를 설정하고 스테이징 경험에서 가격, 권한, 재접속을 확인합니다. [Roblox 패스 안내](https://create.roblox.com/docs/production/monetization/passes)
- 구매 버튼은 판매를 켰을 때 대기실에만 나타납니다. 클라이언트가 현재 가격을 조회하고 [서버](../src/server/Dressing.luau)가 소유 여부를 다시 확인합니다. 일반 계정의 저장 데이터에는 착용한 외형 ID만 기록합니다. [MarketplaceService](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService)
- 골드 구매, 유료 증강, 유료 추첨 경로는 없습니다. 미스터리 팩의 재화는 경기에서 벌어야 합니다. 유료 재화를 추가할 경우 간접 구매까지 포함하는 [Roblox 유료 무작위 아이템 정책](https://create.roblox.com/docs/production/monetization/paid-random-items)을 다시 검토해야 합니다.

## 자동 검사 결과

| 범위 | 결과 |
| --- | --- |
| 게임 로직 | 증강 172종 장착, 50종 수동 사용, 콜라보 32종, 시작 선택 1,800세트 통과 |
| 승리 판정 | 2·3·4인 마지막 제출 618건 통과. 반사로 승리가 취소되는 경우 포함 |
| 흐름 | 4인 봇 매치 37회, 조합 회귀 26건, 무작위 테이블 120개 완전 탐색 대조 통과 |
| 서버 | 공개·비공개·Studio 권한, 결제 잠금, 저장·재접속, 관전, 관리자 격리, 꾸미기와 이모티콘 검사 통과 |
| 화면 | 휴대폰 5종, 태블릿 2종, PC 창 4종 배치와 터치 조작 검사 통과. 왼쪽 위 버튼 자리에 게임 UI가 겹치지 않는지, 홈과 경기의 메뉴가 같은 자리에 있는지, 연출이 끝난 뒤 화면에 남지 않는지 포함. [신규 연출 검증 내역](activation-vfx.md) |
| 카드 | 14개 크기에서 4,816개 배치와 문구 40,743개를 근사 측정했습니다. 글자 자동 축소 적용 후 넘침 0건 |
| 패키지 | Rojo XML 빌드에서 런타임 소스 45개 대조, 텍스처 14장 총 6,834,688픽셀 복원 |

위 결과는 Luau CLI와 모의 Roblox 서비스에 기반합니다. UI 이미지는 실제 위젯 트리와 패키지 픽셀로 다시 그렸습니다. [4.8초 연출](combos.webp)은 4인 예시 경기의 실제 이벤트를 20fps로 샘플링한 것입니다. Studio 화면, 실기기, 공개 서버, 실제 DataStore와 결제는 검증 범위에서 제외했습니다.

## 밸런스 비교

[비교 스크립트](../tests/balance.luau)는 48개 시드에서 2인 좌석을 맞바꿔 구성마다 96판을 실행합니다. 상대는 증강 없이 시작합니다. 상점 없이 한 판씩, 정해진 행동을 하는 단순 봇으로 비교했습니다.

| 시작 구성 | 행동당 12초 가정, 96판 중 승리 | 행동당 2초 가정, 96판 중 승리 |
| --- | ---: | ---: |
| 증강 없음 | 48 | 48 |
| A003 | 59 | 55 |
| A013 | 54 | 45 |
| A083 | 65 | 45 |
| A111 | 60 | 43 |
| A101 | 46 | 48 |
| A123 | 53 | 52 |
| A139 | 48 | 47 |
| C004 | 67 | 49 |
| C045 | 69 | 43 |
| C046 | 71 | 49 |

두 설정은 봇의 행동 간격만 바꿉니다. 게임 턴 제한은 같습니다. 12초 설정 1,056판 중 1,052판은 시간으로, 2초 설정에서는 대부분 더미 소진으로 끝났습니다. 봇이 복잡한 재배치와 변환권 사용을 충분히 하지 못해 사람의 승률로 해석하기 어렵습니다. 12초 설정에서 광대 형제의 조커 변환을 4장, 3장, 2장으로 바꿨을 때 각각 83승, 77승, 67승이었습니다. 최종 빌드는 광대 형제 2장, 상위 조커 군단 4장을 적용합니다.

## 빌드 재현

이번 연출 빌드에는 Rojo 7.8.1, Luau CLI, Node.js 26.13.0을 사용했습니다. 텍스처 및 미리보기 도구에는 Node.js 24 이상을 권장합니다. 저장된 텍스처가 있으므로 장소 파일만 빌드할 때는 Rojo만 필요합니다. 명령은 저장소 루트에서 실행합니다.

```sh
rojo build -o play/RummyChaos.rbxl
luau-compile --null src scripts tests
luau tests/midnight.luau
luau tests/hint.luau
luau tests/smoke.luau
luau tests/balance.luau -a 48 12
luau tests/balance.luau -a 48 2
node scripts/server.cjs
node scripts/ui.cjs
node scripts/ui.cjs --fallback
node scripts/ui.cjs --fx-check
node scripts/ui.cjs --fx-check --fallback
rojo build -o tools/check.rbxlx
node scripts/verify.cjs
luau scripts/catalog.luau > CATALOG.md
```

명령을 실행하기 전에 `tools` 폴더가 없으면 만드세요. Luau 실행 파일이 PATH에 없으면 서버와 화면 검사 스크립트 첫 인자로 파일 경로를 넘길 수 있습니다. 일부 Windows용 Luau CLI에서 한글 경로를 읽지 못하면 같은 소스의 영문 경로 복사본에서 실행합니다.

아래 명령은 원본 그림을 바꾸거나 화면 미리보기를 다시 만들 때만 사용합니다. `--fallback`은 이미지 할당 실패를 의도적으로 재현하므로 텍스처 경고가 출력됩니다.

```sh
npm install --no-save --package-lock=false pngjs@7.0.0 @napi-rs/canvas@0.1.80
LETTERING=글꼴폴더 node scripts/art/build.cjs
node scripts/atlas.cjs --hosted
node scripts/ui.cjs --audit
node scripts/ui.cjs --clip
node scripts/preview.cjs
node scripts/ui.cjs --effects
node scripts/preview.cjs
node scripts/ui.cjs --activation
node scripts/preview.cjs act- hit-
node scripts/docs.cjs
node scripts/ui.cjs --reel
node scripts/preview.cjs clipfx
node -e "require('node:fs').copyFileSync('tools/preview/activation.webp','docs/activation.webp')"
```

`LETTERING`에는 `AbrilFatface-Regular.ttf`와 `NanumMyeongjo-ExtraBold.ttf`가 있는 폴더를 지정합니다. `scripts/art/build.cjs`는 [Sprites](../src/client/Sprites.luau)의 좌표도 다시 쓰므로 `scripts/atlas.cjs`를 이어서 실행해야 합니다. `--effects`는 발동 연출마다 정지 화면을 남기고, `scripts/docs.cjs`는 이 문서의 그림을 다시 만듭니다. 미리보기는 `tools/preview`에 생성됩니다. Windows가 아니라면 `PREVIEW_FONTS`에 `latin.ttf`, `500.ttf`, `700.ttf`, `900.ttf`가 있는 폴더를 지정하세요. 카드 글꼴 검사는 Windows의 Arial과 맑은 고딕을 기준으로 하므로 다른 환경에서는 결과가 달라질 수 있습니다.
