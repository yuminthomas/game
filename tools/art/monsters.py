"""15단계 5: 번영의 숲 몬스터 (GDD 10-5 일반 8종, 10-6 정예 3종, 10-7·10-8 중간보스 2종).
7단계 상자 세계 그대로: 몸은 상자(밝은 윗면 + 어두운 앞면 + 오른쪽 옆면), 면마다 한 색, 빛나는 눈·결정만 작은 디테일.
시트 규격은 gear.py 와 같다: 가로 4 × 세로 5 (대기4 / 이동4 / 예고2 / 공격3 / 피격1), 오른쪽을 봄, 발밑 = 프레임 아래에서 2px.
프레임 크기 F = 32 × S (정예 S=1.5 → 48, 중간보스 S=2 → 64). 모든 좌표에 S 를 곱해 반올림 — 큰 몬스터도 같은 도트 밀도.
"""
from lib import Canvas, N_FRONT, box, face, sheet

# 종류: (그리는 함수 이름, 배율 S, 색 바꾸기)
KINDS = {
    "echo_wolf": ("wolf", 1.0, {}),
    "moss_golem": ("golem", 1.0, {}),
    "blink_wisp": ("wisp", 1.0, {}),
    "spore_cap": ("cap", 1.0, {}),
    "shadow_crayfish": ("crayfish", 1.0, {}),
    "antler_echo": ("deer", 1.0, {}),
    "crystal_bat": ("bat", 1.0, {}),
    "wither_flower": ("flower", 1.0, {}),
    # 정예
    "grey_mane": ("wolf", 1.5, {"S4": "S5", "S2": "S3", "B5": "P3", "mane": "S6"}),
    "moss_giant": ("golem", 1.5, {"S3": "S2", "S1": "S0", "T3": "T4", "vine": True}),
    "giant_crayfish": ("crayfish", 1.5, {"B2": "B3", "B1": "B2"}),
    # 중간보스
    "mycora": ("cap", 2.0, {"B3": "V2", "B1": "V1", "B5": "P3", "roots": True}),
    "selva": ("deer", 2.0, {"S4": "S6", "S2": "S5", "S1": "S4", "branch": True}),
}
ROWS = [4, 4, 2, 3, 1]


class P:
    """배율을 곱해 그리는 붓. 좌표·크기는 32px 기준으로 적는다."""
    def __init__(self, cv, s, sw):
        self.cv, self.s, self.sw = cv, s, sw

    def c(self, name):
        return self.sw.get(name, name)

    def n(self, v):
        return int(round(v * self.s))

    def box(self, x, y, w, th, fh, top, front, side=None, hgt=1.0):
        box(self.cv, self.n(x), self.n(y), max(1, self.n(w)), max(1, self.n(th)), max(1, self.n(fh)),
            self.c(top), self.c(front), self.c(side) if side else None, max(1, self.n(1)) if side else 0, hgt)

    def face(self, x, y, w, h, name, hgt=1.0):
        face(self.cv, self.n(x), self.n(y), max(1, self.n(w)), max(1, self.n(h)), self.c(name), N_FRONT, hgt)


HIT = {"top": "S6", "front": "S4"}


def wolf(p, row, f, feet):
    """잔향 늑대 / 회색 갈기: 낮고 긴 몸 상자 + 머리 상자, 움직일 때 뒤에 잔상(옅은 색 같은 모양)."""
    run = [[0, 0, 0, 0], [0, 1, 2, 1], [0, -1], [0, 3, 1], [0]][row][f]
    hit = row == 4
    top, front = (HIT["top"], HIT["front"]) if hit else ("S4", "S2")
    x = 6 + (3 if row == 3 and f == 1 else 0)
    y = feet - 12 - (2 if row == 3 and f == 1 else 0) + (1 if row == 2 else 0)
    if row == 1 or (row == 3 and f == 1):     # 잔상: 0.3초 먼저/늦게 움직이는 옅은 그림자 (GDD 디자인)
        p.box(x - 4, y + 1, 14, 2, 5, "B2", "B1")
    p.box(x, y, 15, 3, 5, top, front, "S1")                       # 몸
    if "mane" in p.sw: p.box(x + 9, y - 2, 6, 2, 5, "mane", "S4")  # 갈기
    p.box(x + 13, y - 3, 7, 2, 4, top, front, "S1", 1.3)         # 머리
    p.box(x + 19, y, 3, 1, 2, top, front)                        # 주둥이
    p.face(x + 14, y - 6, 2, 3, front, 1.4)                      # 귀
    p.face(x + 18, y - 1, 1, 1, "B5", 1.6)                       # 눈
    p.face(x - 3, y + 1, 4, 2, front)                            # 꼬리
    for k, lx in enumerate([x + 1, x + 4, x + 10, x + 13]):       # 다리
        lift = (run if k % 2 == 0 else -run) if row == 1 else 0
        p.face(lx, y + 8, 2, max(1, 4 - abs(lift) // 2), "S1", 0.9)
    if row == 2: p.face(x + 1, y - 1, 12, 1, "P3", 1.7)            # 예고: 등줄 빛


def golem(p, row, f, feet):
    """이끼 돌이 / 고목 이끼 거인: 크고 느린 돌 상자, 윗면 이끼, 가슴 결정. 공격은 두 팔 내리치기."""
    lean = [[0, 0, 0, 0], [0, 1, 0, -1], [0, -1], [-2, 2, 1], [0]][row][f]
    hit = row == 4
    top, front = (HIT["top"], HIT["front"]) if hit else ("S3", "S1")
    x = 7 + lean
    p.box(x, feet - 22, 18, 4, 16, "T3" if not hit else top, front, "S0")       # 몸 (윗면 이끼)
    p.box(x + 4, feet - 27, 10, 3, 4, top, front, "S0", 1.4)                    # 머리
    p.face(x + 7, feet - 24, 4, 1, "B5" if row != 2 else "P3", 1.6)             # 눈 틈
    p.face(x + 8, feet - 15, 3, 3, "B5", 1.7)                                    # 가슴 결정
    arm_y = {2: -30, 3: [-30, -8, -10][min(f, 2)]}.get(row, -16)
    p.box(x - 4, feet + arm_y, 4, 2, 9, top, front, "S0")                        # 왼팔
    p.box(x + 18, feet + arm_y, 4, 2, 9, top, front, "S0")                       # 오른팔
    p.face(x + 2, feet - 3, 5, 3, "S0", 0.9); p.face(x + 11, feet - 3, 5, 3, "S0", 0.9)   # 다리
    if p.sw.get("vine"):                                                          # 거인: 덩굴 (윗면 가장자리에서 앞면으로 조금)
        p.face(x + 2, feet - 18, 1, 6, "T2"); p.face(x + 14, feet - 18, 1, 4, "T2")


def wisp(p, row, f, feet):
    """깜빡불: 공중에 뜬 작은 빛 정령. 몸은 빛 상자, 둘레에 맴도는 1px 빛 알갱이."""
    bob = [0, -1, -2, -1][f % 4]
    hit = row == 4
    cy = feet - 16 + bob
    p.box(13, cy, 6, 2, 4, "S6" if hit else "B5", "S5" if hit else "B4", "B3", 2.0)
    p.face(15, cy + 3, 2, 1, "D0", 2.0)                                           # 눈 틈
    for k, (dx, dy) in enumerate([(-3, 1), (8, -1), (2, -4), (5, 7)]):
        if (k + f) % 2 == 0: p.face(13 + dx, cy + dy, 1, 1, "B4", 2.0)
    if row == 2: p.face(12, cy - 2, 8, 1, "P3", 2.0)
    p.face(14, feet - 1, 4, 1, "D1", 0.5)                                         # 바닥 그림자 점


def cap(p, row, f, feet):
    """포자 버섯 / 포자 어미 미코라: 넓은 갓 상자 + 짧은 줄기, 갓 무늬가 빛난다. 미코라는 갓 아래 뿌리 다리."""
    sq = [[0, 1, 0, 1], [0, 1, 2, 1], [2, 3], [3, 0, 1], [1]][row][f]
    hit = row == 4
    top, front = (HIT["top"], HIT["front"]) if hit else ("B3", "B1")
    w = 16 + (2 if sq == 3 else 0)
    x = 16 - w // 2
    stem_h = 6 - (1 if sq >= 2 else 0)
    if p.sw.get("roots"):                                                         # 뿌리 다리 (번갈아 움직임)
        for k, rx in enumerate([x - 1, x + 4, x + w - 6, x + w - 1]):
            up = 1 if (row == 1 and (k + f) % 2) else 0
            p.face(rx, feet - 5 - up, 2, 5 - up + 0, "E1", 0.9)
    p.box(13, feet - stem_h - 1, 6, 1, stem_h, "S5", "S4", "S3")                # 줄기
    cy = feet - stem_h - 7
    p.box(x, cy, w, 3, 4, top, front, "B0", 1.5)                                  # 갓
    glow = "B5" if (row != 2 and f % 2 == 0) else "P3"                            # 맥박처럼 번갈아 빛나는 무늬
    for k in range(3): p.face(x + 2 + k * 5, cy + 1, 2, 1, glow, 1.8)
    p.face(x + 5, cy + 4, 1, 1, "D0", 1.5); p.face(x + w - 6, cy + 4, 1, 1, "D0", 1.5)   # 눈
    if row == 2: p.face(x, cy - 2, w, 1, "P3", 1.8)


def crayfish(p, row, f, feet):
    """물그림자 가재 / 거대 가재: 낮은 반투명 푸른 갑각 + 앞 집게 둘 + 꼬리."""
    pinch = [[0, 0, 0, 0], [0, 1, 0, 1], [2, 3], [3, 0, 2], [0]][row][f]
    hit = row == 4
    top, front = (HIT["top"], HIT["front"]) if hit else ("B2", "B1")
    x, y = 6, feet - 9
    p.box(x - 4, y + 2, 5, 2, 3, top, front)                                      # 꼬리
    p.box(x, y, 15, 3, 5, top, front, "B0")                                       # 갑각
    p.face(x + 3, y + 1, 9, 1, "B4", 1.4)                                         # 갑각 줄 (윗면 무늬)
    cl = 3 if pinch >= 2 else 0
    p.box(x + 15 + cl, y - 3, 5, 2, 3, top, front, "B0", 1.3)                     # 위 집게
    p.box(x + 15 + cl, y + 4, 5, 2, 3, top, front, "B0", 1.3)                     # 아래 집게
    if pinch in (1, 3): p.face(x + 20 + cl, y + 1, 2, 2, front)                   # 집게 벌림
    p.face(x + 13, y - 2, 1, 1, "B5" if row != 2 else "P3", 1.6); p.face(x + 15, y - 2, 1, 1, "B5" if row != 2 else "P3", 1.6)
    for k in range(3): p.face(x + 2 + k * 4, feet - 1, 2, 1, "B0", 0.8)           # 다리


def deer(p, row, f, feet):
    """뿔사슴 잔향 / 폭포의 사슴왕 셀바: 긴 다리 위 몸 상자, 목·머리, 결정 뿔(직각 가지). 셀바는 살아 있는 나뭇가지 뿔."""
    run = [[0, 0, 0, 0], [0, 2, 0, -2], [0, -1], [0, 3, 1], [0]][row][f]
    hit = row == 4
    top, front = (HIT["top"], HIT["front"]) if hit else ("S4", "S2")
    x = 6 + (3 if row == 3 and f == 1 else 0)
    by = feet - 16
    if row == 2: by += 1                                                          # 예고: 발굽 긁기 (몸을 낮춤)
    p.box(x, by, 15, 3, 5, top, front, "S1")                                      # 몸
    for k, lx in enumerate([x + 1, x + 4, x + 10, x + 13]):                        # 긴 다리
        d = (run if k % 2 == 0 else -run) if row == 1 else 0
        p.face(lx + (d // 2), by + 8, 1, 8 - (1 if row == 2 else 0), "S1", 0.9)
    p.box(x + 13, by - 5, 4, 1, 6, top, front, "S1", 1.2)                         # 목
    p.box(x + 14, by - 8, 7, 2, 3, top, front, "S1", 1.4)                         # 머리
    p.face(x + 19, by - 6, 1, 1, "B5", 1.6)
    ant = "T3" if p.sw.get("branch") else "B5"
    p.face(x + 15, by - 13, 1, 5, ant, 1.8); p.face(x + 15, by - 13, 4, 1, ant, 1.8)    # 뿔 (직각 가지)
    p.face(x + 18, by - 16, 1, 3, ant, 1.8); p.face(x + 13, by - 15, 1, 2, ant, 1.8)
    if p.sw.get("branch"):
        for (bx, byy) in [(x + 13, by - 16), (x + 18, by - 17), (x + 16, by - 14)]: p.face(bx, byy, 1, 1, "B5", 2.0)   # 얽힌 결정
    p.face(x - 1, by + 1, 2, 2, front)                                            # 꼬리


def bat(p, row, f, feet):
    """결정 박쥐: 작은 몸 상자 + 수정 날개 (위·아래로 퍼덕임). 공중."""
    flap = [[0, 1, 2, 1], [0, 2, 0, 2], [1, 1], [2, 0, 1], [1]][row][f]
    hit = row == 4
    cy = feet - 18 + (4 if row == 3 and f == 1 else 0)
    body_t, body_f = (HIT["top"], HIT["front"]) if hit else ("V2", "V1")
    wy = cy + [-3, 0, 2][flap]
    p.box(7, wy, 7, 1, 2 if flap != 1 else 3, "B5", "B4"); p.box(18, wy, 7, 1, 2 if flap != 1 else 3, "B5", "B4")   # 수정 날개
    p.box(13, cy, 6, 2, 4, body_t, body_f, "V0", 1.5)                             # 몸
    p.face(16, cy + 3, 1, 1, "P3" if row == 2 else "B5", 1.7)
    p.face(14, feet - 1, 4, 1, "D1", 0.5)


def flower(p, row, f, feet):
    """시들꽃: 사람 키만한 꽃. 줄기 + 잎 + 꽃송이 상자. 예고 줄에서 활짝, 맞는 줄에서 시든 갈색."""
    hit = row == 4
    bloom = row in (2, 3)
    p.face(15, feet - 20, 2, 20, "T2", 0.9)                                       # 줄기
    p.box(9, feet - 10, 6, 1, 2, "T4", "T3"); p.box(17, feet - 14, 6, 1, 2, "T4", "T3")   # 잎
    if hit or (row == 0 and f == 3):
        p.box(11, feet - 25, 10, 2, 4, "E3", "E1")                                # 시든 꽃
    else:
        w = 14 if bloom else 10
        x = 16 - w // 2
        p.box(x, feet - 27, w, 3, 4, "P3" if bloom else "P2", "P1", "P0", 1.4)  # 꽃송이
        p.face(15, feet - 25, 2, 2, "F3", 1.8)                                    # 꽃술 (씨앗)
    p.face(12, feet - 1, 8, 1, "D1", 0.5)


DRAW = {"wolf": wolf, "golem": golem, "wisp": wisp, "cap": cap, "crayfish": crayfish, "deer": deer, "bat": bat, "flower": flower}


def frame(kind, row, f):
    fn, s, sw = KINDS[kind]
    F = int(round(32 * s))
    cv = Canvas(F, F)
    p = P(cv, s, sw)
    # 32 기준 발밑 30 → 배율을 곱해도 프레임 아래에서 2px 위가 되게: 붓이 곱하는 값 기준으로 feet 를 맞춘다
    DRAW[fn](p, row, f, (F - 2) / s)
    return cv


def monster(kind):
    fn, s, sw = KINDS[kind]
    F = int(round(32 * s))
    rows = [[frame(kind, r, k) for k in range(n)] for r, n in enumerate(ROWS)]
    return sheet(rows, F, F), F
