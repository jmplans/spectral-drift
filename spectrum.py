"""Stream 48 logarithmic FFT bands from the default playback monitor."""
import array
import cmath
import math
import signal
import subprocess
import sys

RATE = 48000
SIZE = 4096
HOP = 1600
BITS = SIZE.bit_length() - 1
WINDOW = [0.5 - 0.5 * math.cos(math.tau * i / (SIZE - 1)) for i in range(SIZE)]
REVERSED = [int(f"{i:0{BITS}b}"[::-1], 2) for i in range(SIZE)]
TWIDDLES = [cmath.exp(-1j * math.tau * i / SIZE) for i in range(SIZE // 2)]
EDGES = [round(40 * (16000 / 40) ** (i / 48) * SIZE / RATE) for i in range(49)]


def bands(samples):
    values = [samples[i] * WINDOW[i] for i in REVERSED]
    width = 2
    while width <= SIZE:
        half = width // 2
        step = SIZE // width
        for start in range(0, SIZE, width):
            for offset in range(half):
                left = start + offset
                right = left + half
                rotated = values[right] * TWIDDLES[offset * step]
                values[right] = values[left] - rotated
                values[left] += rotated
        width *= 2

    levels = []
    for low, high in zip(EDGES, EDGES[1:]):
        amplitude = max(map(abs, values[low:max(low + 1, high)])) / (8192 * SIZE)
        level = (20 * math.log10(max(amplitude, 1e-9)) + 58) / 54
        levels.append(max(0, min(1, level)))
    return levels


def stop(_signum, _frame):
    raise SystemExit(0)


def main():
    signal.signal(signal.SIGTERM, stop)
    sink = subprocess.check_output(
        ["pactl", "get-default-sink"], text=True, timeout=3
    ).strip()
    if not sink:
        raise RuntimeError("No default audio output")
    command = [
        "parec", "--raw", "--format=s16le", f"--rate={RATE}", "--channels=1",
        "--latency-msec=45", f"--device={sink}.monitor",
    ]
    capture = subprocess.Popen(command, stdout=subprocess.PIPE)
    try:
        history = array.array("h", [0]) * SIZE
        smoothed = [0] * 48
        while True:
            chunk = capture.stdout.read(2 * HOP)
            if len(chunk) != 2 * HOP:
                raise RuntimeError("Audio monitor disconnected")
            samples = array.array("h", chunk)
            if sys.byteorder != "little":
                samples.byteswap()
            history = history[HOP:] + samples
            smoothed = [
                max(level, previous * 0.76)
                for level, previous in zip(bands(history), smoothed)
            ]
            print(" ".join(f"{value:.3f}" for value in smoothed), flush=True)
    finally:
        capture.terminate()
        try:
            capture.wait(timeout=1)
        except subprocess.TimeoutExpired:
            capture.kill()
            capture.wait()
        capture.stdout.close()


if __name__ == "__main__":
    main()
