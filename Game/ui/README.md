# 하산 시작 화면과 야생동물
Godot 4.8에서 ui/showcase.tscn을 F6으로 실행. 시작하기를 누르면 기존 돌길을 배경으로 동물 5종을 확인한다. 1~5 선택, Space 동작 변경, 위아래 방향키 돌길 이동, Esc 메뉴 복귀. 동물은 시각 검수용 배치로 충돌이나 이동 판정을 포함하지 않는다.

게임 연결 시에는 ui/sign.tscn을 CanvasLayer 아래에 배치하고 start_requested를 실제 게임 진입 함수에 연결한다. return_to_menu()로 복귀한다. 조작 안내의 step_help는 임시 Q/E 문구다. 표지판 이미지와 메뉴 글자는 OpenAI 이미지 생성으로 만든 채택 시안이며 커서와 메뉴 입력, 전환은 Codex로 구현했다. 음량과 전체 화면은 사용자 설정 파일에 저장한다.

동물 파일은 제공된 HASAN_Wildlife 및 HASAN_TrailSnake 패키지에서 가져왔다. 개별 Encounter 씬은 동작 순환용이며 TrailSnake.tscn은 기본값에서 이동한다. 시연은 GLB의 AnimationPlayer를 직접 사용한다.
- Microsoft Rocketbox (MIT, Copyright (c) 2020 Microsoft). 노루를 고라니 역할로 수정한 WaterDeer와 참새의 원본 메시와 텍스처, 스킨을 가공하고 관절과 모션을 재구성했다. 배포본에 assets/wildlife/Microsoft-LICENSE.txt를 함께 제공한다.
- https://github.com/microsoft/Microsoft-Rocketbox/tree/master/Assets/Animals/Deer_Roe_Tabby_01
- https://github.com/microsoft/Microsoft-Rocketbox/tree/master/Assets/Animals/Bird_Sparrow_01
- 제공자 기록상 멧돼지, 다람쥐, 뱀 및 동작은 ChatGPT와 Python으로 제작했다. 돌길 출처는 Game/README.md 참고.
