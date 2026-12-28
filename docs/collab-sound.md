# 콜라보 효과음과 녹음 연결

일반 콜라보 17종은 같은 등급끼리 한 효과음을 공유한다. 각성 콜라보 10종에는 테마 9개를 쓴다. 최강과 무한 회랑은 같은 영역 효과를 쓴다. 아래 효과음은 Roblox Creator Store에서 무료로 제공하는 Pro Sound Effects의 효과음 16개를 조합했다. Roblox 경험 안에서 자산 ID로 사용한다. 원본 파일의 재배포나 다른 플랫폼에서의 사용은 이 범위에 포함하지 않는다. [Roblox 오디오 안내](https://create.roblox.com/docs/audio/assets) 및 [Creator Store 약관](https://en.help.roblox.com/hc/en-us/articles/21308223046932-Creator-Store-Terms)을 참고한다.

| 발동 | 소리 | Creator Store 원본 |
| --- | --- | --- |
| 일반 골드 | 동전과 차임 | [9113704038](https://create.roblox.com/store/asset/9113704038) · [9116394545](https://create.roblox.com/store/asset/9116394545) |
| 일반 프리즘 | 반짝이는 차임과 상승음 | [9116395089](https://create.roblox.com/store/asset/9116395089) · [9125805579](https://create.roblox.com/store/asset/9125805579) |
| 일반 초월 | 깊은 충격과 차임 | [9125404320](https://create.roblox.com/store/asset/9125404320) · [9116395089](https://create.roblox.com/store/asset/9116395089) · [9125805579](https://create.roblox.com/store/asset/9125805579) |
| C051·C054 무량공처 | 얼음 균열과 흡입음 | [9114858583](https://create.roblox.com/store/asset/9114858583) · [9125805579](https://create.roblox.com/store/asset/9125805579) |
| C052 그림자 군주 | 낮은 울림과 바람 | [9125404320](https://create.roblox.com/store/asset/9125404320) · [9120728815](https://create.roblox.com/store/asset/9120728815) |
| C053 에네르기파 | 충전과 발사 | [9125805579](https://create.roblox.com/store/asset/9125805579) · [9114428740](https://create.roblox.com/store/asset/9114428740) |
| C055 잔월 연참 | 빠른 베기와 금속음 | [9120972321](https://create.roblox.com/store/asset/9120972321) · [9119072660](https://create.roblox.com/store/asset/9119072660) |
| C056 최후의 한 줄 | 종이 펼침과 찢김 | [9117231552](https://create.roblox.com/store/asset/9117231552) · [9125724621](https://create.roblox.com/store/asset/9125724621) |
| C057 홍련 검무 | 불꽃과 검격 | [9114446852](https://create.roblox.com/store/asset/9114446852) · [9119072660](https://create.roblox.com/store/asset/9119072660) |
| C058 반동 폭풍 | 고무가 늘어나는 소리와 반동 | [9118745348](https://create.roblox.com/store/asset/9118745348) · [9126229255](https://create.roblox.com/store/asset/9126229255) |
| C059 단 한 방 | 주먹과 충격파 | [9117969687](https://create.roblox.com/store/asset/9117969687) · [9125404320](https://create.roblox.com/store/asset/9125404320) |
| C060 백영진 | 분신의 이동음과 파열음 | [9126229255](https://create.roblox.com/store/asset/9126229255) · [9120972321](https://create.roblox.com/store/asset/9120972321) |

## 동작

재료 두 장을 모으면 연계 이름이 짧게 뜬다. 세 장을 모으면 4.05초 해금 연출에서 2.54초에 강세가 들어간다. 같은 라운드에서 다시 발동해도 대표 대사는 끝까지 재생한다. 한 번의 제출로 승부가 정해지면 승리한 기술을 우선하고 그 제출에서 발생한 다른 효과는 겹쳐 틀지 않는다.

- [Voice.luau](../src/client/Activation/Voice.luau)의 `signature`에서 콜라보마다 대표 녹음과 효과음을 지정한다. 효과음의 등급은 도감의 골드·프리즘·초월 번호 1~3을 사용한다.
- [Audio.luau](../src/client/Audio.luau)에서 음량, 재생 속도, 페이드 길이를 지정한다. 테마별 도입부에는 0.43초의 재료 충돌이 있다. [Vfx.timing](../src/client/Vfx.luau)이 지정한 결정타 0.63초 전부터 소리가 커지고, 결정타에 저음이 울린 뒤 0.06초 뒤에 잔향이 붙는다. 모션 줄이기에서는 뒤쪽 타격을 생략한다.
- 획득과 완성, 연습실 미리보기, 단독 증강, 재접속 시 이미 지난 기록에는 대사가 없다. 실제 경기에서 같은 콜라보가 다시 발동하면 같은 대사를 다시 쓴다. 광역 공격은 대상 수와 관계없이 한 번만 읽는다. 같은 순간에 여러 조합이 터지면 공통 배너에서는 대표 효과음을 한 번 재생하며 등록된 대사는 순서대로 읽는다.
- 배경음, 효과음, 스킬 음성은 개별 설정이다. 녹음이 시작되면 배경음과 전투음을 줄인다. 음소거 또는 세션 초기화 때 대기열을 비운다. 재생 권한이 없거나 1.5초 안에 로드되지 않는 녹음은 건너뛴다.
- 공개 패키지에는 개인 녹음과 ID가 없다. 해당 경험에서 사용할 권한이 있는 오디오만 [연결표](../src/client/Activation/Recordings.luau)에 등록한다. 아래 키가 0이면 테마 효과음만 들린다. 예비 슬롯은 자동으로 재생하지 않는다.

| 조합 | 대표 녹음 키 | 연결할 기술 | 전체 길이 | 결정타 |
| --- | --- | --- | ---: | ---: |
| C051 · C054 | A164 | 무량공처 | 5.45초 | 4.04초 |
| C052 | A160 | 일어나라 | 4.00초 | 2.04초 |
| C053 | A167 | 에네르기파 | 4.18초 | 2.91초 |
| C055 | A165 | 마다마다 | 4.36초 | 2.53초 |
| C056 | A166_verdict | 계획대로군 · 비밀 기록 적중 | 4.94초 | 3.48초 |
| C057 | A168 | 히노카미 카구라 | 4.00초 | 2.55초 |
| C058 | A169 | 고무고무 총 | 4.00초 | 2.42초 |
| C059 | A170 | 진심 펀치 | 4.00초 | 2.68초 |
| C060 | A172 | 다중 그림자 분신술 | 4.00초 | 1.58초 |

## 재현

`node scripts/ui.cjs --audio-check`로 실제 믹서에 가상 사운드 객체를 연결해 불러오기, 재생 순서, 효과음 지연, 음소거, 실패 복구를 확인한다. 이 검사는 네트워크를 사용하지 않는다. `luau tests/timeAndShop.luau`는 대사 키와 등급, 중복 억제, 같은 기술의 재발동을 확인한다.
