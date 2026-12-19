# Example data

`example.fa`: two random sequences (6 kb at 38% GC, 4 kb at 52% GC) for the
example analysis in `analyses.yml`. Small example data belongs here, so that
CI can run the whole workflow. Real data does not: refer to it by path in
analyses.yml, or download it in a target that checks its sha256 (see the
docs page on reproducibility).
