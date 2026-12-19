class_name RegionMap
extends Resource
## 지역 지도 (tools/build_world 가 만든다): 칸마다 지형 코드(GameZone.terrain 과 같은 뜻)와 장소 번호.
## 장소 번호 = region.json places 순서 + 1 (0 = 장소 없음 → 지역 기본값).

@export var size := Vector2i(256, 256)          # 칸
@export var terrain := PackedByteArray()
@export var places := PackedByteArray()
## 지형 그림 정보: 칸마다 물 모서리 비트(웡 타일 0~15) — 물에 잠김(Wading) 판정을 청크 없이도
@export var water_bits := PackedByteArray()
## 칸마다 숲 바닥(meadow) 타일 여부 — 발소리
@export var meadow := PackedByteArray()
## 지도에 그릴 것 (빌더가 모음, 지역 안 px): {"fast_travel": [{id, name, pos, kind}], "markers": {이름: pos},
## "chests": [{id, pos}], "fragments": [{id, pos}], "murals": [{id, pos}], "landmarks": [{kind, pos}]}
@export var index := {}
