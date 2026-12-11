# Two images from one file, as build stages:
#   docker build --target base .   -> genomic-analysis without Claude Code
#   docker build .                 -> genomic-analysis with Claude Code (the last stage)
FROM rocker/r-ubuntu:24.04 AS base
LABEL Image for basic ad-hoc bioinformatic analyses - c.a.miller@wustl.edu

#install a bunch of utilities, plus a compiler toolchain and -dev headers that stay in
#the image so R (and python) packages can be built from source inside the container
#note: bsdmainutils installed for 'column' cmd - moves to bsdmainutils in 21.04
RUN echo 'Acquire::Retries "5";' > /etc/apt/apt.conf.d/80-retries && \
    echo 'APT::Sandbox::User "root";' > /etc/apt/apt.conf.d/99-no-sandbox && \
    sed -i 's/^Components: main$/Components: main universe/' /etc/apt/sources.list.d/ubuntu.sources && \
    rm -f /etc/apt/sources.list.d/cran.list && \
    apt-get update -y && \
    apt-get install -y --no-install-recommends \
    ack-grep \
    build-essential \
    bzip2 \
    curl \
    csvkit \
    bsdmainutils \
    dbus \
    emacs-nox \
    emacs-goodies-el \
    file \
    gfortran \
    gawk \
    git \
    grep \
    jq \
    less \
    libatlas3-base \
    libblas-dev \
    libbz2-dev \
    libcurl4-gnutls-dev \
    libfontconfig1-dev \
    libfreetype6-dev \
    libfribidi-dev \
    libharfbuzz-dev \
    libhts-dev \
    libjpeg-dev \
    liblapack-dev \
    liblzma-dev \
    libnss-sss \
    libpng-dev \
    libssl-dev \
    libtiff-dev \
    libuv1-dev \
    libwebp-dev \
    libxml2-dev \
    lsof \
    nano \
    openssh-client \
    perl \
    pkg-config \
    python3-pip \
    qpdf \
    tabix \
    tmux \
    tree \
    rsync \
    unzip \
    wget \
    zip \
    zlib1g-dev && \
    cd /tmp && \
    curl -L -O https://github.com/vcftools/vcftools/releases/download/v0.1.17/vcftools-0.1.17.tar.gz && \
    tar zxf vcftools-0.1.17.tar.gz && \
    cd vcftools-0.1.17 && \
    ./configure --prefix=/usr/local && \
    make -j$(nproc) && \
    make install && \
    cd / && rm -rf /tmp/vcftools-0.1.17* && \
    apt-get autoclean -y && \
    rm -rf /var/lib/apt/lists/* && \
    apt-get clean

# install ESS (Emacs Speaks Statistics) system-wide from GitHub
RUN cd /tmp && \
    wget https://github.com/emacs-ess/ESS/archive/refs/tags/v18.10.2.tar.gz -O ess.tar.gz && \
    tar xzf ess.tar.gz && \
    mkdir -p /usr/share/emacs/site-lisp/ess /etc/emacs/site-start.d && \
    cp -r ESS-18.10.2/lisp/* /usr/share/emacs/site-lisp/ess/ && \
    cp -r ESS-18.10.2/etc /usr/share/emacs/site-lisp/ess/etc && \
    printf '(add-to-list '"'"'load-path "/usr/share/emacs/site-lisp/ess/")\n(require '"'"'ess-site)\n' \
        > /etc/emacs/site-start.d/50ess-site-start.el && \
    rm -rf /tmp/ess.tar.gz /tmp/ESS-18.10.2

# R packages come as prebuilt binaries from Posit Package Manager (P3M), for both amd64
# and arm64, which is much faster than compiling. The P3M settings go in the site-wide
# Rprofile, so install.packages()/BiocManager::install() inside the container also get
# binaries when they exist, and fall back to compiling from source (toolchain is in layer 1).
# fishplot is not on CRAN and installs from GitHub.
COPY Rprofile.site /tmp/Rprofile.site.p3m
ADD rpackages.R /tmp/
RUN cat /tmp/Rprofile.site.p3m >> /etc/R/Rprofile.site && \
    rm -f /tmp/Rprofile.site.p3m && \
    wget -q https://github.com/chrisamiller/fishplot/archive/v0.4.tar.gz -O /tmp/fishplot_0.4.tar.gz && \
    R -f /tmp/rpackages.R && \
    rm -rf /tmp/rpackages.R /tmp/fishplot_0.4.tar.gz /tmp/Rtmp* && \
    ( find /usr/local/lib/R/site-library -type d -name "doc"   -exec rm -rf {} + 2>/dev/null || true ) && \
    ( find /usr/local/lib/R/site-library -type d -name "tests" -exec rm -rf {} + 2>/dev/null || true ) && \
    apt-get clean

# all python libs come from pip, in one layer, so there's a single copy of each
# (apt's python3-pybedtools used to drag in a second numpy and pysam). All of these
# ship prebuilt wheels for amd64 and arm64, so nothing is compiled here
ARG TARGETPLATFORM
RUN pip install --no-cache-dir --break-system-packages \
    cyvcf2 \
    intervaltree_bio==1.0.1 \
    numpy \
    openpyxl \
    pybedtools \
    pyfaidx \
    pysam \
    scikit-learn==1.6.1 \
    seaborn

# grab the samtools and bcftools binaries instead of compiling
COPY --from=dnalinux/samtools:1.23-sc /usr/local/bin/samtools /usr/local/bin/samtools
RUN --mount=type=bind,from=dnalinux/samtools:1.23-sc,target=/samtools_src \
    find /samtools_src/usr/lib -name 'libcurl-gnutls.so.4*' -exec cp -Pd {} /usr/local/lib/ \; && \
    find /samtools_src/usr/lib -name 'libnghttp3.so.9*' -exec cp -Pd {} /usr/local/lib/ \; && \
    find /samtools_src/usr/lib -name 'libngtcp2_crypto_gnutls.so.8*' -exec cp -Pd {} /usr/local/lib/ \; && \
    find /samtools_src/usr/lib -name 'libngtcp2.so.16*' -exec cp -Pd {} /usr/local/lib/ \; && \
    find /samtools_src/usr/lib -name 'libssh2.so.1*' -exec cp -Pd {} /usr/local/lib/ \; && \
    ldconfig
COPY --from=dnalinux/bcftools:1.21 /usr/local/bin/bcftools /usr/local/bin/bcftools

# grab the bam-readcount binary instead of compiling
COPY --from=mgibio/bam-readcount:1.0.1 /bin/bam-readcount /bin/bam-readcount
COPY bam_readcount_helper.py /usr/bin/bam_readcount_helper.py

# bedtools
RUN cd /tmp && wget https://github.com/arq5x/bedtools2/releases/download/v2.31.0/bedtools.static && \
    mv bedtools.static /bin/bedtools && \
    chmod a+x /bin/bedtools

# a few utilities from ucsc
RUN case "$TARGETPLATFORM" in \
      linux/amd64) UCSC_DIR=linux.x86_64 ;; \
      *) UCSC_DIR=linux.aarch64.v492 ;; \
    esac && \
    mkdir -p /tmp/ucsc && \
    cd /tmp/ucsc && \
    wget http://hgdownload.soe.ucsc.edu/admin/exe/${UCSC_DIR}/bedGraphToBigWig \
         http://hgdownload.soe.ucsc.edu/admin/exe/${UCSC_DIR}/bedToBigBed \
         http://hgdownload.soe.ucsc.edu/admin/exe/${UCSC_DIR}/bigBedToBed \
         http://hgdownload.soe.ucsc.edu/admin/exe/${UCSC_DIR}/bigWigAverageOverBed \
         http://hgdownload.soe.ucsc.edu/admin/exe/${UCSC_DIR}/bigWigToBedGraph \
         http://hgdownload.soe.ucsc.edu/admin/exe/${UCSC_DIR}/wigToBigWig && \
    chmod ugo+x * && \
    mv * /usr/bin/ && \
    rm -rf /tmp/ucsc

# a few misc useful utilities:
ADD utilities/* /usr/bin/

#set timezone to CDT
#LSF: Java bug that need to change the /etc/timezone.
#/etc/localtime is not enough.
RUN ln -sf /usr/share/zoneinfo/America/Chicago /etc/localtime && \
    echo "America/Chicago" > /etc/timezone && \
    dpkg-reconfigure --frontend noninteractive tzdata

#UUID is needed to be set for some applications
RUN dbus-uuidgen >/etc/machine-id

#add some aliases - updating PATH doesn't get passed through on cluster sometimes
RUN ln -s /usr/bin/python3 /usr/bin/python


FROM base AS claude
# Claude Code (native binary), installed system-wide so any cluster UID can run it.
# It's a separate stage on top of base, so the two images share every other layer, and
# version bumps don't invalidate the R/Bioconductor layers.
# Pin a release with --build-arg CLAUDE_CODE_VERSION=x.y.z for reproducible tags.
# Auto-updates are disabled: rebuild the image to change versions.
ARG CLAUDE_CODE_VERSION=stable
RUN curl -fsSL https://claude.ai/install.sh | bash -s ${CLAUDE_CODE_VERSION} && \
    cp -L /root/.local/bin/claude /usr/local/bin/claude && \
    chmod 755 /usr/local/bin/claude && \
    rm -rf /root/.local/bin/claude /root/.local/share/claude /root/.claude /root/.claude.json
ENV DISABLE_AUTOUPDATER=1
