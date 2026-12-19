"""번영의 숲 배치 생성 스크립트 → data/regions/forest_of_prosperity/layout.json
저장소 맨 위에서: python3 tools/layouts/forest_of_prosperity.py  (그 뒤 godot --headless --path . res://tools/build_world.tscn)
layout.json 을 손으로 고쳐도 되지만, 이 스크립트를 다시 돌리면 덮어쓴다. 명령 설명은 docs/WORLD.md 10장, 정한 값은 (decided).
"""
import json,sys
def dump(d, path):
    out=['{']
    keys=list(d.keys())
    for ki,k in enumerate(keys):
        v=d[k]; comma=',' if ki<len(keys)-1 else ''
        if isinstance(v,list) and v and isinstance(v[0],dict):
            out.append(' %s: ['%json.dumps(k,ensure_ascii=False))
            for i,op in enumerate(v):
                out.append('  '+json.dumps(op,ensure_ascii=False)+(',' if i<len(v)-1 else ''))
            out.append(' ]'+comma)
        else:
            out.append(' %s: %s%s'%(json.dumps(k,ensure_ascii=False),json.dumps(v,ensure_ascii=False),comma))
    out.append('}')
    open(path,'w').write('\n'.join(out)+'\n')
    json.load(open(path))


A=lambda c,r,**k: dict(op="area",layer=k.pop("layer","walk"),c=c,r=r,**k)
P=lambda layer,pts,w=2,**k: dict(op="path",layer=layer,pts=pts,width=w,**k)
T=[]
# ---- 장소별 걸을 수 있는 땅 (그 밖은 숲)
T+=[
 {"_":"바람 초원 (남쪽, 넓게 트인 초원)"},
 A([66,200],[50,34]), A([190,200],[50,34]), A([128,172],[62,12]), A([128,226],[30,14]),
 {"_":"깨어난 풀밭 (시작)"}, A([128,218],[22,16]),
 {"_":"아르데아 유적 (거점)"}, A([126,122],[32,28]),
 {"_":"옛 과수원"}, A([68,128],[20,17]),
 {"_":"피고 지는 꽃밭 (숨김: 과수원 서쪽 나무 띠 뒤, 1칸 틈으로만)"}, A([32,134],[9,12]),
 {"_":"숲의 문턱"}, A([40,92],[26,12]),
 {"_":"깊은 숲"}, A([42,58],[26,15]),
 {"_":"버섯 골짜기 (둥근 분지)"}, A([44,24],[28,12]),
 {"_":"이끼 유적"}, A([116,64],[36,22]),
 {"_":"크로놀리스 언덕"}, A([130,26],[30,11]),
 {"_":"은빛 강"}, A([198,86],[36,16]),
 {"_":"연꽃 호수"}, A([184,48],[22,15]),
 {"_":"안개 폭포"}, A([222,32],[14,16]),
 {"_":"개울 둔덕"}, A([182,128],[20,20]),
 {"_":"지역 경계 쪽 전이 구간 (서: 사막, 동: 평원) — 걸을 수 있는 가장자리"},
 dict(op="rect",layer="walk",a=[10,20],b=[22,118]), dict(op="rect",layer="walk",a=[230,20],b=[240,120]),
]
# ---- 높은 땅
T+=[
 {"_":"크로놀리스 언덕 윗면 + 계단 둘"},
 dict(op="plateau",c=[130,20],r=[22,8]), dict(op="stairs",x=118,width=3), dict(op="stairs",x=140,width=3),
 {"_":"풍차 언덕 (바람 초원 동쪽)"}, dict(op="plateau",c=[204,180],r=[13,6]), dict(op="stairs",x=200,width=3),
 {"_":"옛 석상 언덕 (바람 초원 서쪽)"}, dict(op="plateau",c=[44,182],r=[9,4]), dict(op="stairs",x=44,width=2),
 {"_":"안개 폭포 윗단 = 폭포 뒤 동굴 (숨은 장소): 계단은 폭포 물줄기 뒤에만"}, dict(op="plateau",c=[222,16],r=[14,5]), dict(op="stairs",x=221,width=2),
]
# ---- 길 (흙길, 폭 2~4)
T+=[
 {"_":"주 동선: 깨어난 풀밭 → 바람 초원 → 아르데아 남문"},
 P("dirt",[[122,222],[128,206],[128,186],[126,152]],3),
 {"_":"아르데아 큰길 (마을 안은 돌길)"},
 P("dirt",[[126,120],[126,92]],4), P("dirt",[[126,120],[160,122]],4), P("dirt",[[126,120],[92,122]],4),
 P("stone",[[126,120],[126,100]],4), P("stone",[[126,120],[126,144]],4), P("stone",[[126,120],[150,121]],4), P("stone",[[126,120],[102,121]],4),
 dict(op="area",layer="stone",c=[126,121],r=[12,7]),
 {"_":"서쪽 갈래: 과수원 → 숲의 문턱 → 깊은 숲 → 버섯 골짜기"},
 P("dirt",[[92,122],[70,126],[60,108],[44,96]],2), P("dirt",[[44,96],[40,74],[44,56]],2), P("dirt",[[44,56],[46,36],[44,26]],2),
 {"_":"동쪽 갈래: 개울 둔덕 → 은빛 강 → 연꽃 호수 → 안개 폭포"},
 P("dirt",[[160,122],[182,128],[194,104],[198,90]],2), P("dirt",[[198,90],[186,64],[184,56]],2), P("dirt",[[200,52],[216,44],[222,38]],2),
 {"_":"북쪽: 아르데아 북문 → 이끼 유적 → 크로놀리스 언덕"},
 P("dirt",[[126,92],[126,80],[118,80],[118,36]],3), P("dirt",[[141,36],[141,44],[132,52]],2),
 {"_":"지름길 자리 (닫힌 동안 ShortcutGate 가 막음): 버섯 골짜기 → 크로놀리스 언덕 덩굴 길, 옛 과수원 → 바람 초원 서쪽 덩굴 길, 연꽃 호수 ↔ 안개 폭포 무너진 돌다리"},
 P("dirt",[[66,31],[102,31]],2), P("dirt",[[64,142],[64,170]],2), P("stone",[[202,41],[214,41]],2),
 {"_":"가로 연결: 이끼 유적 ↔ 깊은 숲, 이끼 유적 ↔ 연꽃 호수, 바람 초원 ↔ 은빛 강 남쪽, 바람 초원 서쪽 ↔ 숲의 문턱, 은빛 강 → 안개 폭포(동쪽 전이 구간 따라)"},
 P("dirt",[[82,62],[66,58]],2), P("dirt",[[150,60],[166,52]],2), P("dirt",[[214,182],[222,140],[214,104]],2), P("dirt",[[220,90],[232,90],[232,44],[226,44]],2), P("dirt",[[30,188],[14,170],[14,118]],2),
 P("dirt",[[202,186],[202,182]],2),
 {"_":"사막 쪽 무너진 석문으로 가는 길"}, P("dirt",[[24,100],[15,100],[15,64]],2),
 {"_":"숨은 꽃밭으로 가는 좁은 틈"}, P("meadow",[[53,136],[36,136]],1),
]
# ---- 물: 개울(아르데아 동쪽 → 은빛 강), 은빛 강, 연꽃 호수, 폭포 웅덩이, 깨어난 풀밭 개울
T+=[
 {"_":"은빛 강: 연꽃 호수에서 남쪽으로, 동쪽 경계의 빛나는 강으로 흘러감"},
 P("water",[[196,58],[206,74],[208,100],[244,108]],5),
 dict(op="area",layer="water",c=[182,46],r=[12,7],walkable=False),
 dict(op="area",layer="water",c=[222,28],r=[6,4],walkable=False),
 P("water",[[222,30],[206,30],[206,58],[196,58]],3),
 {"_":"개울: 아르데아 동쪽에서 은빛 강으로"}, P("water",[[162,140],[184,136],[200,118],[208,100]],2),
 {"_":"깨어난 풀밭 개울 (남쪽 낭떠러지로)"}, P("water",[[140,208],[146,224],[150,246]],2),
 {"_":"건너는 곳 (여울·다리 자리)"},
 dict(op="ford",a=[205,86],b=[211,91]), dict(op="ford",a=[189,122],b=[194,126]), dict(op="ford",a=[213,104],b=[218,109]),
 dict(op="ford",a=[184,58],b=[188,62]), dict(op="ford",a=[220,24],b=[228,24]),
 {"_":"연꽃 호수 ↔ 안개 폭포 무너진 돌다리 자리 (돌 바닥, 닫힌 동안 ShortcutGate)"}, dict(op="ford",a=[204,40],b=[209,42]), dict(op="rect",layer="stone",a=[204,40],b=[209,42]), dict(op="ford",a=[143,213],b=[148,216]),
]
# ---- 지역 경계 (막힘) — 보이지 않는 벽 없이 지형으로
T+=[
 {"_":"서: 두려움의 사막 쪽 — 모래(흙) 전이 + 낭떠러지 (닫힘)"},
 dict(op="rect",layer="dirt",a=[10,20],b=[16,118]),
 dict(op="rect",layer="void",a=[0,0],b=[8,140],if_closed="west_desert"),
 {"_":"무너진 거대한 석문 뒤 낭떠러지 (석문 너머로 사막 쪽 원경이 보임)"},
 dict(op="rect",layer="void",a=[8,46],b=[22,62],if_closed="west_desert"),
 {"_":"동: 각성의 평원 쪽 — 건널 수 없는 빛나는 강 (닫힘)"},
 dict(op="rect",layer="water",a=[242,0],b=[249,140],walkable=False,if_closed="east_plain"),
 dict(op="rect",layer="void",a=[250,0],b=[256,256]),
 {"_":"북: 영겁의 틈 쪽 — 깊은 낭떠러지 (닫힘)"},
 dict(op="rect",layer="void",a=[0,0],b=[256,7],if_closed="north_rift"),
 {"_":"남·서남: 대륙 가장자리 낭떠러지 (바다 안개)"},
 dict(op="rect",layer="void",a=[0,248],b=[256,256]), dict(op="rect",layer="void",a=[0,140],b=[8,256]),
 {"_":"숲 그늘 띠"}, dict(op="forest_floor",band=2),
 {"_":"비울 곳"}, dict(op="keep_clear",c=[122,222],r=3), dict(op="keep_clear",c=[126,152],r=3),
]
O=[]
O+=[
 dict(op="marker",name="start",at=[122,222]),
 dict(op="node",type="SwordPickup",at=[126,219],reserve=20,name="OldSword"),
 dict(op="node",type="KeyHint",at=[122,225.5],set={"action_list":"move"},name="KeyHint_move"),
 dict(op="node",type="KeyHint",at=[130,216],set={"action_list":"attack"},name="KeyHint_attack"),
 dict(op="node",type="KeyHint",at=[128,200],set={"action_list":"dash"},name="KeyHint_dash"),
 {"_":"아르데아 광장: 크리스탈·쉼터·제작대·창고"},
 dict(op="node",type="PlazaCrystal",at=[126,119],reserve=44,name="PlazaCrystal",landmark=True),
 dict(op="node",type="RestLantern",at=[121.5,123.5],set={"lantern_id":"ardea"},label="아르데아 광장",reserve=30,name="Lantern_ardea"),
 dict(op="node",type="Workbench",at=[118.5,122],reserve=40,name="Workbench"),
 dict(op="node",type="StorageBox",at=[133.5,122],reserve=30,name="Storage"),
 dict(op="lights",items=[["brazier",[118,115.5],True],["brazier",[134.5,115.5],True],["brazier",[118,125.5],True],["brazier",[134.5,125.5],True]]),
 {"_":"첫 스킬서 확정 상자 (바람 초원 북쪽, 무너진 벽 앞)"},
 dict(op="node",type="TreasureChest",at=[150,170],set={"chest_id":"wind_first_book","contents_list":"book:old:auto"},reserve=30,name="FirstSkillbookChest"),
 dict(op="structure",kind="ruin_wall_2",at=[150,168.4],front_clear=False),
 {"_":"쉼터 (빠른 이동)"},
 dict(op="node",type="RestLantern",at=[132,214],set={"lantern_id":"awakening"},label="깨어난 풀밭",reserve=30,name="Lantern_awakening"),
 dict(op="node",type="RestLantern",at=[40,98],set={"lantern_id":"threshold"},label="숲의 문턱",reserve=30,name="Lantern_threshold"),
 dict(op="node",type="RestLantern",at=[192,94],set={"lantern_id":"silver_river"},label="은빛 강",reserve=30,name="Lantern_silver"),
 dict(op="node",type="RestLantern",at=[110,70],set={"lantern_id":"moss_ruins"},label="이끼 유적",reserve=30,name="Lantern_moss"),
 {"_":"크로놀리스 조각 5개 (GDD 10-4): ① 과수원 꽃 필 때 ② 미코라 ③ 이끼 유적 발판 퍼즐 ④ 셀바 ⑤ 폭포 뒤 동굴"},
 dict(op="node",type="ChronoFragment",at=[52,126],set={"fragment_no":1,"requires":"bloom"},reserve=16,index="fragments",id="fragment_1"),
 dict(op="node",type="ChronoFragment",at=[40,24],set={"fragment_no":2,"requires":"dead:forest_of_prosperity:mb_mycora"},index="fragments",id="fragment_2"),
 dict(op="node",type="ChronoFragment",at=[136,80],set={"fragment_no":3,"requires":"flag:puzzle_moss"},reserve=16,index="fragments",id="fragment_3"),
 dict(op="node",type="ChronoFragment",at=[222,38],set={"fragment_no":4,"requires":"dead:forest_of_prosperity:mb_selva"},index="fragments",id="fragment_4"),
 dict(op="node",type="ChronoFragment",at=[228,14],set={"fragment_no":5},reserve=16,index="fragments",id="fragment_5"),
 {"_":"이끼 유적 발판 퍼즐 (순서 힌트는 곁의 벽화)"},
 dict(op="node",type="StepPlates",at=[136,75],set={"puzzle_id":"moss","spots":"-42,0;-14,0;14,0;42,0","order":"2,0,3,1"},reserve=50,decor=True,name="MossPlates"),
 {"_":"벽화 (GDD: 이야기는 벽화로만)"},
 dict(op="node",type="Mural",at=[150,74],set={"mural_id":"moss_plates","picture":"plates","order":"2,0,3,1","lines":"돌판에 네 개의 발판과 점이 새겨져 있다.|점의 수대로 밟으라는 듯하다."},reserve=30,index="murals",id="moss_plates"),
 dict(op="node",type="Mural",at=[108,58],set={"mural_id":"moss_stones","picture":"stones","lines":"하늘에 떠 있는 일곱 개의 돌.|그 아래 서 있는 것은 크로놀리스다.|메리디안은 시간을 돌에 묶어 두었다."},reserve=30,index="murals",id="moss_stones"),
 dict(op="node",type="Mural",at=[30,128],set={"mural_id":"bloom","picture":"bloom","lines":"꽃이 피고, 지고, 다시 핀다.|이곳의 시간은 한 자리를 맴돈다."},reserve=30,index="murals",id="bloom"),
 {"_":"상자 (숨은 꽃밭: 낡은 스킬서, 폭포 뒤 동굴: 희귀 무기)"},
 dict(op="node",type="TreasureChest",at=[36,140],set={"chest_id":"bloom_book","contents_list":"book:old:auto"},reserve=24,name="BloomBookChest"),
 dict(op="node",type="TreasureChest",at=[214,14],set={"chest_id":"falls_cave_rare","contents_list":"weapon:sp_river_harpoon,item:potion:2"},reserve=24,name="FallsCaveChest"),
 dict(op="node",type="TreasureChest",at=[28,66],set={"chest_id":"deep_forest","contents_list":"item:potion:2,item:herb_bundle:2"},reserve=24,name="DeepForestChest"),
 dict(op="node",type="TreasureChest",at=[150,22],set={"chest_id":"chrono_hill","contents_list":"item:return_sand:1,item:chrono_shard:2"},reserve=24,name="HillChest"),
 {"_":"지름길 (한쪽에서만 열림, Game.data.flags shortcut_<id>)"},
 dict(op="node",type="ShortcutGate",at=[96,31],set={"gate_id":"mushroom_hill","kind":"vine","size":[16,80],"open_side":"w"},reserve=20,name="VineGateHill"),
 dict(op="node",type="ShortcutGate",at=[64,156],set={"gate_id":"orchard_meadow","kind":"vine","size":[80,16],"open_side":"n"},reserve=20,name="VineGateOrchard"),
 dict(op="node",type="ShortcutGate",at=[207,41.5],set={"gate_id":"lotus_falls","kind":"bridge","size":[96,88],"open_side":"e"},reserve=20,name="StoneBridgeGate"),
 {"_":"몬스터 (장소별 레벨 대역, GDD 10-5)"},
 dict(op="spawner",id="aw_slime",monster="dew_slime",at=[140,228],count=2,radius=40,lv=[1,1]),
 dict(op="spawner",id="wm_0",monster="dew_slime",at=[60,200],count=3,radius=72,lv=[1,2]),
 dict(op="spawner",id="wm_1",monster="thorn_rabbit",at=[90,176],count=2,radius=72,lv=[2,3]),
 dict(op="spawner",id="wm_2",monster="dew_slime",at=[176,200],count=3,radius=72,lv=[2,3]),
 dict(op="spawner",id="wm_3",monster="thorn_rabbit",at=[218,208],count=3,radius=72,lv=[2,3]),
 dict(op="spawner",id="bb_0",monster="dew_slime",at=[178,134],count=3,radius=64,lv=[3,5]),
 dict(op="spawner",id="bb_1",monster="thorn_rabbit",at=[186,116],count=2,radius=56,lv=[4,5]),
 dict(op="spawner",id="or_0",monster="thorn_rabbit",at=[66,132],count=3,radius=64,lv=[4,6]),
 dict(op="spawner",id="or_1",monster="wither_flower",at=[82,124],count=3,radius=72,lv=[4,6]),
 dict(op="spawner",id="bf_0",monster="wither_flower",at=[26,132],count=3,radius=56,lv=[6,6]),
 dict(op="spawner",id="th_0",monster="echo_wolf",at=[30,90],count=3,radius=64,lv=[5,7]),
 dict(op="spawner",id="th_1",monster="wither_flower",at=[56,96],count=2,radius=48,lv=[5,6]),
 dict(op="spawner",id="df_0",monster="echo_wolf",at=[40,60],count=3,radius=72,lv=[7,8]),
 dict(op="spawner",id="df_1",monster="moss_golem",at=[60,48],count=2,radius=56,lv=[8,9]),
 dict(op="spawner",id="df_2",monster="blink_wisp",at=[26,48],count=2,radius=56,lv=[8,9]),
 dict(op="spawner",id="mv_0",monster="spore_cap",at=[64,26],count=4,radius=72,lv=[8,10]),
 dict(op="spawner",id="mv_1",monster="blink_wisp",at=[24,30],count=2,radius=56,lv=[9,10]),
 dict(op="spawner",id="mr_0",monster="moss_golem",at=[100,70],count=2,radius=64,lv=[8,9]),
 dict(op="spawner",id="mr_1",monster="blink_wisp",at=[146,70],count=3,radius=64,lv=[9,10]),
 dict(op="spawner",id="ch_0",monster="crystal_bat",at=[100,32],count=3,radius=64,lv=[10,11]),
 dict(op="spawner",id="sr_0",monster="shadow_crayfish",at=[186,84],count=3,radius=72,lv=[9,11]),
 dict(op="spawner",id="sr_1",monster="antler_echo",at=[226,76],count=2,radius=64,lv=[10,11]),
 dict(op="spawner",id="ll_0",monster="shadow_crayfish",at=[176,40],count=3,radius=64,lv=[10,11]),
 dict(op="spawner",id="mf_0",monster="antler_echo",at=[214,44],count=2,radius=48,lv=[10,12]),
 dict(op="spawner",id="mf_1",monster="crystal_bat",at=[230,40],count=2,radius=48,lv=[11,12]),
 {"_":"정예 (GDD 10-6, 자리 고정, 죽으면 world.json respawn.elite 뒤에 다시)"},
 dict(op="spawner",id="el_grey_mane",monster="grey_mane",rank="elite",at=[30,56],count=1,radius=8,lv=[9,9]),
 dict(op="spawner",id="el_moss_giant",monster="moss_giant",rank="elite",at=[130,50],count=1,radius=8,lv=[10,10]),
 dict(op="spawner",id="el_giant_crayfish",monster="giant_crayfish",rank="elite",at=[180,54],count=1,radius=8,lv=[11,11]),
 {"_":"중간보스 (GDD 10-7·10-8, 한 번 쓰러뜨리면 다시 생기지 않음)"},
 dict(op="spawner",id="mb_mycora",monster="mycora",rank="midboss",at=[40,20],count=1,radius=4,lv=[9,9]),
 dict(op="spawner",id="mb_selva",monster="selva",rank="midboss",at=[222,36],count=1,radius=4,lv=[11,11]),
]
# ---- 장소별 구조물·광원·경계 연출 (5a)
S=lambda kind,at,**k: dict(op="structure",kind=kind,at=at,**k)
G=lambda kind,at,debris=[],**k: dict(op="giant",kind=kind,at=at,debris=debris,**k)
PR=lambda kind,at,**k: dict(op="prop",kind=kind,at=at,**k)
NEW=[
 {"_":"=== 15단계 5: 장소별 구조물 (부품 키트 st_* · 아르데아 v_* · 거대 유적) ==="},
 {"_":"깨어난 풀밭: 쓰러진 메리디안 잔해 (시작 지점 옆)"},
 G("meridian_remnant",[106,213],[["block_1",[-7.5,1]],["rubble_1",[7.5,1.5]]],landmark=True),
 {"_":"바람 초원: 풍차 폐허(동쪽 언덕 위), 탑의 밑동(서쪽 언덕 위), 쓰러진 거대 석상, 무너진 담장"},
 S("windmill_ruin",[210,179],front_clear=False),
 S("st_tower_base",[47,181],front_clear=False,landmark=True),
 S("st_statue_fallen",[72,214],landmark=True,landmark_kind="statue"),
 S("st_wall_collapsed",[178,228]),
 S("st_stair_dais",[96,184]),
 dict(op="lights",items=[["crystal_0",[64,219]],["crystal_2",[82,218]],["crystal_1",[186,230]]]),
 {"_":"아르데아 유적: 덜 파괴된 큰 건물 두 줄이 광장을 감싸고 남북 큰길은 문루 입구로 지나감 (12단계 배치를 오픈월드 좌표로)"},
 S("v_temple",[110,113]), S("v_wall",[118.4,112.8]), S("v_gatehouse",[126,113],front_clear=False), S("v_wall",[133.6,112.8]), S("v_hall",[142,113]),
 S("v_terrace",[110,135.6]), S("v_wall",[118.4,135.4]), S("v_gatehouse",[126,135.8],front_clear=False), S("v_wall",[133.6,135.4]), S("v_tower",[142,135.6]),
 S("v_house",[99,103]), S("v_house",[153,103]), S("st_hall_ruin",[152,148],front_clear=False),
 dict(op="lights",items=[["torch_wall_0",[121.6,114.4],True],["torch_wall_1",[130.4,114.4],True],["torch_wall_0",[121.6,136.8],True],["torch_wall_1",[130.4,136.8],True]]),
 PR("fountain_dry",[132.5,117],reserve=22,on_path=True), PR("pillar_3",[120,116.2],reserve=16),
 {"_":"아르데아 기억의 장면: 돌 식탁, 빈 우물(키트), 끊어진 빨랫줄, 그네 틀"},
 PR("stone_table",[103,127.6],reserve=24), S("st_well",[148,127.6],front_clear=False), PR("laundry_posts",[155,127],reserve=28), PR("swing_frame",[100,146],reserve=26),
 {"_":"옛 과수원: 줄지어 선 과일나무 (길 둘레는 배치 규칙이 자동으로 비움) + 우물"},
]
import itertools
k=0
for y in [113,118,133,138,143]:
    for x in range(51,90,5):
        NEW.append(PR("tree_small_1_m_%d"%((k*7)%6),[x,y],solid=True)); k+=1
NEW+=[
 S("st_well",[78,128]),
 PR("fence_broken_0",[50,124]), PR("fence_broken_1",[86,146]),
 {"_":"숲의 문턱: 무너진 담장 (초원 → 숲 문턱)"},
 S("st_wall_collapsed",[56,84]),
 {"_":"사막 쪽 경계: 무너진 거대한 석문 (뒤는 낭떠러지, 너머 모래 언덕 원경)"},
 G("giant_gate",[15,64.6],[["block_0",[-8.5,0.8]],["rubble_0",[8.5,1.0]]],landmark=True,landmark_kind="gate"),
 {"_":"깊은 숲: 반쯤 묻힌 거대한 석조 문틀"},
 S("st_buried_frame",[58,52],landmark=True,landmark_kind="ruin"),
 {"_":"이끼 유적: 신전 회랑 — 무너진 석문(입구) → 기둥 회랑·반쯤 무너진 홀(벽화)·계단 단상"},
 S("st_gate_broken",[119,66],front_clear=False,landmark=True,landmark_kind="temple"),
 S("st_colonnade",[98,54]), S("st_hall_ruin",[142,56],front_clear=False), S("st_stair_dais",[98,82]), S("st_wall_collapsed",[146,84]),
 dict(op="lights",items=[["torch_wall_0",[114.5,67.2],True],["torch_wall_1",[123.5,67.2],True],["brazier",[134,64]],["brazier",[150,64]]]),
 {"_":"크로놀리스 언덕: 부서진 거대 크로놀리스와 떠 있는 파편"},
 G("chronolith_broken",[130,23],[["chrono_shard_0",[-7,1]],["chrono_shard_1",[7,0.5]],["chrono_shard_2",[-11,-3]],["chrono_shard_3",[11,-4]],["chrono_shard_2",[-4,-7]],["chrono_shard_0",[5,-8]]],landmark=True,landmark_kind="chronolith"),
 dict(op="lights",items=[["brazier",[121,26.5]],["brazier",[139,26.5]]]),
 {"_":"은빛 강: 여울 위 돌다리"},
 S("st_bridge",[208,91.6],front_clear=False),
 {"_":"안개 폭포: 윗단에서 웅덩이로 쏟아지는 폭포"},
 dict(op="node",type="Waterfall",at=[222,24.2],set={"width":96,"height":52},reserve=60,name="MistFalls",index="landmarks",landmark_kind="falls"),
 {"_":"동쪽 경계: 건널 수 없는 빛나는 강 (청크마다 한 조각)"},
]
for y0,y1 in [(7,32),(32,64),(64,96),(96,128),(128,140)]:
    NEW.append(dict(op="node",type="GlowStream",at=[242,y0],set={"size":[112,(y1-y0)*16],"flow":[0,1]},decor=True,name="GlowStream_%d"%y0,if_closed="east_plain"))
NEW+=[
 {"_":"경계 전이 구간: 서(사막) 마른 덤불·바위, 동(평원) 잿빛 바위, 북(영겁의 틈) 결정 조각"},
 dict(op="small",kinds=["bush_flower_2_0","bush_flower_2_1","bush_low_2_2","rock_s_0_0","rock_s_1_1"],count=26,radius=14,**{"in":[10,20,14,98]}),
 dict(op="small",kinds=["rock_m_0_0","rock_s_2_0","rock_l_1_0","rubble_2"],count=22,radius=16,**{"in":[228,20,14,100]}),
 dict(op="small",kinds=["crystal_0","crystal_1","crystal_2","crystal_3"],count=8,radius=16,**{"in":[108,12,46,6]}),
]

O+=NEW
O+=[
 {"_":"나무·덤불·잔해 (장소마다 밀도: 숲 빽빽, 초원 듬성)"},
 dict(op="forest",edge=2,density=1.0),
 dict(op="groves",**{"in":[8,154,240,92]},count=30,avoid=[[98,196,60,44]]),
 dict(op="groves",**{"in":[10,40,64,70]},count=26,per=[3,5]),
 dict(op="groves",**{"in":[46,106,46,44]},count=0,per=[2,3]),
 dict(op="groves",**{"in":[74,40,86,52]},count=8),
 dict(op="groves",**{"in":[160,30,80,120]},count=16),
 dict(op="bushes",count=60),
 dict(op="ruins",**{"in":[74,40,86,52]},count=10),
 dict(op="ruins",**{"in":[8,154,240,92]},count=14),
 dict(op="small",kinds=["rock_m_0_1","rock_m_2_0","rock_l_1_1","rock_m_1_0","rock_l_2_1"],count=40,radius=18),
 dict(op="glow_flora",count=120),
 dict(op="butterflies",count=24,**{"in":[8,154,240,92]}),
 dict(op="butterflies",count=6,**{"in":[46,106,46,44]}),
]
dump({"_comment":"번영의 숲 배치 (tools/build_world 가 읽는다). 좌표는 지역 안 칸. terrain: 땅 만들기 순서 (area/rect/path/plateau/stairs/ford/forest_floor/keep_clear, layer = walk/meadow/dirt/stone/water/void/rim). objects: 오브젝트 (prop/structure/giant/lights/node/spawner/marker/forest/groves/bushes/ruins/small/glow_flora/butterflies, in = 흩뿌리기 범위 [x,y,폭,높이], avoid = 피할 범위). if_closed/if_open = region.json barriers 상태에 따라. {\"_\": …} 는 설명 줄 (무시). (decided)",
      "seed":1501,"tree_mix":{"round":4,"tall":2,"small":2},"terrain":T,"objects":O}, "data/regions/forest_of_prosperity/layout.json")
