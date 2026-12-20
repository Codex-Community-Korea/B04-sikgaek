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

## 돌길에서 시도한 조작과 표현

- [Maddy Thorson의 Celeste 조작 해설](https://threadreaderapp.com/thread/1238338574220546049.html)에서 착지 전 입력을 기억하는 방법을 참고했다. 여기서는 다음 발을 누른 채로 체중 이동을 마치면 곧바로 든다.
- [Game Developer의 타격감과 동작 피드백 사례](https://www.gamedeveloper.com/design/squeezing-more-juice-out-of-your-game-design-)를 참고해 실제 접지 시점에 짧은 원과 좌우 음높이가 다른 발소리를 맞췄다.
- [Godot 공간 셰이더의 BACKLIGHT](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html)를 이용해 잎 뒷면에 비치는 빛을 표현했다.

- [Baby Steps 시연과 개발자 인터뷰](https://blog.playstation.com/2025/03/28/baby-steps-hands-on-report/)에서 폭을 넓혀 경로 선택을 유도한 사례를 참고했다. 난간 안쪽의 흙을 밟거나 옆으로 돌아갈 수 있다.
- [A Difficult Game About Climbing의 조작 설명](https://store.steampowered.com/app/2497920/A_Difficult_Game_About_Climbing/)에서 마우스로 팔다리를 직접 다루는 방식을 참고했다. 여기서는 발을 든 동안 도달점을 조준하고 반대쪽으로 체중을 조절한다.
- [OpenAI Afterlight 제작 과정](https://developers.openai.com/showcase/afterlight) 중 재질의 색과 반사를 나눠 다룬 부분을 참고했다. 바위의 색, 법선 강도, 습기에 따른 거칠기를 따로 계산한다. 해당 사례의 간접광 베이킹과 평면 반사는 구현하지 않았다.

## 지형과 사진

- 팀의 [돌길 모듈 bad865a](https://github.com/Codex-Community-Korea/B04-sikgaek/tree/bad865a/Game)에서 경로, 스캔과 재질을 [trail/team](trail/team/)에 가져왔다. 로컬 복사본의 리소스 경로와 바위 셰이더를 바꿨다. 팀의 원본 미리보기와 project.godot은 포함하지 않았다.
- [원본 출처와 가공 내역](trail/team/README.md#돌길-에셋과-사용-범위)을 함께 보관한다. [TD n°6 - Roche n°17](https://sketchfab.com/3d-models/td-n6-roche-n17-24e318ac63264036a9ec5e5c54f10096)은 [yannhautevelle](https://sketchfab.com/yannhautevelle)의 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 작품이다. 팀이 메시를 단순화하고 표면과 재질을 변경했다. 흙과 이끼는 Poly Haven의 [Forest Floor](https://polyhaven.com/a/forest_floor), [Mossy Rock](https://polyhaven.com/a/mossy_rock)이며 CC0다.
- 팀 제공 풍경 사진 중 [구름과 능선](trail/ridge.jpg), [숲과 계곡](trail/forest.jpg) 두 장은 하늘 셰이더의 원경이다. 촬영 메타데이터를 제거했다. 사진의 이용 범위는 외부 무료 에셋의 라이선스와 별개다.
- 계단 사진의 로프와 기둥, 숲 사진의 나뭇잎 사이로 드는 빛을 참고했다. 가까운 나무와 잎, 난간은 [woods.gd](trail/woods.gd)에서 3D로 배치한다. 인물이 나온 사진, 원본 영상, 기획서 파일은 여기에 넣지 않았다.

## 팀 테스트

이 조작은 MountainTrail에 적용된다. FlatWalkTest와 StepDownTest는 누르는 순간 확정하는 기존 조작을 유지한다.

1. E로 오른발을 들고 마우스로 흰 발자국을 옮긴다. 발을 든 뒤 약 0.08초가 지나면 키를 떼서 딛는다. 짧은 탭과 범위 밖 착지는 취소된다. Space로도 발을 회수할 수 있다.
2. 발자국 아래 점이 오른쪽으로 밀리면 A, 왼쪽이면 D를 짧게 누른다. 안쪽 호는 내려놓을 수 있는 범위이고 바깥 호는 버틸 수 있는 여유다. 멀리 뻗을수록 빨리 지친다. 다리가 붉어지고 심장 소리가 빨라지면 가까운 곳에 발을 놓는다. 균형 한계를 넘거나 지치면 넘어지고 출발점에서 다시 시작한다.
3. 안정된 돌의 중앙이 가장 편하다. 자갈 사이 흙에서는 다음 걸음에 더 빨리 지친다. 흔들리는 돌, 젖은 돌, 가장자리에서는 체중 이동에 시간이 더 걸린다. 양발로 서서 쉬면 피로가 줄어든다.
4. V는 시점 전환, 서 있을 때 우클릭은 양쪽 시점에서 둘러보기, Shift는 정밀 조준, R은 재시작이다. Esc로 일시정지하고 밝기, 바위 굴곡, 카메라 기울기, MSAA, 그림자를 바꾼다. 들고 있던 발은 메뉴를 닫으면 회수한다. 설정은 실행 중에만 유지된다.

오른발이 닿기 직전부터 Q를 누른 채 다음 지점을 조준한다. 왼발이 들리면 Q를 떼고 같은 방식으로 E를 이어간다. 착지 전 0.11초부터 체중 이동이 끝날 때까지 다음 입력을 받는다. 안정적으로 이어 디디면 네 걸음까지 동작이 빨라진다. 양발로 잠시 쉬면 기본 속도로 돌아간다.

양발이 마지막 구간에 닿으면 기록이 표시된다. 한 걸음의 체감 차이를 확인하려면 시작하자마자 오른쪽 흙을 먼저 딛고, R로 돌아와 첫 바위 중앙을 딛고 다음 발을 든 채 비교한다.

기본 전진 간격은 56cm이며, 보폭 한도는 지지발에서 새 접지점까지의 3차원 거리다. 평면 84cm, 돌길 104cm를 사용한다. 넓은 보폭에서 다리를 늘리는 대신 골반이 함께 움직인다. 팀 추천 경로의 자동 검사는 돌 표면을 카메라에 투영해 마우스와 Q/E 입력을 보낸다. 모든 대체 경로의 완주를 보증하지는 않는다.

~~~sh
godot --headless --max-fps 60 res://player/trail/MountainTrail.tscn -- --verify
godot --headless --max-fps 60 res://player/trail/MountainTrail.tscn -- --verify --rear
godot --headless --max-fps 60 res://player/trail/MountainTrail.tscn -- --verify --flow
godot --headless --max-fps 60 res://player/trail/MountainTrail.tscn -- --verify --rear --flow
~~~

파란 돌과 흔들리는 돌의 표시 및 움직임은 팀 모듈에서 가져왔다. 미끄러짐, 비탈 아래로 구르는 낙상, 뒤따르는 등산객은 이 통합 테스트에 포함하지 않았다.
