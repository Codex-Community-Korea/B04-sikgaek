# 하산 숲길·낙엽 발소리

숲길과 낙엽 위를 걷는 소리를 한 걸음씩 분리한 WAV 22개다. 현재 실제 발이 닿는 순간에만 이끼·숲 지면에서 재생한다.

## 파일과 사용 범위

- Godot 경로는 `res://assets/audio/forest_steps/footstep_forest_01.wav`부터 `footstep_forest_22.wav`까지다. 모두 44.1 kHz 모노다.
- [timings.csv.txt](timings.csv.txt)에 각 파일명, 원본 구간의 시작·끝과 길이(초), 피크 레벨(dBFS)을 기록했다.
- 돌·자갈·목재 계단용 발소리는 별도로 준비해야 한다.

## 출처와 가공

Kevin Boucher의 [Footsteps, forest floor, leaves etc 1](https://www.zapsplat.com/music/footsteps-forest-floor-leaves-etc-1/)을 사용했다. ZapSplat의 해당 음원 페이지에 표시된 라이선스는 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)이다. 원본 스테레오 MP3를 구간별로 분리해 모노 WAV로 변환했다. Codex로 22개 파일의 디코딩과 구간표 대조를 수행했다. Windows에서 실제 착지에 따른 재생과 샘플 선택을 검증했다. 스피커별 체감 음량은 별도 확인이 필요하다.

## 기타 음향 작업 현황

로컬 sound-work 폴더의 MP3 후보 58개는 이번 커밋에서 제외했다. 바위·미끄러짐·낙상, 의류·나뭇가지, 숲·날씨, 동물, 호흡·비명, 버스 엔진음 등은 최종 선별과 개별 출처·라이선스 확인이 필요하다. 선별 후 무음과 음량을 조정하고 필요한 환경음은 루프를 점검한다. 위 CC0 표기는 이 폴더의 발소리 원본에만 해당한다.
