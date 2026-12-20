# 평면 및 15cm 한 단 보행 실험

팀 돌길은 [MountainTrail.tscn](trail/MountainTrail.tscn)을 열고 F6으로 실행한다. [공용 레퍼런스와 돌길 조작법](REFERENCES.md)을 참고한다.

## 실행
Godot 4.8에서 res://player/tests/FlatWalkTest.tscn을 열고 F6.
한 단은 res://player/tests/StepDownTest.tscn을 열고 F6. 기본 목표에서 Q를 누르고 체중 이동이 끝나면 E로 뒷발까지 내린다.
공용 프로젝트가 없으면 빈 Godot 4.8 프로젝트 루트에 player 폴더를 그대로 복사한다.

마우스로 흰 발자국을 옮긴 뒤 Q(왼발) 또는 E(오른발)를 한 번 누른다.
Space는 같은 위치에 가능한 다음 발을 선택한다. 처음 양발 모두 가능하면 왼발부터 시작한다.
Shift를 누르면 감도가 1/3로 줄어든다. 흐린 표시는 디딜 수 없는 위치다.
체중 이동이 끝나면 다음 발 앞쪽에 조준점이 다시 나타난다.
V는 뒤쪽 대각선, B는 옆 시점이다. 같은 키로 1인칭에 복귀한다.
시점을 바꿔도 목표가 유지되며, 마우스를 움직이면 현재 시점에서 조준한다.
R은 재시작, Esc는 마우스 잠금 전환이다.

## 검사
T로 입력 검사를 실행하거나 프로젝트 루트에서 아래 명령을 사용한다.

~~~sh
godot --headless --max-fps 60 res://player/tests/FlatWalkTest.tscn -- --verify
godot --headless --max-fps 60 res://player/tests/FlatWalkTest.tscn -- --verify --side
godot --headless --max-fps 60 res://player/tests/StepDownTest.tscn -- --verify
~~~

## 맵 연결

공용 README 합의 전 임시 접점. 지면은 StaticBody3D 레이어 1 (ground_mask로 변경).
Player.tscn의 원점을 바닥의 양발 중앙에 놓고 로컬 -Z를 진행 방향으로 둔다.
foot_landed(foot, position, normal, supported)는 착지 순간 한 번 발생한다.
foot은 왼발 0, 오른발 1이며 좌표와 법선은 월드 기준이다. contacts에 양발 결과를 보관한다.
시작점은 인스턴스 배치로 받는다. 골, 낙상, 완주 신호는 팀 합의 대기 중이다.
몸통과 머리는 렌더 레이어 2에 두고 1인칭 카메라에서 제외한다. 그림자 전용 메시는 레이어 1에 둔다.
평평한 정적 지면과 15cm 아래의 수평면을 지원한다. rig.gd와 gear.gd를 함께 사용한다.
