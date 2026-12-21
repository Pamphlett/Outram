"""Summarise the per-frame errors printed by Outram's global_localization node.

Success follows the paper (Sec. IV) and the node itself: e_trans < 5 m and e_rot < 10 deg.
ATE / ARE are averaged over the successful frames only, as in Table II.
"""
import argparse
import re
import statistics

ANSI = re.compile(r"\x1b\[[0-9;]*m")
TRANS = re.compile(r"Outram Translation Error = ([-+0-9.eE naif]+) meter")
ROT = re.compile(r"Rotational\s+Error = ([-+0-9.eE naif]+) deg")
FRAME = re.compile(r"^\[\s*([0-9.]+)\] \*+\s+Current frame index")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log")
    parser.add_argument("--pass-rate", type=float, default=90.0)
    parser.add_argument("--wall", type=float, default=0.0)
    args = parser.parse_args()

    trans, rots, stamps = [], [], []
    with open(args.log, encoding="utf-8", errors="replace") as handle:
        for line in handle:
            line = ANSI.sub("", line)
            match = FRAME.search(line)
            if match:
                stamps.append(float(match.group(1)))
            match = TRANS.search(line)
            if match:
                trans.append(float(match.group(1)))
            match = ROT.search(line)
            if match:
                rots.append(float(match.group(1)))

    frames = min(len(trans), len(rots))
    if frames == 0:
        print("[demo] no frames evaluated")
        print("[demo] RESULT: FAIL (0 frames)")
        raise SystemExit(1)
    ok = [(t, r) for t, r in zip(trans[:frames], rots[:frames]) if t < 5.0 and r < 10.0]
    rate = 100.0 * len(ok) / frames
    ate = statistics.mean(t for t, _ in ok) if ok else float("nan")
    are = statistics.mean(r for _, r in ok) if ok else float("nan")
    print(f"[demo] frames evaluated: {frames}")
    print(f"[demo] successful (e_t < 5 m, e_r < 10 deg): {len(ok)} = {rate:.2f} %"
          " (paper Table II, MCD NTU 13: 95.42 %)")
    print(f"[demo] ATE over successes: {ate:.3f} m, ARE over successes: {are:.3f} deg"
          " (paper Table II, average over all sequences: 0.40 m, 1.83 deg)")
    if len(stamps) > 1:
        steps = [b - a for a, b in zip(stamps, stamps[1:])]
        print(f"[demo] per-frame time (between frame headers): mean {1000.0 * statistics.mean(steps):.1f} ms,"
              f" median {1000.0 * statistics.median(steps):.1f} ms"
              " (paper Table II: 306.8 ms on an i9-13900; includes a 10 Hz loop_rate sleep)")
    if args.wall > 0:
        print(f"[demo] wall time: {args.wall:.1f} s, {1000.0 * args.wall / frames:.1f} ms/frame"
              " including map loading and descriptor building (paper: 306.8 ms on an i9-13900)")
    verdict = "PASS" if rate >= args.pass_rate else "FAIL"
    print(f"[demo] RESULT: {verdict} (success rate {rate:.2f} % vs threshold {args.pass_rate:.0f} %)")
    raise SystemExit(0 if verdict == "PASS" else 1)


if __name__ == "__main__":
    main()
