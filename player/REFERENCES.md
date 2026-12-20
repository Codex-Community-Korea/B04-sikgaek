# 하산 · 팀 레퍼런스

[돌길 통합 씬](trail/MountainTrail.tscn)을 Godot 4.8에서 열고 F6으로 실행한다. 이 문서는 팀에서 참고할 동작과 출처, 현재 구현 범위를 구분해 둔다.

## 보행과 시야

| 자료 | 관찰하거나 참고한 점 | 적용 위치 |
|---|---|---|
| 팀 촬영 영상 081935, 34.8–35.9초 | 오른발이 계단에 남아 있는 동안 왼발이 전진한다. 무릎과 상체의 정확한 각도는 판별하기 어렵다. | 지지발의 월드 좌표 고정 |
| 팀 촬영 영상 082024, 1.6–2.7초 | 왼발이 앞쪽 단으로 나간 후 바닥 무늬가 시야 아래로 흐른다. | 착지 전 준비와 착지 후 체중 이동 분리 |
| [Collins 등, Dynamic arm swinging in human walking](https://pmc.ncbi.nlm.nih.gov/articles/PMC2817299/) | 팔의 반대 방향 움직임과 몸의 회전 관계를 참고했다. | [rig.gd](rig.gd)의 골반 회전, 반대 어깨와 팔의 지연 |
| [계단 보행으로 전환할 때의 하체 움직임 연구](https://pmc.ncbi.nlm.nih.gov/articles/PMC7494088/) | 평지와 계단에서 관절의 움직임이 달라지는 점을 참고했다. | [돌길 보행](trail/trail_walker.gd)의 보폭별 준비·발 들기·회복 시간 |
| [Matthis와 Fajen의 보행 시각 연구](https://pubmed.ncbi.nlm.nih.gov/23658204/) | 다음에 디딜 곳을 미리 볼 수 있는 시야 | 1인칭 앞쪽 여백, 우클릭으로 길 보기 |
| [Quaternius Universal Animation Library](https://store.godotengine.org/asset/quaternius/universal-animation-library/) | 휴머노이드 동작 참고 후보, CC0 | 현재 빌드에는 미포함 |

각도와 시간, 최대 보폭은 플레이 테스트용 조정값이다. 영상에서 수치를 추출하거나 논문의 실험값을 그대로 이식하지 않았다.

## 지형과 사진

- 팀의 [돌길 모듈 bad865a](https://github.com/Codex-Community-Korea/B04-sikgaek/tree/bad865a/Game)에서 경로, 스캔과 재질을 [trail/team](trail/team/)에 가져왔다. 로컬 프로젝트에서 열리도록 리소스 경로만 바꿨다. 팀의 원본 미리보기와 project.godot은 포함하지 않았다.
- [원본 출처와 가공 내역](trail/team/README.md#돌길-에셋과-사용-범위)을 함께 보관한다. [TD n°6 - Roche n°17](https://sketchfab.com/3d-models/td-n6-roche-n17-24e318ac63264036a9ec5e5c54f10096)은 [yannhautevelle](https://sketchfab.com/yannhautevelle)의 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 작품이다. 팀이 메시를 단순화하고 표면과 재질을 변경했다. 흙과 이끼는 Poly Haven의 [Forest Floor](https://polyhaven.com/a/forest_floor), [Mossy Rock](https://polyhaven.com/a/mossy_rock)이며 CC0다.
- 팀 제공 풍경 사진 중 [구름과 능선](trail/ridge.jpg), [숲과 계곡](trail/forest.jpg) 두 장은 하늘 셰이더의 원경이다. 촬영 메타데이터를 제거했다. 사진의 이용 범위는 외부 무료 에셋의 라이선스와 별개다.
- 계단 사진의 로프와 기둥, 숲 사진의 나뭇잎 사이로 드는 빛을 참고했다. 가까운 나무와 잎, 난간은 [woods.gd](trail/woods.gd)에서 3D로 배치한다. 인물이 나온 사진, 원본 영상, 기획서 파일은 여기에 넣지 않았다.

## 팀 테스트

흰 발자국을 마우스로 옮긴 뒤 E로 시작해 Q와 번갈아 누른다. V는 전신 시점, 우클릭을 누른 채 움직이면 1인칭에서 주위를 살펴본다. R은 다시 시작한다. 두 발 모두 마지막 구간에 닿으면 기록이 표시된다.

기본 전진 간격은 56cm이며, 보폭 한도는 지지발에서 새 접지점까지의 3차원 거리다. 평면 84cm, 돌길 104cm를 사용한다. 넓은 보폭에서 다리를 늘리는 대신 골반이 함께 움직인다. 팀 추천 경로의 자동 검사는 돌 표면을 카메라에 투영해 마우스와 Q/E 입력을 보낸다. 모든 대체 경로의 완주를 보증하지는 않는다.

~~~sh
godot --headless --max-fps 60 res://player/trail/MountainTrail.tscn -- --verify
godot --headless --max-fps 60 res://player/trail/MountainTrail.tscn -- --verify --rear
~~~

파란 돌과 흔들리는 돌의 표시 및 움직임은 팀 모듈에서 가져왔다. 미끄러짐, 낙상, 뒤따르는 등산객은 이 통합 테스트에 포함하지 않았다.
