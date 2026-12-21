"""Copy stdin to stdout, prefixing each line with seconds since start (for per-frame timing)."""
import sys
import time


def main():
    start = time.monotonic()
    for line in sys.stdin:
        sys.stdout.write(f"[{time.monotonic() - start:10.3f}] {line}")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
