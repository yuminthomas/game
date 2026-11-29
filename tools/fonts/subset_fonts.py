"""글꼴 서브셋: python3 tools/fonts/subset_fonts.py
원본 Galmuri(tools/fonts/src, 약 10MB)에서 게임에 필요한 글자만 남겨 assets/fonts 로 저장한다 (웹 로딩 용량 절감).
남기는 글자: ASCII, 한글 자모, KS X 1001 완성형 한글 2,350자, 그리고 data·scripts·autoload 의 모든 문자열에 나오는 글자.
이름 입력처럼 그 밖의 드문 글자는 표시되지 않을 수 있다 (docs/PROGRESS.md)."""
import glob
import os

from fontTools import subset

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
chars = set(chr(c) for c in range(0x20, 0x7F))
chars |= set(chr(c) for c in range(0x3131, 0x3164))          # 한글 호환 자모
for hi in range(0xB0, 0xC9):                                   # KS X 1001 한글 2,350자
    for lo in range(0xA1, 0xFF):
        try:
            chars.add(bytes([hi, lo]).decode("euc-kr"))
        except UnicodeDecodeError:
            pass
chars |= set("←↑↓→◎☀☾◐✕×◆★●○▼▲·…「」『』~%+-/:;!?()[]{}<>“”‘’")
for pat in ["data/*.json", "scripts/**/*.gd", "autoload/*.gd", "tools/*.gd"]:
    for f in glob.glob(os.path.join(ROOT, pat), recursive=True):
        chars |= set(open(f, encoding="utf-8").read())
chars = {c for c in chars if c.isprintable() or c == " "}
text = "".join(sorted(chars))
for name in ["Galmuri11", "Galmuri9"]:
    src = os.path.join(ROOT, "tools", "fonts", "src", name + ".ttf")
    dst = os.path.join(ROOT, "assets", "fonts", name + ".ttf")
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.notdef_outline = True
    font = subset.load_font(src, opts)
    sub = subset.Subsetter(opts)
    sub.populate(text=text)
    sub.subset(font)
    subset.save_font(font, dst, opts)
    print(name, os.path.getsize(src) // 1024, "KB →", os.path.getsize(dst) // 1024, "KB", len(chars), "글자")
