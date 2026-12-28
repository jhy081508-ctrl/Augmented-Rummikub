# 콜라보 효과음과 녹음 연결

일반 콜라보 16종은 같은 등급끼리 효과음을 공유한다. 전용 연출 10종에는 서로 다른 효과음을 쓴다. 아래 효과음은 Roblox Creator Store에서 무료로 제공하는 Pro Sound Effects의 효과음 16개를 조합했다. Roblox 경험 안에서 자산 ID로 사용한다. 원본 파일의 재배포나 다른 플랫폼에서의 사용은 이 범위에 포함하지 않는다. [Roblox 오디오 안내](https://create.roblox.com/docs/audio/assets) 및 [Creator Store 약관](https://en.help.roblox.com/hc/en-us/articles/21308223046932-Creator-Store-Terms)을 참고한다.

| 발동 | 소리 | Creator Store 원본 |
| --- | --- | --- |
| 일반 골드 | 동전과 차임 | [9113704038](https://create.roblox.com/store/asset/9113704038) · [9116394545](https://create.roblox.com/store/asset/9116394545) |
| 일반 프리즘 | 반짝이는 차임과 상승음 | [9116395089](https://create.roblox.com/store/asset/9116395089) · [9125805579](https://create.roblox.com/store/asset/9125805579) |
| 일반 초월 | 깊은 충격과 차임 | [9125404320](https://create.roblox.com/store/asset/9125404320) · [9116395089](https://create.roblox.com/store/asset/9116395089) · [9125805579](https://create.roblox.com/store/asset/9125805579) |
| C038 질리언 | 점점 빨라지는 세 번의 초침과 낮은 차임 | [9113704038](https://create.roblox.com/store/asset/9113704038) · [9116394545](https://create.roblox.com/store/asset/9116394545) |
| C051 무량공처 | 얼음 균열과 흡입음 | [9114858583](https://create.roblox.com/store/asset/9114858583) · [9125805579](https://create.roblox.com/store/asset/9125805579) |
| C052 그림자 군주 | 낮은 울림과 바람 | [9125404320](https://create.roblox.com/store/asset/9125404320) · [9120728815](https://create.roblox.com/store/asset/9120728815) |
| C053 무의식의 극의 | 기 모으기와 회피 잔향 | [9125805579](https://create.roblox.com/store/asset/9125805579) · [9114428740](https://create.roblox.com/store/asset/9114428740) · [9126229255](https://create.roblox.com/store/asset/9126229255) |
| C055 잔월 연참 | 빠른 베기와 금속음 | [9120972321](https://create.roblox.com/store/asset/9120972321) · [9119072660](https://create.roblox.com/store/asset/9119072660) |
| C056 최후의 한 줄 | 종이 펼침과 찢김 | [9117231552](https://create.roblox.com/store/asset/9117231552) · [9125724621](https://create.roblox.com/store/asset/9125724621) |
| C057 홍련 검무 | 불꽃과 검격 | [9114446852](https://create.roblox.com/store/asset/9114446852) · [9119072660](https://create.roblox.com/store/asset/9119072660) |
| C058 반동 폭풍 | 고무가 늘어나는 소리와 반동 | [9118745348](https://create.roblox.com/store/asset/9118745348) · [9126229255](https://create.roblox.com/store/asset/9126229255) |
| C059 단 한 방 | 주먹과 충격파 | [9117969687](https://create.roblox.com/store/asset/9117969687) · [9125404320](https://create.roblox.com/store/asset/9125404320) |
| C060 백영진 | 분신의 이동음과 파열음 | [9126229255](https://create.roblox.com/store/asset/9126229255) · [9120972321](https://create.roblox.com/store/asset/9120972321) |

## 동작

재료 두 장을 모으면 연계 이름을 짧게 보여 준다. 세 장을 모으면 4.05초 완성 연출에서 2.54초에 강세가 들어간다. 실제 발동 시에는 기술별 타격 시점을 사용한다. 한 번의 제출로 승부가 정해지면 승리한 기술을 우선한다.

- [Voice.luau](../src/client/Activation/Voice.luau)의 `signature`에서 콜라보마다 대표 녹음과 효과음을 지정한다. 효과음의 등급은 도감의 골드·프리즘·초월 번호 1~3을 사용한다.
- [Audio.luau](../src/client/Audio.luau)에서 음량과 속도, 페이드 길이를 지정한다. [기술별 타격 시간](../src/client/Vfx.luau)에 맞춰 잔향을 붙인다. 모션 줄이기에서는 뒤쪽 타격을 생략한다.
- 같은 녹음은 좌석이나 라운드가 바뀌어도 매치당 최대 2회 재생을 시도한다. 이미 재생 중이거나 대기열에 있는 녹음, 단독 증강, 완성, 미리보기, 재접속 이전 발동에는 새 대사가 없다. 광역 공격과 질리언의 시간 초과 판정은 한 번만 읽는다. 고죠의 적청 융합과 손오공의 회피·충전은 효과음만 쓴다.
- 배경음, 효과음, 스킬 음성은 개별 설정이다. 녹음이 시작되면 배경음과 전투음을 줄인다. 음소거 또는 세션 초기화 때 대기열을 비운다. 재생 권한이 없거나 1.5초 안에 로드되지 않는 녹음은 건너뛴다.
- 공개 패키지에는 개인 녹음과 ID가 없다. 해당 경험에서 사용할 권한이 있는 오디오만 [연결표](../src/client/Activation/Recordings.luau)에 등록한다. 아래 키가 0이면 테마 효과음만 들린다. 예비 슬롯은 자동으로 재생하지 않는다.

| 조합 | 대표 녹음 키 | 연결할 기술 | 전체 길이 | 결정타 |
| --- | --- | --- | ---: | ---: |
| C038 | C038 | 질리언 · 시간 역행 | 4.74초 | 2.65초 |
| C051 | A164 | 고죠 · 무량공처 | 5.45초 | 4.04초 |
| C051 | 효과음만 | 적청 융합 | 3.36초 | 2.04초 |
| C052 | A160 | 일어나라 | 4.00초 | 2.04초 |
| C053 | A171 | 손오공 · 무의식의 극의 방출 | 5.18초 | 3.90초 |
| C053 | 효과음만 | 회피·충전 | 2.25초 | 1.22초 |
| C055 | A165 | 마다마다 | 4.36초 | 2.53초 |
| C056 | A166_verdict | 계획대로군 · 비밀 기록 적중 | 4.94초 | 3.48초 |
| C057 | A168 | 홍련 검무 · 녹음 미연결 | 4.00초 | 2.55초 |
| C058 | A169 | 루피 · 해적왕이 될 남자 | 4.68초 | 3.97초 |
| C059 | A170 | 원펀맨 · 필살 진심 펀치 | 4.81초 | 3.64초 |
| C060 | A172 | 다중 그림자 분신술 | 4.00초 | 1.58초 |

Roblox 오디오를 가져온 뒤에는 사용하려는 경험의 권한과 검토 상태도 확인한다. 새 파일을 올리지 않아도 기존 ID로 재생할 수 있는지는 해당 자산의 상태에 달려 있다. [오디오 가져오기](https://create.roblox.com/docs/audio/assets#import-audio) · [자산 권한](https://create.roblox.com/docs/projects/assets/privacy)

## 재현

`node scripts/ui.cjs --audio-check`로 실제 믹서에 가상 사운드 객체를 연결해 불러오기, 재생 순서, 효과음 지연, 음소거, 실패 복구를 확인한다. 이 검사는 네트워크를 사용하지 않는다. `luau tests/timeAndShop.luau`는 대사 키와 등급, 중복 억제, 같은 기술의 재발동을 확인한다.
