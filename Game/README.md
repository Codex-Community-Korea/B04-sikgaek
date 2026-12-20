# RockPath · 돌길 모듈

2026-12-20 오전 11시 이후 제작한 돌길과 이를 살펴보는 Godot 4.8용 별도 프로젝트다. 기존 게임의 조작, 캐릭터, 배경 코드, 전용 이미지나 음원을 포함하지 않는다. 완성된 출품작은 아니다.

## 실행과 활용

1. Godot 4.8에서 이 폴더의 project.godot을 열어 리소스 가져오기를 마치고 F5를 누른다.
2. ↑와 ↓로 경사면을 따라 앞뒤로 이동한다. 넓은 돌계단, 젖은 돌, 크기가 다른 좌우 길을 확인할 수 있다.
3. 독립적인 새 프로젝트에서 쓰려면 route.gd, roche17 폴더, textures 폴더를 프로젝트 루트의 같은 위치에 둔다. 기존 파일이 있으면 덮어쓰지 말고 병합한다.
4. 부모 Node3D에서 var path = preload("res://route.gd").new() 로 만든 후 _ready에서 path.build(self)를 한 번 호출한다. 매 프레임 path.update_motion(경과초)를 호출한다. inspect.gd는 독립적인 카메라와 바닥 예시다.
5. path.start는 양발의 초기 인덱스, path.steps는 오른발부터 시작하는 추천 순서다. path.pick(원점, 정규화한 방향)은 부모 좌표계에서 돌 표면을 조준한다. path.top_at(돌, Vector2(가로, 전방))은 돌 표면 좌표를 반환한다. 빗나가면 각각 빈 Dictionary와 Vector3.INF를 돌려준다.

실제 검증 · Godot 4.8 Compatibility 렌더러에서 독립 미리보기를 실행하여 147개 발판과 추천 41걸음이 로드되는 것을 확인했다. 독립 미리보기에는 플레이어나 성공·실패 판정이 없다. 동일한 경로 모듈의 보폭 테스트는 별도 비제출용 환경에서 진행했다.

모델 재생성이 필요할 때만 tools/bake_roche.py를 사용한다. Python 3.12와 NumPy, Pillow를 설치하고 원본 GLB 경로를 인자로 넘긴다. 변환 결과가 roche17에 저장되므로 수정본은 별도로 보관한다.

## 제작 기록

- 사전 준비 및 참고 자료. 기획과 조작 테스트를 위한 기존 Hasan 프로젝트가 2026-12-20 10시 2분에 만들어졌다. 이 프로젝트 자체를 제출용으로 사용하지 않는다.
- 당일 작업. 11시 이후 사용자가 제공한 GLB의 정보를 읽고 새 모델, 표면 셰이더, 147개 발판과 자갈 12,200개, 굽은 경로와 표면 검사 모듈을 만들었다. 카메라에서 바닥으로 투사한 광선과 화면에 보이는 돌 메시의 교차점을 사용한다. 작은 자갈과 길 양쪽 장식은 발판이 아니다.
- 역할. 사용자가 모델과 시각 참고 자료, 경로 요구를 제공했다. 기존 기획서의 역할안은 김아인 게임 제작·밸런스, 김혜중 에셋·발표 자료다. 실제 팀원별 기여 분담은 확인 전이다.
- AI 활용. OpenAI Codex (GPT-6)로 GLB 구조 확인, 메시 경량화 및 재질 변환 코드, Godot 스크립트와 셰이더, 자동 테스트를 작성했다. 화면을 보고 자갈 크기, 그늘과 햇빛, 표면 선택 판정을 조정했다. 별도 생성형 이미지·3D 서비스와 게임 내 AI는 사용하지 않았다.
- 한계. 하나의 스캔을 여러 방향과 크기로 변형해 일부 무늬가 반복된다. 배치는 재시작해도 같으며 개별 지름은 모델 변형에 따라 달라진다. 표면 검사는 발의 기준점 하나로 수행하며 신발 전체의 관절 물리는 포함하지 않는다.

## 돌길 에셋과 사용 범위

- [TD n°6 - Roche n°17](https://sketchfab.com/3d-models/td-n6-roche-n17-24e318ac63264036a9ec5e5c54f10096) · [yannhautevelle](https://sketchfab.com/yannhautevelle) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). 사용자가 제공한 td_n6_-_roche_n17.glb의 메타데이터 기준. 원본은 보존하고 돌 모양과 표면 색, 법선을 다시 추출했다. 373,544개 삼각형을 디딤돌 3,072개와 자갈 192개로 각각 단순화했다. 재질의 조명 반응, 색, 젖은 효과, 크기와 방향을 변경했다. 배포 시 이 출처와 변경 내역을 함께 제공한다.
- [Mossy Rock](https://polyhaven.com/a/mossy_rock) · [Poly Haven CC0](https://polyhaven.com/license). 일반 돌 일부의 이끼 색상. 별도 미끄러짐 규칙은 없다.
- [Forest Floor](https://polyhaven.com/a/forest_floor) · [Poly Haven CC0](https://polyhaven.com/license). 자갈 아래 흙과 낙엽. 두 Poly Haven 재질은 공개 배포된 원본 외부 이미지다.
- [Godot 4.8](https://godotengine.org/license/) · MIT. 장면 표시, 입력과 삼각형 교차 검사. 실행 파일 배포 시 엔진과 포함 라이브러리의 고지도 챙긴다.
- 준비 도구인 [NumPy](https://numpy.org/doc/stable/license.html) (BSD-3-Clause)와 [Pillow](https://github.com/python-pillow/Pillow/blob/main/LICENSE) (HPND)는 오프라인 모델 변환에만 사용했다. 게임을 실행할 때 설치할 필요가 없다.
