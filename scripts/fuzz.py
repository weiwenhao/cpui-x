#!/usr/bin/env python3
"""Runs a program of tests/fuzz over seeds in several processes and lists the seeds at which it crashes, hangs or prints a
fault: scripts/fuzz.py <program> <seconds> <processes> [NAME=value...]; FUZZ_FONT=a.ttf,b.ttf takes the fonts in turn,
STEP=20000 gives each process so many seeds, for image_fuzz.x, which does thousands a second."""
import collections, os, signal, subprocess, sys, threading, time

program, seconds, processes = sys.argv[1], float(sys.argv[2]), int(sys.argv[3])
settings = dict(a.split("=", 1) for a in sys.argv[4:])
fonts = settings.pop("FUZZ_FONT", "").split(",")
STEP = int(settings.pop("STEP", 100))
end = time.time() + seconds
lock, faults, runs, turn = threading.Lock(), collections.OrderedDict(), 0, 0
TEXTS = {"Deva": "क्षत्रिय र्कि श्री हिन्दी", "Arab": "السَّلامُ عليكم لا ١٢", "Khmer": "ខ្មែរ ស្ត្រី កៀ", "Myanmar": "မြန်မာ င်္ဂ ကြွေ", "colr": "\U000f0000\U000f0100\U000f0200\U000f0301\U000f0400\U000f0600\U000f0700\U000f0a00\U000f0b00\U000f1000"}


def text_of(font):
    for key, text in TEXTS.items():
        if key in font:
            return text
    return "AVATAR fi ffi Ty\u0301pe \u00e9\u0308 a\u0323\u0301 1/2 ->"


def work():
    global turn, runs
    while time.time() < end:
        with lock:
            n = turn
            turn += 1
        font = fonts[n % len(fonts)]
        first = n // len(fonts) * STEP + int(settings.get("FIRST", 0))
        at, to = first, first + STEP
        while at < to and time.time() < end:
            env = dict(os.environ, **settings, FUZZ_FONT=font, FUZZ_FROM=str(at), FUZZ_TO=str(to))
            env.setdefault("FUZZ_TEXT", text_of(font))
            p = subprocess.run([program], env=env, capture_output=True, timeout=120)
            lines = [l for l in p.stdout.decode("utf8", "replace").split("\n") if l]
            seeds = [l for l in lines if l.isdigit()]
            last = int(seeds[-1]) if seeds else at
            said = [(lines[:i], l) for i, l in enumerate(lines) if not l.isdigit()]
            with lock:
                runs += last - at + 1
                for before, line in said:
                    seed = [l for l in before if l.isdigit()][-1:] or [at]
                    faults.setdefault(line[:160], []).append((font, int(seed[0])))
                if p.returncode:
                    what = signal.Signals(-p.returncode).name if p.returncode < 0 else f"exit {p.returncode}"
                    faults.setdefault(what + " " + p.stderr.decode("utf8", "replace")[:200], []).append((font, last))
            at = last + 1 if p.returncode else to


threads = [threading.Thread(target=work) for _ in range(processes)]
[t.start() for t in threads]
[t.join() for t in threads]
print(f"{runs} seeds, {sum(map(len, faults.values()))} faults")
for what, where in faults.items():
    print(f"{len(where):5} {what}")
    for font, seed in where[:12]:
        print("       ", os.path.basename(font), seed)
sys.exit(1 if faults else 0)
