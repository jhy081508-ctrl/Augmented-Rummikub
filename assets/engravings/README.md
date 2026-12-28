# 증강과 콜라보 문양

Icons made by Lorc, Delapouite, Faithtoken, Willdabeast, DarkZaitzev, Skoll, Andy Meneely, Caro Asercion, Aussiesim and Sbed. From [Game-icons.net](https://game-icons.net/about.html), licensed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The creators do not endorse this project.

[원본 스냅숏](https://github.com/game-icons/icons/tree/82d948812bfe3f269ef8f731dcdb07b08160edc4)에서 선택한 도안 205개입니다. [plates.json](plates.json)의 각 항목에서 게임 ID, 시각 등급, 원본 경로, 저작자, SVG 윤곽을 확인할 수 있습니다. [원본 저작자 목록과 고지](LICENSE.txt)를 함께 배포합니다.

검은 배경을 제외한 윤곽을 가운데에 정렬하고, 가장자리의 높이 차이로 금속 반사광과 음각을 계산했습니다. 등급별로 색을 바꾸고 표면에 빗금과 그늘을 더했습니다. 같은 게임에서 쓰이는 개인 초상화와 대사에는 이 라이선스가 적용되지 않습니다.

## 다시 만들기

Node.js 24와 `@napi-rs/canvas`, `pngjs`를 사용할 수 있는 환경에서 저장소 루트를 기준으로 실행합니다.

```sh
node scripts/art/engravings.cjs
node scripts/atlas.cjs medals tokens crests
```

| 시트 | 범위 | 한 칸 | 열 수 |
| --- | --- | --- | --- |
| medals | A001–A090 | 100 × 100 | 10 |
| tokens | A091–A179 | 100 × 100 | 10 |
| crests | 콜라보 26종 | 168 × 168 | 6 |

[Art.card](../../src/client/Art.luau)는 게임 ID를 사용합니다. 콜라보 번호 사이에는 빈 번호가 있어 시트 순서를 별도로 기록합니다. 초상화가 있는 개인본에서는 완성된 콜라보의 초상화와 각 재료의 문양을 구분해 표시합니다.
