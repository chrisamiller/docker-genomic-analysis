# Docker Image Testing Plan — chrisamiller/genomic-analysis

Run all commands inside the container with:
```
docker run --rm --platform linux/amd64 chrisamiller/genomic-analysis:0.5 <cmd>
```
For multi-line R sessions use `docker run --rm --platform linux/amd64 chrisamiller/genomic-analysis:0.5 Rscript -e '<code>'`.

---

## 1. Bioinformatics binaries

These are all copied from other images or downloaded as static binaries and are the most likely to have shared-library issues.

| Tool | Command |
|------|---------|
| samtools | `samtools view -h` |
| bcftools | `bcftools --version` |
| bam-readcount | `bam-readcount 2>&1 \| head -5` |
| bedtools | `bedtools --version` |
| vcftools | `vcftools --version` |
| fastqc | `fastqc --version` |
| tabix | `tabix --version` |

### UCSC utilities
Each should print a usage/version line without error:
```
bedGraphToBigWig
bedToBigBed
bigBedToBed
bigWigAverageOverBed
bigWigToBedGraph
wigToBigWig
```

---

## 2. Python packages

Test that each package imports cleanly. Run as a single block to catch all failures at once:

```
python3 -c "
import pyfaidx
import pybedtools
import cyvcf2
import pysam
import numpy
import intervaltree_bio
import multiqc
import openpyxl
import pyensembl
import sklearn
import seaborn
print('all imports OK')
"
```

Also verify the `multiqc` CLI entry point works:
```
multiqc --version
```

Note: `svviz` is amd64-only; test it on the amd64 platform:
```
python3 -c "import svviz; print('svviz OK')"
```

---

## 3. R — CRAN packages

Start R and load every CRAN package installed via rpackages.R and verify no errors:

```
Rscript -e "
pkgs <- c(
  'BiocManager', 'data.table', 'dplyr', 'foreach',
  'gridExtra', 'gplots', 'Hmisc', 'plotrix', 'png',
  'RColorBrewer', 'tidyverse', 'viridis'
)
for (p in pkgs) {
  message('Loading ', p)
  library(p, character.only = TRUE)
}
message('All CRAN packages OK')
"
```

---

## 4. R — Bioconductor packages

```
Rscript -e "
pkgs <- c(
  'GenVisR', 'GenomicRanges', 'tximport', 'biomaRt',
  'GenomeInfoDb', 'GenomicAlignments', 'Rsamtools',
  'DESeq2', 'edgeR'
)
for (p in pkgs) {
  message('Loading ', p)
  library(p, character.only = TRUE)
}
message('All Bioconductor packages OK')
"
```

---

## 5. R — fishplot

```
Rscript -e "library(fishplot); message('fishplot OK')"
```

---

## 6. General CLI utilities

Quick smoke-tests for tools that are non-trivial to have installed:

| Tool | Command |
|------|---------|
| jq | `echo '{"a":1}' \| jq .a` → should print `1` |
| csvkit | `csvstat --version` |
| awk | `echo 'hello' \| awk '{print $1}'` |
| pdftk | `pdftk --version` |
| tmux | `tmux -V` |
| emacs | `emacs --version` |
| rsync | `rsync --version` |
| wget | `wget --version` |
| curl | `curl --version` |
| git | `git --version` |
| python3 | `python3 --version` |
| python (symlink) | `python --version` |

---

## 7. Claude Code

Confirm the binary runs, and that it works as a non-root user with no access to `/root` (as on the cluster):
```
claude --version
docker run --rm -u 1000:1000 -e HOME=/tmp chrisamiller/genomic-analysis:0.5 claude --version
```
Also confirm the auto-updater is disabled:
```
docker run --rm chrisamiller/genomic-analysis:0.5 bash -c 'echo $DISABLE_AUTOUPDATER'   # should print 1
```
Check how much the Claude Code layer adds to the image with `docker history chrisamiller/genomic-analysis:0.5`.

---

## 8. Platform parity (arm64)

Re-run sections 1–5 and 7 with `--platform linux/arm64` to confirm the multi-arch build is consistent. Key differences to watch:
- `svviz` is **not** installed on arm64 — import test should be skipped.
- UCSC binaries use a different download path; confirm they run on arm64.

---

## Pass criteria

- Every command exits 0 (or prints a usage message to stderr with a non-error exit on tools that require input files).
- No `error while loading shared libraries` output from any binary.
- All R `library()` calls complete without `Error` or `Warning: package … was built under R version`.
- All Python imports complete without `ImportError` or `ModuleNotFoundError`.
