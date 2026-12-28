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

## 4.5 동작

재료 두 장은 연계 이름을 표시하고, 세 번째 재료는 기존 완성 연출을 시작한다. 실제 기술이 발동하면 [그룹별 공통 컷인](cutins-45.md)이 약 1.55초 동안 나타난다. 계열별로 같은 녹음을 사용한다. 완성 화면과 실전 컷인을 구분하며 일반 패 배치에 대사를 추가하지 않는다.

- [Profiles](../src/client/Activation/Profiles.luau)의 효과음과 [Voice](../src/client/Activation/Voice.luau)의 대표 녹음 키를 함께 사용한다. [Audio](../src/client/Audio.luau)는 기존 효과음을 조합하며 루피는 짧고 낮은 타격 두 번으로 시작한다. 미연결 5종에는 유리 파편, 정지, 구체, 카드, 역재생을 표현한 효과음이 있다.
- 같은 녹음은 매치당 최대 두 번 재생을 시도한다. 실제 발동은 단일 증강과 완성 조합이 같은 한도를 공유한다. 대사가 끝나기 전에 다음 발동이 와도 음성을 겹치거나 뒤늦게 재생하지 않는다. 광역 공격과 질리언의 시간 초과 승리도 중복해서 읽지 않는다.
- 녹음은 원본을 유지한다. 재생 게인은 대표 녹음의 유효 구간 평균 음량을 기준으로 조정한다. 녹음을 교체하면 `Voice.luau`의 `levels`도 새 음량에 맞춘다. 대사가 시작되면 배경음과 효과음을 낮춘다. 스킬 음성과 효과음, 배경음은 각각 끌 수 있다.
- 공개본은 [Recordings](../src/client/Activation/Recordings.luau)의 모든 값을 0으로 둔다. 개인 사본에서 아래 키에 사용 가능한 ID를 넣는다. 1.5초 내에 로드되지 않으면 해당 대사를 건너뛴다. Studio의 **대사 듣기**는 직접 눌러야 작동하며 실전 횟수를 쓰지 않는다.

| 조합 | 대표 녹음 키 | 공통 음성 | 효과음 |
| --- | --- | --- | --- |
| C038 | C038 | 시간 역행 | chronos |
| C051 | A164 | 무량공처 | void |
| C052 | A160 | 일어나라 | arise |
| C053 | A171 | 무의식의 극의 | instinct |
| C055 | A165 | 마다마다 | cleave |
| C056 | A166_verdict | 계획대로군 | page |
| C057 | A168 | 홍련 검무 | blaze |
| C058 | A169 | 해적왕이 될 남자 | rebound |
| C059 | A170 | 필살 진심 펀치 | strike |
| C060 | A172 | 다중 그림자 분신술 | clones |

Roblox 오디오를 가져온 뒤에는 사용하려는 경험의 권한과 검토 상태도 확인한다. 새 파일을 올리지 않아도 기존 ID로 재생할 수 있는지는 해당 자산의 상태에 달려 있다. [오디오 가져오기](https://create.roblox.com/docs/audio/assets#import-audio) · [자산 권한](https://create.roblox.com/docs/projects/assets/privacy)

## 재현

`node scripts/ui.cjs --audio-check`로 실제 믹서에 가상 사운드 객체를 연결해 불러오기, 재생 순서, 효과음 지연, 음소거, 실패 복구를 확인한다. 이 검사는 네트워크를 사용하지 않는다. `luau tests/timeAndShop.luau`는 대사 키와 등급, 중복 억제, 같은 기술의 재발동을 확인한다.
