# 하산 · 환경 소품 39개

Godot 4.8용 정적 소품이다. 파일 경로는 res://assets/trail_props/ 이며 아래 표에서 파일별 치수를 확인할 수 있다.

## 팀 프로젝트에 가져오기

필요한 GLB를 씬에 인스턴스화한다. 재질과 이미지는 각 GLB에 내장되어 있다. 맵 배치와 프로젝트 설정 변경은 포함하지 않았다.

미터 단위, Y 위쪽, 표지판과 버스 전면은 +Z다. 리본은 매듭 중심이 원점이고 뿌리는 줄기 쪽이 원점이다. 나머지는 지면 부근이 원점이다. 자연물은 일부가 지면 아래로 들어가도록 설계했다. 실제 경사에 맞춰 높이와 기울기를 조정한다.

## 배치 참고

- 돌길과 숲길 주변에 fallen_log, stump, roots, leaf_pile을 조합한다. 뿌리와 고목은 보행선 밖에 두고 돌 윗면과 조준 표시를 가리지 않는다.
- ribbon은 나뭇가지에 거는 정적 장식이다. direction과 warning은 길 바깥쪽에서만 보이도록 한다. 표지판 지명과 거리는 임시 예시다.
- cairn과 retaining_wall은 장식용이다. 돌축대는 약 2m 길이로 끝을 겹쳐 이어 쓴다. puddle은 수평에 가까운 흙 바닥용 얇은 메시다. 물결이나 물리 반응은 없다.
- trail_map, bench, boot_cleaner, bus_stop, shuttle_bus는 도착지 선택 소품이다. 솔바람산과 안내도 노선, 버스 표기는 가상 설정이며 실제 코스와 일치하지 않는다. 버스는 외관 모형이다.
- 충돌체, 동작, 내비게이션, 게임 이벤트, 수동 LOD는 없다. 투명 낙엽을 밀집 배치하면 그리기 비용이 늘 수 있다. 실제 맵에서 성능과 시인성은 별도 검수한다.

## 제작과 출처

Codex에서 Python, NumPy, SciPy, Pillow로 메시와 절차적 표면, 한글 표지 그래픽을 생성하고 GLB로 기록했다. Godot 검수용 코드를 별도로 작성했다. 글자에는 나눔고딕을 사용했다. 글꼴 파일은 포함하지 않는다.

기존 프로젝트에서 확보했던 아래 CC0 자료의 색상 또는 투명도 텍스처를 축소·재가공해 내장했다.

- [Poly Haven Pine Tree 01](https://polyhaven.com/a/pine_tree_01) · Rob Tuytel, Rico Cilliers · 고목, 그루터기, 뿌리
- [Poly Haven Rough Wood](https://polyhaven.com/a/rough_wood) · Rob Tuytel · 목재 시설물
- [Poly Haven Brown Mud Leaves 01](https://polyhaven.com/a/brown_mud_leaves_01) · Rob Tuytel · 낙엽 아래 흙
- [Poly Haven Mud Forest](https://polyhaven.com/a/mud_forest) · eye-candy.xyz · 웅덩이 가장자리
- [ambientCG LeafSet012](https://ambientcg.com/view?id=LeafSet012) · 개별 잎 5개 분리 및 마스크 편집
- [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) · [Poly Haven](https://polyhaven.com/license) · [ambientCG](https://docs.ambientcg.com/license/)

## 모델별 규격

| 파일 | 삼각형 | X 폭(m) | Y 높이(m) | Z 깊이(m) |
|---|---:|---:|---:|---:|
| [fallen_log_01](./fallen_log_01.glb) | 380 | 2.417 | 0.662 | 0.967 |
| [fallen_log_02](./fallen_log_02.glb) | 412 | 3.232 | 0.658 | 0.905 |
| [fallen_log_03](./fallen_log_03.glb) | 468 | 1.83 | 0.952 | 0.834 |
| [stump_01](./stump_01.glb) | 1548 | 1.623 | 0.358 | 1.281 |
| [stump_02](./stump_02.glb) | 1548 | 1.163 | 0.713 | 1.269 |
| [stump_03](./stump_03.glb) | 1548 | 1.522 | 0.464 | 1.442 |
| [roots_01](./roots_01.glb) | 768 | 1.706 | 0.28 | 2.215 |
| [roots_02](./roots_02.glb) | 960 | 1.522 | 0.267 | 1.38 |
| [roots_03](./roots_03.glb) | 1152 | 1.881 | 0.277 | 2.063 |
| [roots_04](./roots_04.glb) | 1344 | 1.745 | 0.281 | 1.893 |
| [leaf_pile_01](./leaf_pile_01.glb) | 372 | 1.012 | 0.166 | 0.692 |
| [leaf_pile_02](./leaf_pile_02.glb) | 472 | 1.603 | 0.178 | 1.049 |
| [leaf_pile_03](./leaf_pile_03.glb) | 572 | 1.735 | 0.17 | 0.584 |
| [leaf_pile_04](./leaf_pile_04.glb) | 672 | 0.99 | 0.188 | 0.893 |
| [cairn_01](./cairn_01.glb) | 360 | 0.488 | 0.674 | 0.359 |
| [cairn_02](./cairn_02.glb) | 504 | 0.473 | 0.86 | 0.356 |
| [cairn_03](./cairn_03.glb) | 648 | 0.47 | 0.947 | 0.344 |
| [retaining_wall_01](./retaining_wall_01.glb) | 648 | 2.113 | 0.543 | 0.502 |
| [retaining_wall_02](./retaining_wall_02.glb) | 936 | 2.135 | 0.766 | 0.611 |
| [retaining_wall_03](./retaining_wall_03.glb) | 1296 | 2.127 | 0.99 | 0.646 |
| [puddle_01](./puddle_01.glb) | 752 | 1.509 | 0.037 | 0.814 |
| [puddle_02](./puddle_02.glb) | 752 | 2.276 | 0.037 | 1.145 |
| [puddle_03](./puddle_03.glb) | 752 | 1.011 | 0.037 | 0.918 |
| [ribbon_01](./ribbon_01.glb) | 80 | 0.299 | 0.42 | 0.131 |
| [ribbon_02](./ribbon_02.glb) | 80 | 0.312 | 0.46 | 0.131 |
| [ribbon_03](./ribbon_03.glb) | 80 | 0.307 | 0.5 | 0.131 |
| [ribbon_04](./ribbon_04.glb) | 80 | 0.298 | 0.54 | 0.131 |
| [ribbon_05](./ribbon_05.glb) | 80 | 0.312 | 0.58 | 0.131 |
| [direction_01](./direction_01.glb) | 208 | 1.47 | 1.976 | 0.179 |
| [direction_02](./direction_02.glb) | 208 | 1.47 | 1.976 | 0.179 |
| [direction_03](./direction_03.glb) | 208 | 1.47 | 1.976 | 0.179 |
| [warning_slip](./warning_slip.glb) | 50 | 0.56 | 1.655 | 0.152 |
| [warning_rock](./warning_rock.glb) | 50 | 0.56 | 1.655 | 0.152 |
| [bench_01](./bench_01.glb) | 468 | 1.83 | 0.955 | 0.55 |
| [bench_02](./bench_02.glb) | 408 | 1.83 | 0.481 | 0.55 |
| [trail_map](./trail_map.glb) | 98 | 2.25 | 2.156 | 0.57 |
| [boot_cleaner](./boot_cleaner.glb) | 1682 | 0.858 | 1.355 | 0.613 |
| [bus_stop](./bus_stop.glb) | 374 | 3.67 | 2.494 | 1.79 |
| [shuttle_bus](./shuttle_bus.glb) | 3702 | 3.045 | 3.358 | 11.082 |
