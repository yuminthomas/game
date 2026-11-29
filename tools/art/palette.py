"""공통 팔레트 51색 (46색 + 4단계 확장 5색) (docs/ART_STYLE.md). 모든 생성 그래픽은 이 색만 쓴다.
램프는 어두움 → 밝음 순서이고, 어두운 쪽은 파랑·보라, 밝은 쪽은 노랑으로 색상이 치우쳐 있다."""

RAMPS = {
    "O": ["#18121f", "#2a1f33"],
    "S": ["#3b3a52", "#5d5f78", "#8a8fa3", "#b9bcc6", "#e6e3dc", "#fbf6e9"],
    "G": ["#173a3c", "#1f5246", "#2c6a48", "#3f8746", "#64a443", "#97c44e", "#cfe07a"],
    "T": ["#163243", "#1f4d57", "#2d6e6a", "#4a917a"],
    "E": ["#33232c", "#553634", "#7b4f3c", "#a2704b", "#c79a66", "#ecd09a"],
    "R": ["#4a2734", "#7c3b3a", "#ab5a42", "#d3864f"],
    "W": ["#142a47", "#1c4f73", "#2a7e9a", "#58b9bd", "#b8ece0"],
    "N": ["#1d1f42", "#2d3570", "#4552a0"],
    "C": ["#7fd8e8", "#c8f6ff"],
    "L": ["#e0663a", "#ffa33f", "#ffd96a"],
    "P": ["#b8446a", "#ee8aa5"],
    "V": ["#6b4a8c", "#a37ad0"],
    # 4단계 확장: 나무·덤불의 보라빛 그림자, 슬레이트 지붕 (docs/ART_STYLE.md 7장)
    "K": ["#2b2140", "#432f57"],
    "B": ["#323b54", "#4d5b78", "#7387a3"],
}


def hex_rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# 이름 → (r, g, b)
COLORS = {}
for k, ramp in RAMPS.items():
    for i, h in enumerate(ramp):
        COLORS[f"{k}{i}"] = hex_rgb(h)
ALL = set(COLORS.values())
OUTLINE = COLORS["O0"]

# 섞어 쓰는 램프 (어두움 → 밝음). 그림자는 청록·남색, 빛은 노랑 쪽.
MIX = {
    "leaf": ["G0", "G1", "G2", "G3", "G4", "G5", "G6"],
    "leaf_yellow": ["G1", "G2", "G3", "G4", "G5", "G6", "L2"],
    "leaf_teal": ["T0", "T1", "G1", "T2", "G2", "T3", "G4"],
    "leaf_dark": ["G0", "T0", "G1", "T1", "G2", "G3", "G4"],
    "conifer": ["T0", "T1", "T2", "G2", "T3", "G4"],
    "conifer_yellow": ["G0", "T1", "G2", "G3", "G4", "G5"],
    "conifer_dark": ["O1", "T0", "T1", "T2", "T3", "G3"],
    "bark": ["E0", "E1", "E2", "E3", "E4"],
    "wood": ["E1", "E2", "E3", "E4", "E5"],
    "stone": ["S0", "S1", "S2", "S3", "S4"],
    "silver": ["S0", "S1", "S2", "S3", "S4", "S5"],
    "roof": ["R0", "R1", "R2", "R3", "L1"],
    "wall": ["S1", "S2", "E4", "S4", "E5"],
    "dirt": ["E1", "E2", "E3", "E4", "E5"],
    "water": ["W0", "W1", "W2", "W3", "W4"],
    "cape": ["O1", "N0", "N1", "N2", "S2"],
    "slime": ["G1", "G3", "G5", "G6", "C1"],
    "rabbit": ["E1", "E2", "R2", "E4", "E5"],
    "thorn": ["G0", "G1", "G2", "G3"],
    "moss": ["G1", "G2", "G3", "G4"],
    "cloth_pink": ["V0", "P0", "P1", "S5"],
    "cloth_blue": ["N0", "N1", "N2", "C0"],
    "cloth_white": ["S2", "S3", "S4", "S5"],
    "gold": ["E2", "E3", "L1", "L2", "S5"],
    "fire": ["L0", "L1", "L2", "S5"],
    "crystal": ["W2", "W3", "C0", "C1", "S5"],
    # 4단계: 나무 잎 램프 (그림자 보라·남색 → 빛 노랑)
    "oak_green": ["K0", "K1", "T1", "G2", "G3", "G4", "G5"],
    "oak_lime": ["K0", "T1", "G2", "G3", "G4", "G5", "G6"],
    "oak_teal": ["K0", "N0", "T1", "T2", "T3", "G4", "G5"],
    "oak_autumn": ["K0", "K1", "R1", "R2", "L0", "L1", "L2"],
    "pine": ["K0", "T0", "T1", "T2", "T3", "G4"],
    "pine_dark": ["O1", "K0", "T0", "T1", "T2", "T3"],
    "bark2": ["K0", "E0", "E1", "E2", "E3", "E4"],
    "bark_grey": ["K0", "S0", "S1", "S2", "S3"],
    "bush_green": ["K0", "T0", "G1", "G2", "G3", "G4", "G5"],
    "bush_lime": ["T0", "G1", "G2", "G4", "G5", "G6"],
    "bush_teal": ["K0", "N0", "T1", "T2", "T3", "G4"],
    "slate": ["O1", "B0", "B1", "B2", "S3"],
    "tile_red": ["K0", "R0", "R1", "R2", "R3", "L1"],
    "tile_brown": ["E0", "E1", "E2", "E3", "E4"],
    "thatch": ["E1", "E2", "E3", "E4", "E5", "L2"],
    "shingle_green": ["K0", "T0", "T1", "T2", "G3"],
    "plaster": ["S1", "S2", "S3", "E5", "S4", "S5"],
    "stone_wall": ["B0", "S0", "S1", "S2", "S3", "S4"],
    "brick": ["R0", "R1", "R2", "R3", "E4"],
    "timber": ["O1", "E0", "E1", "E2"],
}


def ramp(name):
    return [COLORS[c] for c in MIX[name]]
