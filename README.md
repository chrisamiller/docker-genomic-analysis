# genomic-analysis docker
A fat docker image for ad-hoc genomic analyses - combines a lot of the tools that are handy for exploring data
  
R 4.11 and some basic packages are installed. For convenience, it can be useful to set up a specific folder in which to keep your own library installs for testing. This will keep them persistent across sessions. Add something like this to your .Rprofile:
 
    devlib <- paste('/home/USERNAME/lib/R',paste(R.version$major,R.version$minor,sep="."),sep="")
    if (!file.exists(devlib))
      dir.create(devlib)
    x <- .libPaths()
    .libPaths(c(devlib,x))
    rm(x,devlib)
    
This is great for quickly prototyping and exploring data, but don't forget that if you're sharing code with others, you'll need to create a new container with the proper libraries installed so they can also use it!

### Building
One Dockerfile builds two images: the last stage adds Claude Code on top of the `base` stage,
so the two share every other layer.

    docker build --target base -t genomic-analysis:X .      # without Claude Code
    docker build -t genomic-analysis:X-claude .             # with Claude Code

Add `--platform linux/amd64,linux/arm64` (with a multi-platform builder) for multi-arch images.

### Partial list of tools:
 - Bedtools
 - Samtools
 - BCFtools
 - VCFtools
 - qpdf (`pdftk` prints qpdf equivalents for `cat` and `burst`)
 - tabix
 - bam-readcount
 - GATK (and picard tools)
 - Claude Code, in the `-claude` tags only (sign in with `claude` or set `ANTHROPIC_API_KEY`; config lives in `$HOME/.claude`)
 - Google cloud SDK
 - R 4.11 and packages including:
   - BioCManager
   - data.table
   - dplyr
   - foreach
   - fishplot
   - gridExtra
   - Hmisc
   - plotrix
   - png
   - RColorBrewer
   - tidyverse
   - wesanderson
   - viridis
   - GenVisR
   - GenomicRanges
   - tximport
   - biomaRt
 - Python 3 and packages including:
   - numpy
   - scipy
   - pyfaidx
   - pybedtools
   - cyvcf2
   - pandas
   - pysam
   - seaborn
   - openpyxl
   - cruzdb
   - intervaltree_bio
   - scikit-learn
   - vatools
 