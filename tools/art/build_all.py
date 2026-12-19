"""모든 도트 그래픽을 다시 만든다: python3 tools/art/build_all.py
같은 시드를 쓰므로 몇 번을 돌려도 같은 결과가 나온다. 결과는 assets/sprites/ 아래 PNG (+ _n.png 노멀맵).
원칙 0 (직선·직각): 모든 모양은 lib.py 의 직교 도형 함수로 만든다."""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import character, flora, gear, giants, ground, kit, luts, ruins, trees, ui, village  # noqa: E402

t = time.time()
print("바닥·지형 타일", ground.build())
print("나무", trees.build())
print("덤불·풀·바위", flora.build())
print("폐허·소품", ruins.build())
print("거대 유적·크로놀리스", giants.build())
print("아르데아 유적 건물", village.build())
print("구조물 (부품 키트 설계도)", kit.build())
print("기사 시트", character.build())
print("무기·아이콘·몬스터", gear.build())
print("UI 틀·커서", ui.build())
print("LUT", luts.build())
print("완료 %.1f초" % (time.time() - t))
