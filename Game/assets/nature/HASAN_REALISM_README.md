# HASAN 실사 에셋 업데이트 (2026-12-20)

기존 패키지를 대체하는 부분과 유지하는 부분을 구분한 추가 자료. 출품 전용 사전 에셋이 아닌 Poly Haven 공개 원본을 대회 당일 다운로드하여 기존 메시의 해상도/재질을 조정했다. Campus War 4·5·7장 규칙 기준; 외부 에셋과 작업 내용을 README에 명시. 현장 운영진의 최신 규정 우선.

## Godot 적용 순서

1. 모든 압축은 HASAN_Realism/ 공통 루트로 풀린다. models/와 materials/를 원하는 프로젝트 경로에 복사. 동일한 이름의 기존 폴더와 섞지 말고, 기존 모델을 이미 사용한 경우 .tscn의 리소스 경로를 새 파일로 바꾼 후 기존 폴더 삭제.
2. pine_tree_01: 성목 3개 forest 변형(pine_a_forest.glb, pine_b_forest.glb, pine_c_forest.glb)을 먼저 배치. 약 70k triangles/개체라 무제한 반복 금지. 원거리에는 더 낮은 LOD/멀티메시/컬링 적용. pine_a_hero.glb는 416k triangles인 고밀도 원본 LOD2로 가까운 나무 한두 개만 사용. 각 GLB는 독립적인 원점 기준으로 재정렬한 메시, 재질 내장. 한국 소나무 정확한 종은 미확인.
3. fern_02, grass_medium_01, shrub_02, weed_plant_02, moss_01의 2k glTF는 기존 1k를 대체. 메시 형상은 원본 유지, 색상/알파 결합 PNG와 alpha scissor(mask), double-sided 설정을 내장. Godot 프로젝트에 .gltf/.bin/textures 폴더 통째로 복사.
4. 7개 지면 PBR: 4K diffuse/normal, 2K ARM/displacement. Godot StandardMaterial3D에서 diffuse=Albedo, nor_gl=Normal, ARM의 R=AO/G=Roughness/B=Metallic, disp=Height. 젖은 지면은 mud_forest/brown_mud_leaves_01 중심으로 사용하고 일반 낙엽/솔잎 텍스처와 블렌딩. 커다란 평면에 전부 동일하게 반복하지 말고 스케일/블렌드 조정.
5. 고목, 그루터기, 뿌리, 기존 어린 소나무와 전나무, 활엽수, 원래 동물/아이콘은 기존 파일을 유지한다. 새 성장형 소나무는 기존 어린 소나무의 보완이며, 같은 종의 성장단계를 혼합할 수 있음. 정확한 참나무 및 실사 동물 추가 모델은 미확보.

## 추가/교체 목록 및 라이선스

모든 새 자료는 Poly Haven의 CC0 1.0. https://polyhaven.com/license ; https://creativecommons.org/publicdomain/zero/1.0/ . 상업적 사용, 변경, 재배포 가능. 원본 전통 모델링/촬영/스캔 제작자와 출처 명시. 다운로드 원본 크기 및 MD5 체크 후 포맷 가공.

| 경로 | 제작자 | 원본 페이지 | 용도 |
|---|---|---|---|
| models/fern_02 | Rob Tuytel, Rico Cilliers | https://polyhaven.com/a/fern_02 | 고사리 4변형 |
| models/grass_medium_01 | Rob Tuytel, Rico Cilliers | https://polyhaven.com/a/grass_medium_01 | 풀 포기 |
| models/moss_01 | Rob Tuytel | https://polyhaven.com/a/moss_01 | 이끼 |
| models/pine_tree_01 | Rob Tuytel, Rico Cilliers | https://polyhaven.com/a/pine_tree_01 | 성목 소나무 원본 3종, 14.9~20.4m 스케일; hero + 숲용 메시 |
| models/shrub_02 | Rico Cilliers | https://polyhaven.com/a/shrub_02 | 숲 가장자리 수풀 |
| models/weed_plant_02 | Rob Tuytel, Rico Cilliers | https://polyhaven.com/a/weed_plant_02 | 잡초 포기 |
| materials/brown_mud_leaves_01 | Rob Tuytel | https://polyhaven.com/a/brown_mud_leaves_01 | 낙엽 섞인 흙, 습기 표현 |
| materials/forest_floor | eye-candy.xyz | https://polyhaven.com/a/forest_floor | 낙엽과 흙 |
| materials/forrest_ground_01 | Rob Tuytel | https://polyhaven.com/a/forrest_ground_01 | 숲 바닥, 잔가지와 이끼 |
| materials/forrest_ground_03 | Rob Tuytel | https://polyhaven.com/a/forrest_ground_03 | 솔잎과 잔가지, 흙 |
| materials/gravel_floor | Jenelle van Heerden, Matterfield | https://polyhaven.com/a/gravel_floor | 자갈 |
| materials/mud_forest | eye-candy.xyz | https://polyhaven.com/a/mud_forest | 젖은 숲 진흙 |
| materials/rough_wood | Rob Tuytel | https://polyhaven.com/a/rough_wood | 목재 계단 및 데크 |

### 변경한 부분
- pine_tree_01: Poly Haven Blender 원본(제작진의 LOD2 메시 포함)을 다운로드. Blender 4.3.2에서 LOD2 모델 복사 후 개체별 지면 중앙 피벗 정렬, 3종 숲용 Decimate 처리, GLB로 내보내기. 컬러/알파 결합 및 마스크 설정, 16bit PNG 일부를 8bit JPEG 품질 94로 변환하여 용량 절감. 원본 .blend 570MB는 압축 파일에 포함하지 않음. 재다운로드: https://polyhaven.com/a/pine_tree_01 .
- 5종 식생: 공식 2K glTF 의존 파일 다운로드, separate alpha와 base color를 RGBA PNG로 결합. MASK 0.4, 양면 렌더링. 새 geometry 생성 없음.
- 7종 재질: 공식 이미지 원본, 수정 없음. 고해상도 색상/노멀과 중간 해상도 ARM/height로 조합.

### 검증 및 제약
- Godot 4.8 headless editor import로 4개 GLB + 5개 glTF 모델의 임포트를 완료. 파일 의존성 및 메시 메타데이터 검증. 게임 씬 전체 렌더 및 프레임레이트는 미검증.
- 외형이 사실적이어도 무료 라이선스 명시/저자와 제작 배경 불명확/타사 생성형 AI 모델 가능성이 있는 신규 동물 모델은 채택하지 않았다. Sketchfab의 CC0 유혈목이 실사 스캔은 다운로드 미완료: https://sketchfab.com/3d-models/cc0-tiger-keelback-snake-r-tigrinus-1796715199f94c20b15a79111b3a1d44 . 기존 노루는 대체 후보로 유지(고라니와 다른 종, 애니메이션 없음). 기존 저폴리 멧돼지는 사용 보류.
- 기존 HASAN_ASSET_README.md의 기존 자료 라이선스 기록을 함께 관리. 새 자료는 이 문서 기준.
