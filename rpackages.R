# Repos (P3M binaries for CRAN and Bioconductor) are set in /etc/R/Rprofile.site,
# which the Dockerfile installs before running this script.
# Packages install one at a time (Ncpus = 1): parallel installs silently dropped some
# dependencies, and binaries are fast to install anyway.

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
install.packages(cran_pkgs, Ncpus = 1)

bioc_pkgs <- c("GenVisR", "GenomicRanges", "tximport", "biomaRt", "GenomeInfoDb",
               "GenomicAlignments", "Rsamtools", "DESeq2", "edgeR")
BiocManager::install(bioc_pkgs, Ncpus = 1, update = FALSE, ask = FALSE)

# fishplot is not on CRAN; install from local tarball (already downloaded)
install.packages("/tmp/fishplot_0.4.tar.gz", repos = NULL, type = "source")

# fail the build unless every package, and everything it depends on, actually loads.
# checking installed.packages() for the top-level names alone misses broken dependencies
all_pkgs <- c(cran_pkgs, bioc_pkgs, "fishplot")
deps <- tools::package_dependencies(all_pkgs, db = installed.packages(), recursive = TRUE,
                                    which = c("Depends", "Imports", "LinkingTo"))
to_check <- setdiff(unique(c(all_pkgs, unlist(deps))), rownames(installed.packages(priority = "base")))
loads <- vapply(to_check, function(p) suppressMessages(requireNamespace(p, quietly = TRUE)), logical(1))
if (!all(loads)) stop("These R packages failed to install or load: ", paste(to_check[!loads], collapse = ", "))
cat("All", length(to_check), "R packages load\n")
