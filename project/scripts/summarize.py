"""
Mean GC content per sequence, weighted by the number of called bases.

Example tool script for the template's example analysis: replace it with
your own. Runs in the module's pixi `tool` environment.

usage: python summarize.py windows.tsv output.tsv
"""

import argparse
import csv
from collections import defaultdict


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("windows")
    parser.add_argument("output")
    args = parser.parse_args()

    gc, acgt = defaultdict(float), defaultdict(int)
    order = []
    with open(args.windows) as f:
        for row in csv.DictReader(f, delimiter="\t"):
            chrom = row["chrom"]
            if chrom not in acgt:
                order.append(chrom)
                acgt[chrom] = 0
            if row["gc"] != "NA":
                n = int(row["n_acgt"])
                acgt[chrom] += n
                gc[chrom] += float(row["gc"]) * n

    with open(args.output, "w") as out:
        print("chrom\tn_acgt\tgc", file=out)
        for chrom in order:
            mean = f"{gc[chrom] / acgt[chrom]:.4f}" if acgt[chrom] else "NA"
            print(f"{chrom}\t{acgt[chrom]}\t{mean}", file=out)


if __name__ == "__main__":
    main()
