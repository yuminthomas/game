"""모든 도트 그래픽을 다시 만든다: python3 tools/art/build_all.py
같은 시드를 쓰므로 몇 번을 돌려도 같은 결과가 나온다. 결과는 assets/sprites/ 아래 PNG (+ _n.png 노멀맵)."""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import buildings, character, icons, nature, props, tiles, village_props  # noqa: E402

t = time.time()
print("타일", tiles.build())
print("자연물", nature.build())
print("오브젝트", props.build())
print("건물", buildings.build())
print("마을 소품·밭", village_props.build())
print("기사 시트", character.build_knight())
print("무기", character.build_weapons())
print("몬스터", character.build_monsters())
print("아이콘", icons.build())
print("완료 %.1f초" % (time.time() - t))
