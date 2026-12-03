options(repos = c(CRAN = "https://packagemanager.posit.co/cran/__linux__/noble/latest"))

cran_pkgs <- c(
  "BiocManager",
  "data.table",
  "dplyr",
  "foreach",
  "gridExtra",
  "gplots",
  "Hmisc",
  "plotrix",
  "png",
  "RColorBrewer",
  "tidyverse",
  "viridis"
)
install.packages(cran_pkgs)
missing <- cran_pkgs[!cran_pkgs %in% installed.packages()[, "Package"]]
if (length(missing) > 0) stop("Failed to install CRAN packages: ", paste(missing, collapse = ", "))

bioc_pkgs <- c("GenVisR", "GenomicRanges", "tximport", "biomaRt", "GenomeInfoDb",
               "GenomicAlignments", "Rsamtools", "DESeq2", "edgeR")
BiocManager::install(bioc_pkgs)
missing <- bioc_pkgs[!bioc_pkgs %in% installed.packages()[, "Package"]]
if (length(missing) > 0) stop("Failed to install Bioconductor packages: ", paste(missing, collapse = ", "))

# fishplot is not on CRAN; install from local tarball (already downloaded)
install.packages("/tmp/fishplot_0.4.tar.gz", repos = NULL, type = "source")
if (!"fishplot" %in% installed.packages()[, "Package"]) stop("Failed to install fishplot")
