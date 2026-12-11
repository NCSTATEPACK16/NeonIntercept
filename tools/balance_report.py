#!/usr/bin/env python3
"""Summarise the G8 gauntlet telemetry (build/telemetry/gauntlet.csv) as Markdown tables.

Usage: python3 tools/balance_report.py [csv]   (default build/telemetry/gauntlet.csv)
Prints per-skill outcomes against the DESIGN §17 targets, mean cities lost per wave (the spike
check: no wave may cost the Veteran more than 3 cities on average) and the most-drafted cards.
"""
import csv
import statistics
import sys
from collections import Counter

RUN_WAVES = 15
SKILLS = ["novice", "veteran", "ace"]
SPIKE_LINE = 3.0


def load(path):
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "build/telemetry/gauntlet.csv"
    rows = load(path)
    by_skill = {s: [r for r in rows if r["skill"] == s] for s in SKILLS}
    n = max(len(v) for v in by_skill.values())
    print(f"_{n} seeds per skill, source `{path}`._\n")
    print("| Bot | Median wave | Mean wave | Wins | Median score | Accuracy | Shots / run |")
    print("|---|---|---|---|---|---|---|")
    for s in SKILLS:
        rs = by_skill[s]
        if not rs:
            continue
        waves = [int(r["wave_reached"]) for r in rs]
        # A run that ends in GAME_OVER at wave w "reached" w; a win counts as 16 for the median so
        # that winners sort above anyone who died at W15.
        ranked = [RUN_WAVES + 1 if r["victory"] == "true" else int(r["wave_reached"]) for r in rs]
        wins = sum(1 for r in rs if r["victory"] == "true")
        med = statistics.median(ranked)
        med_txt = "win" if med > RUN_WAVES else f"{med:g}"
        print(f"| {s.capitalize()} | {med_txt} | {statistics.mean(waves):.1f} | {wins}/{len(rs)} "
              f"({100 * wins / len(rs):.0f} %) | {statistics.median(int(r['score']) for r in rs):,.0f} | "
              f"{statistics.mean(float(r['accuracy']) for r in rs):.2f} | "
              f"{statistics.mean(int(r['shots']) for r in rs):.0f} |")
    print("\n§17 targets: Novice median game over W4–7 · Veteran median W10–13, wins 10–30 % · "
          "Ace wins 60–85 %.\n")
    print("Cities lost per wave (mean over the runs that fought that wave):\n")
    print("| Wave | " + " | ".join(str(w) for w in range(1, RUN_WAVES + 1)) + " |")
    print("|---|" + "---|" * RUN_WAVES)
    spikes = []
    for s in SKILLS:
        sums = [0.0] * RUN_WAVES
        counts = [0] * RUN_WAVES
        for r in by_skill[s]:
            for i, v in enumerate(r["cities_lost_per_wave"].split()):
                if i < RUN_WAVES:
                    sums[i] += int(v)
                    counts[i] += 1
        cells = []
        for i in range(RUN_WAVES):
            if counts[i] == 0:
                cells.append("–")
                continue
            m = sums[i] / counts[i]
            if s == "veteran" and m > SPIKE_LINE:
                spikes.append(i + 1)
            cells.append(f"**{m:.1f}**" if m > SPIKE_LINE else f"{m:.1f}")
        print(f"| {s.capitalize()} | " + " | ".join(cells) + " |")
    print(f"\nSpike check (Veteran > {SPIKE_LINE:g} cities in one wave): "
          + ("none" if not spikes else "W" + ", W".join(str(w) for w in spikes)))
    if rows and "upgrades" in rows[0]:
        print("\nMost-drafted cards:\n")
        for s in SKILLS:
            c = Counter()
            for r in by_skill[s]:
                c.update(r["upgrades"].split())
            top = ", ".join(f"{k} {v}" for k, v in c.most_common(5))
            print(f"- {s.capitalize()}: {top}")


if __name__ == "__main__":
    main()
