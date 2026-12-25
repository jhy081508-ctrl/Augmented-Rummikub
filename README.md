# RUMMY CHAOS

2~4명이 각자 12장의 숫자 타일로 시작해 3승을 먼저 거두는 Roblox 보드게임 프로토타입(v3.0)입니다. 판 사이에 증강체를 고르고, 증강체를 모아 콜라보를 완성하세요.

[**Roblox Studio 실행 파일 받기**](https://github.com/jhy081508-ctrl/Augmented-Rummikub/raw/refs/heads/main/play/RummyChaos.rbxl)  ·  [증강체 112종과 콜라보 23종 도감](CATALOG.md)

![RUMMY CHAOS 대기실](docs/lobby.png)

| 공용 테이블과 손패 | 증강체 상점 |
| --- | --- |
| [![4인 대전](docs/table.png)](docs/table.png) | [![증강체 상점](docs/shop.png)](docs/shop.png) |

위 화면은 이전 버전에서 만든 미리보기라 지금 화면과 다릅니다.

## 바로 시작하기

1. 위 링크로 게임 파일을 내려받아 Roblox Studio에서 엽니다.
2. 친구와 같은 서버에 접속하세요. 첫 참가자가 방장이고, 2~3명일 때 방장이 경기를 시작합니다. 4명이 모이면 자동으로 시작합니다.
3. 내 차례에 **추천 배치**를 누르고 **확정**으로 제출해 보세요. 타일을 끌어서 직접 배치할 수도 있습니다.
4. 낼 타일이 없으면 **패 먹기**를 누릅니다.
5. 혼자서 테스트할 때는 Studio **Server & Clients**로 클라이언트 2~4개를 시작하세요.

키보드: `H` 추천, `G` 묶기, `X` 떼기/쪼개기, `R` 손패 복귀, `Z` 되돌리기, `A` 능력/변환, `P` 패 먹기, `Enter` 제출, `Esc` 닫기.

## 한 판과 한 경기

- 같은 숫자는 색이 다른 3~4장, 연속 숫자는 같은 색 3장 이상으로 묶습니다. 일반 조합에는 조커를 1장까지 넣습니다. 첫 제출 점수 제한은 없습니다.
- 한 턴은 60초, 한 판은 8분입니다. 손패를 먼저 비운 사람이 1점을 얻고, 3점을 먼저 모으면 우승합니다. 최대 9판입니다.
- 한 사람이 한 바퀴 동안 받는 공격 타일은 6장(초월 공격은 8장)까지이고, 두 번째 공격은 절반, 세 번째부터는 면역입니다. 일부 콜라보는 이 제한을 무시합니다.

## 증강체와 골드

- 무료 증강은 모두 5개입니다. 시작할 때 2개, 1~3번째 판이 끝날 때마다 1개씩 고릅니다.
- 기본으로 받는 골드는 없습니다. ‘골드 수급’이 적힌 증강체로만 벌 수 있고, 첫 선택에는 항상 한 장이 나옵니다.
- 골드는 상점 리롤(2G)과 증강 구매(실버 3G, 골드 5G, 프리즘 8G, 초월 12G, 미스터리 팩 5G)에만 씁니다. 구매하면 최대 7개까지 보유합니다.
- 골드 수급 증강이 있으면 무료 선택에서 높은 등급과 콜라보 재료가 더 자주 나옵니다.
- 상점에서 살 수 있는 것이 없는 플레이어는 자동으로 준비 완료됩니다. 모두 그렇다면 결과를 10초 동안 보여 준 뒤 다음 판으로 넘어갑니다.
- 콜라보는 골드 8종, 프리즘 8종, 초월 7종입니다. 완성하기 어려운 대신 판을 뒤집을 만큼 강합니다.

## 개발과 검증

Rojo 7.8.1과 Luau CLI 0.751을 사용합니다.

```sh
luau tests/hint.luau
luau tests/smoke.luau
luau-compile --null src tests
luau scripts/catalog.luau > CATALOG.md
rojo build -o play/RummyChaos.rbxl
```

- `tests/hint.luau`는 추천 배치가 놓치던 경우와, 무작위 테이블에서 완전 탐색과 같은 장수를 찾는지 확인합니다.
- `tests/smoke.luau`는 봇 경기로 골드 규칙과 모든 콜라보가 오류 없이 도는지 확인합니다. 밸런스를 재는 테스트는 아닙니다.

### 소스 안내

- [증강체](src/shared/AugmentRegistry.luau)와 [콜라보](src/shared/CollabRegistry.luau) 목록에서 가격, 확률, 효과 설명을 조정합니다.
- [조합 판정](src/shared/MeldValidator.luau), [추천 배치](src/shared/Rules.luau), [추천 탐색](src/shared/HintSolver.luau)은 서버와 화면이 함께 씁니다.
- [경기 엔진](src/server/Engine.luau)이 [턴](src/server/TurnTransaction.luau), [효과](src/server/EffectQueue.luau), [공격](src/server/AttackResolver.luau), [상점](src/server/ShopService.luau)을 묶습니다. [서버 진입점](src/server/Main.server.luau)은 좌석과 네트워크 요청을 관리합니다.
- [화면](src/client/Game.client.luau), [소리](src/client/Audio.luau), [효과](src/client/Vfx.luau)는 클라이언트 코드입니다.
