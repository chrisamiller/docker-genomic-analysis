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
import openpyxl
import sklearn
import seaborn
print('all imports OK')
"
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

### R installs inside the container
CRAN and Bioconductor point at Posit Package Manager, so new installs should arrive as
prebuilt binaries:
```
Rscript -e "install.packages('praise', lib=tempdir()); library(praise, lib.loc=tempdir()); praise()"
```
The install log should say `binary` and not try to compile.

The build toolchain is kept, so a package with compiled code should also build from source:
```
Rscript -e "install.packages('Rcpp', lib=tempdir(), type='source', repos='https://cloud.r-project.org'); library(Rcpp, lib.loc=tempdir()); evalCpp('1+1')"
```

---

## 6. General CLI utilities

Quick smoke-tests for tools that are non-trivial to have installed:

| Tool | Command |
|------|---------|
| jq | `echo '{"a":1}' \| jq .a` → should print `1` |
| csvkit | `csvstat --version` |
| awk | `echo 'hello' \| awk '{print $1}'` |
| qpdf | `qpdf --version` |
| pdftk (stub) | `pdftk` → prints qpdf equivalents for `cat`/`burst` |
| no java | `which java` → prints nothing (pdftk's JRE is gone) |
| tmux | `tmux -V` |
| emacs | `emacs --version` (should report the no-X build: `emacs-nox`) |
| rsync | `rsync --version` |
| wget | `wget --version` |
| curl | `curl --version` |
| git | `git --version` |
| python3 | `python3 --version` |
| python (symlink) | `python --version` |

---

## 7. Claude Code

These apply to the `-claude` image only. In the image without Claude (`--target base`), `which claude` should print nothing.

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
- UCSC binaries use a different download path; confirm they run on arm64.

---

## Pass criteria

- Every command exits 0 (or prints a usage message to stderr with a non-error exit on tools that require input files).
- No `error while loading shared libraries` output from any binary.
- All R `library()` calls complete without `Error` or `Warning: package … was built under R version`.
- All Python imports complete without `ImportError` or `ModuleNotFoundError`.
