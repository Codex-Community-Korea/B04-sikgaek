# 하산 시작 화면과 야생동물
Godot 4.8에서 ui/showcase.tscn을 F6으로 실행. 시작하기를 누르면 기존 돌길을 배경으로 동물 5종을 확인한다. 1~5 선택, Space 동작 변경, 위아래 방향키 돌길 이동, Esc 메뉴 복귀. 동물은 시각 검수용 배치로 충돌이나 이동 판정을 포함하지 않는다.

게임 연결 시에는 ui/sign.tscn을 CanvasLayer 아래에 배치하고 start_requested를 실제 게임 진입 함수에 연결한다. return_to_menu()로 복귀한다. 조작 안내의 step_help는 임시 Q/E 문구다. 표지판 이미지와 메뉴 글자는 OpenAI 이미지 생성으로 만든 채택 시안이며 커서와 메뉴 입력, 전환은 Codex로 구현했다. 음량과 전체 화면은 사용자 설정 파일에 저장한다.

동물 파일은 제공된 HASAN_Wildlife 및 HASAN_TrailSnake 패키지에서 가져왔다. 개별 Encounter 씬은 동작 순환용이며 TrailSnake.tscn은 기본값에서 이동한다. 시연은 GLB의 AnimationPlayer를 직접 사용한다.
- Microsoft Rocketbox (MIT, Copyright (c) 2020 Microsoft). 노루를 고라니 역할로 수정한 WaterDeer와 참새의 원본 메시와 텍스처, 스킨을 가공하고 관절과 모션을 재구성했다. 배포본에 assets/wildlife/Microsoft-LICENSE.txt를 함께 제공한다.
- https://github.com/microsoft/Microsoft-Rocketbox/tree/master/Assets/Animals/Deer_Roe_Tabby_01
- https://github.com/microsoft/Microsoft-Rocketbox/tree/master/Assets/Animals/Bird_Sparrow_01
- 제공자 기록상 멧돼지, 다람쥐, 뱀 및 동작은 ChatGPT와 Python으로 제작했다. 돌길 출처는 Game/README.md 참고.

## 통합 실행

- `Game/project.godot`에서 **F5**를 누르면 `ui/run_shell.tscn`이 실제 게임 캡처 위에 간단한 제목과 시작 버튼을 보여 준다. **시작하기**를 누른 뒤에만 실제 `MountainTrail.tscn`이 로드된다.
- **Esc**는 플레이를 멈추거나 재개한다. 일시정지 화면에서는 계속 걷기, 처음부터 다시, 메인 메뉴를 고른다. 메인 메뉴 복귀는 진행 중인 런을 끝낸다. **R**은 플레이 중 재시작이다.
- 완주하면 현재 플레이 화면 위에 기록이 표시된다. **다시 걷기** 또는 **메인 메뉴**를 선택한다. 구간 이동으로 시작한 테스트는 테스트로 표시하며 기록을 저장하지 않는다.
- 제목·정지·결과 메뉴는 마우스, 방향키·Enter, 패드 D-pad·A/B를 사용할 수 있다. 실제 산길 조작은 마우스와 Q/E 기준이다.
- 기본 실행에는 타이틀이 표시된다. 개발용 `-- --verify`, `-- --playtest`, `-- --tour`, `-- --rear`만 기존 플레이 씬으로 곧장 간다. 팀 원본 문서의 F6 쇼케이스는 애니메이션 검수용이며 통합판 메인 진입에 쓰지 않는다.
- 팀 제목 일러스트는 커밋 `9f7ab123db458607d7ca52cca8e4489bc9abc1c2`의 시안이다. `ui/sign.tscn`과 그림·조작법·설정은 별도 시안으로 보존했다. 운영 제목의 배경 `descent_title_view.png`는 이 프로젝트를 직접 실행해 찍은 캡처이며, 미리보기용 세계를 별도로 실행하지 않는다.
