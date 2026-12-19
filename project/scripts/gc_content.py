"""
GC content in fixed-size windows along each sequence of a FASTA file.

Example tool script for the template's example analysis: replace it with
your own. Runs in the module's pixi `tool` environment.

usage: python gc_content.py --window-size N input.fa output.tsv
"""

import argparse
import gzip


def read_fasta(path):
    opener = gzip.open if path.endswith(".gz") else open
    name, chunks = None, []
    with opener(path, "rt") as f:
        for line in f:
            line = line.strip()
            if line.startswith(">"):
                if name is not None:
                    yield name, "".join(chunks)
                name, chunks = line[1:].split()[0], []
            elif line:
                chunks.append(line.upper())
    if name is not None:
        yield name, "".join(chunks)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--window-size", type=int, required=True)
    parser.add_argument("fasta")
    parser.add_argument("output")
    args = parser.parse_args()

    with open(args.output, "w") as out:
        print("chrom\tstart\tend\tn_acgt\tgc", file=out)
        for name, seq in read_fasta(args.fasta):
            for start in range(0, len(seq), args.window_size):
                window = seq[start:start + args.window_size]
                gc = window.count("G") + window.count("C")
                acgt = gc + window.count("A") + window.count("T")
                frac = f"{gc / acgt:.4f}" if acgt else "NA"
                print(f"{name}\t{start}\t{start + len(window)}\t{acgt}\t{frac}",
                      file=out)


if __name__ == "__main__":
    main()
