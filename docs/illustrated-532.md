# Rummy Chaos 5.3.2 꾸미기 컬렉션

`RummyChaos-5.3.2.rbxl`에 그림, 타일, 프로필, 이모티콘과 기존 콜라보 연출을 담았다. 기존 5.3.1 Illustrated를 바탕으로 만든 로컬 작업본이다.

## 게임 안에서 사용하기

- 대기실의 **꾸미기**를 누른다. 방 목록 오른쪽 위의 프로필과 코인, 대기실의 내 자리에서도 프로필을 열 수 있다.
- **타일**에서 그림을 고른 뒤 큰 타일을 누르면 숫자와 색을 바꿔 볼 수 있다. **프로필**은 독립 슬롯이다. 성진우 프로필에 고죠 타일을 같이 쓸 수 있다.
- **이모티콘**에서는 양쪽 화살표로 캐릭터를 바꾼다. 경기 중 **표현**에는 보유한 캐릭터와 기본 페이지가 열린다. 기존 3초 간격을 유지한다.
- 일반 계정은 대기실에서 **세트 영구 해금**을 누르고 차감 후 잔액을 확인해 구매한다. 타일과 프로필은 원하는 것만 따로 착용한다.
- Studio와 관리자 연습 환경에서는 **코인 체험**으로 구매 흐름을 확인할 수 있다. **전체 체험**을 누르면 보유 여부와 관계없이 착용할 수 있다. 이 두 모드는 실제 계정에 저장되지 않는다.

## 코인과 구성품

| 세트 | 게임 코인 | 타일 | 프로필 | 이모티콘 |
|---|---:|---:|---:|---:|
| 고죠 사토루 | 400 | 4 | 7 | 12 |
| 료멘 스쿠나 | 300 | 2 | 2 | 10 |
| 성진우 | 300 | 2 | 2 | 8 |
| 마이트 가이 | 200 | 2 | 2 | 11 |
| 팔문 가이 | 350 | 2 | 2 | 8 |
| 사이타마 | 200 | 2 | 2 | 11 |
| 나루토 | 250 | 2 | 2 | 11 |
| 루피 | 250 | 2 | 2 | 11 |
| 탄지로 | 250 | 2 | 2 | 11 |
| 합계 | 2,500 | 20 | 23 | 93 |

한 번 구매한 세트의 모든 외형은 함께 해금된다. 라운지 기본 외형은 무료이고 기존 테마 6세트는 각 200코인이다. 로벅스 결제와 게임패스 판매는 꺼져 있다.

첫 잔액은 400코인이다. 일반 3점 경기에서 한 번 이상 직접 패를 먹거나 제출하고 최종 승자 결정까지 참가하면 승패와 무관하게 50코인을 받는다. 봇전도 포함한다. 관전, 연습실, 2점 모드, 경기 종료 전 이탈한 자리는 보상 대상에서 제외한다. 판마다 증강을 사는 골드, 승점, 무작위 추첨에는 영향을 주지 않는다.

## 저장 방식

- `src/shared/Wardrobe.luau`에 세트별 코인 가격과 슬롯 제한이 있다. 새 이모티콘은 기존 번호 1~32 뒤에 붙는다. 캐릭터 목록은 그림을 포함해 빌드할 때만 채워진다.
- `src/server/ClosetWallet.luau`의 `welcome`과 `completion`으로 최초 잔액과 완주 보상을 정한다. 서버는 세트 ID로 가격을 정하고 보유권과 잔액을 같은 UpdateAsync에서 저장한다. 구매 키와 경기별 보상 기록으로 중복 요청을 거른다.
- 실제 일반 계정은 기존 `MidnightWardrobe_v1`의 사용자 ID 키에 착용 상태를 유지한다. 코인과 해금 목록은 같은 데이터 저장소의 `Coins_<UserId>`에 분리한다. 최초 변경 전에는 빈 키에 초기값을 적용한다. 불러오기에 실패하면 구매를 막고 다시 불러올 수 있다.
- 이미지가 없는 공개 소스에는 개인 원화, 영상, 녹음 ID가 포함되지 않는다. 해당 캐릭터의 실판매 권한을 부여하는 설정은 변경하지 않았다.

## 소스에서 다시 빌드하기

Windows의 Node.js에서 Zstandard를 지원하는 버전과 `pngjs`, `@napi-rs/canvas`, Rojo가 필요하다. 아래 명령은 소스 폴더에서 실행한다. 기존 맵에서 개인 연출과 캐릭터 원본 픽셀을 복구하며 코드는 현재 소스를 사용한다.

```powershell
$map = 'C:/Users/user/Desktop/1/RummyChaos-5.3.2/RummyChaos-5.3.2.rbxl'
node scripts/cutins.cjs --place --slim "--from-place=$map"
```

작가용 자료의 그림으로 다시 패킹할 때는 원본 두 장과 `series` 하위 폴더가 있는 `ArtistKit/original` 경로를 지정한다.

```powershell
$art = 'C:/Users/user/Desktop/1/RummyChaos-5.3.2/ArtistKit/original'
node scripts/cutins.cjs --place --slim "--from-place=$map" "--characters=$art"
```

새 폴더에 생성되는 `RummyChaos-Personal.rbxl`이 로컬 빌드다. 폴더를 `$stage`에 넣으면 결과물에 맞춰 자동 검사를 실행할 수 있다. 서버 테스트는 메모리상의 저장소만 사용한다.

```powershell
$env:UI_SOURCE = (Resolve-Path "$stage/src").Path
$env:PREVIEW_ATLAS = (Resolve-Path "$stage/assets/packed").Path
node scripts/server.cjs tools/luau.exe
node scripts/ui.cjs tools/luau.exe --wardrobe --audit
node scripts/ui.cjs tools/luau.exe --wardrobe --device=pc,iphone-landscape,iphone-portrait --dump
node scripts/preview.cjs wardrobe- swatch-
```
