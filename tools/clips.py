# The two AI clips on the landing page, cut from the real Mac screenshots in screenshots/.
#   uv run --with pillow python tools/clips.py
# Nothing is redrawn: the prompt is uncovered left to right, then the next screenshot takes over, as in the app.
# The wait for the model is cut to about a second.
from pathlib import Path
from PIL import Image

SHOTS = Path(__file__).resolve().parent.parent / "screenshots"
shot = lambda name: Image.open(SHOTS / f"{name}.png").convert("RGBA")


def cover(image, box):
    """Paints over `box` with the colour at its left edge."""
    out = image.copy()
    out.paste(image.getpixel((box[0], box[1])), box)
    return out


def save(name, frames):
    images, times = zip(*frames)
    images[0].save(SHOTS / f"{name}.webp", save_all=True, append_images=images[1:], duration=list(times), loop=0, lossless=True, quality=90, method=4)
    print(name, len(images), "frames", sum(times) / 1000, "s", (SHOTS / f"{name}.webp").stat().st_size // 1024, "KB")


# Command K: the prompt is typed, then the function is in the file.
asked, done = shot("mac-cmdk"), shot("mac-cmdk-done")
LEFT, TOP, RIGHT, BOTTOM = 117, 71, 490, 92
caret = asked.crop((486, TOP, 490, BOTTOM))
frames = [(cover(asked, (LEFT, TOP, RIGHT, BOTTOM)), 700)]
for x in range(LEFT + 8, RIGHT - 4, 8):
    frame = cover(asked, (x, TOP, RIGHT, BOTTOM))
    frame.paste(caret, (x, TOP))
    frames.append((frame, 50))
save("mac-cmdk", frames + [(asked, 1100), (done, 3200)])

# The sidebar: the question, the answer, and the code written into the file.
end = shot("mac-ai")
empty_file = cover(cover(end, (16, 60, 376, 170)), (228, 612, 372, 632))
no_answer = cover(empty_file, (384, 112, 716, 244))
no_question = cover(no_answer, (388, 56, 716, 112))
save("mac-ai", [(no_question, 900), (no_answer, 1200), (empty_file, 900), (end, 3600)])
