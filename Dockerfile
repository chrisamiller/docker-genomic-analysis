FROM rocker/r-ubuntu:24.04
LABEL Image for basic ad-hoc bioinformatic analyses - c.a.miller@wustl.edu

#add the r repository, so we get binary installs of packages, which are smaller
#then install a bunch of utilities and r packages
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
    cython3 \
    dbus \
    emacs \
    emacs-goodies-el \
    file \
    gawk \
    git \
    grep \
    jq \
    less \
    libatlas3-base \
    libbz2-dev \
    libcurl4-gnutls-dev \
    libfontconfig1-dev \
    libfreetype6-dev \
    libfribidi-dev \
    libharfbuzz-dev \
    libhts-dev \
    liblzma-dev \
    libnss-sss \
    libpng-dev \
    libssl-dev \
    libuv1-dev \
    libxml2-dev \
    lsof \
    nano \
    openssh-client \
    pdftk \
    perl \
    pkg-config \
    python3-pip \
    python3-pyfaidx \
    python3-pybedtools \
    tabix \
    tmux \
    tree \
    rsync \
    unzip \
    wget \
    zip \
    zlib1g-dev && \
    pip install --no-cache-dir --break-system-packages --ignore-installed numpy && \
    pip install --no-cache-dir --break-system-packages cyvcf2 pysam && \
    cd /tmp && \
    curl -L -O https://github.com/vcftools/vcftools/releases/download/v0.1.17/vcftools-0.1.17.tar.gz && \
    tar zxf vcftools-0.1.17.tar.gz && \
    cd vcftools-0.1.17 && \
    ./configure --prefix=/usr/local && \
    make -j$(nproc) && \
    make install && \
    cd / && rm -rf /tmp/vcftools-0.1.17* && \
    apt-mark manual libhts3 && \
    apt-get purge -y build-essential libhts-dev libbz2-dev liblzma-dev zlib1g-dev && \
    apt-get autoremove -y && \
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

# add bioconductor packages not in cran; fishplot is bundled here so its deps are visible
# build-essential is needed for source compilation on arm64 (P3M has no arm64 binaries for R 4.6+)
ADD rpackages.R /tmp/
# zlib1g-dev is purged in step 1 (needed only for vcftools build); reinstall it here
# along with other dev headers that may have cascade-autoremoved (libfreetype6-dev
# depends on zlib1g-dev, which pulls libpng-dev and libfontconfig1-dev with it).
RUN echo 'APT::Sandbox::User "root";' > /etc/apt/apt.conf.d/99-no-sandbox && \
    rm -f /etc/apt/sources.list.d/cran.list && \
    apt-get update -y && \
    apt-get install -y --no-install-recommends \
        build-essential gfortran \
        libblas-dev liblapack-dev \
        libfontconfig1-dev libfreetype6-dev libfribidi-dev libharfbuzz-dev \
        libjpeg-dev libpng-dev libtiff-dev zlib1g-dev && \
    rm -rf /var/lib/apt/lists/* && \
    wget -q https://github.com/chrisamiller/fishplot/archive/v0.4.tar.gz -O /tmp/fishplot_0.4.tar.gz && \
    R -f /tmp/rpackages.R && \
    rm -f /tmp/rpackages.R /tmp/fishplot_0.4.tar.gz && \
    ( find /usr/local/lib/R/site-library -type d -name "doc"   -exec rm -rf {} + 2>/dev/null || true ) && \
    ( find /usr/local/lib/R/site-library -type d -name "tests" -exec rm -rf {} + 2>/dev/null || true ) && \
    apt-get purge -y build-essential gfortran \
        libblas-dev liblapack-dev \
        libfontconfig1-dev libfreetype6-dev libfribidi-dev libharfbuzz-dev \
        libjpeg-dev libpng-dev libtiff-dev zlib1g-dev && \
    apt-get autoremove -y && \
    apt-get clean

# a few python libs that weren't available through apt-get
# svviz has x86 SSE2 intrinsics and cannot build on arm64, so skip it there
ARG TARGETPLATFORM
RUN pip install --no-cache-dir --break-system-packages --ignore-installed numpy && \
    pip install --no-cache-dir --break-system-packages \
    intervaltree_bio==1.0.1 \
    multiqc==1.25.2 \
    openpyxl \
    pyensembl==2.10.1 \
    scikit-learn==1.6.1 \
    seaborn && \
    if [ "$TARGETPLATFORM" = "linux/amd64" ]; then pip install --no-cache-dir --break-system-packages svviz==1.6.2; fi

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

# fastqc
RUN cd /opt && wget https://www.bioinformatics.babraham.ac.uk/projects/fastqc/fastqc_v0.11.9.zip && \
    unzip fastqc_v0.11.9.zip && \
    chmod a+x /opt/FastQC/fastqc && \
    ln -s /opt/FastQC/fastqc /usr/local/bin/fastqc && \
    rm -f fastqc_v0.11.9.zip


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

# Claude Code (native binary), installed system-wide so any cluster UID can run it.
# Kept late in the file so version bumps don't invalidate the R/Bioconductor layers.
# Pin a release with --build-arg CLAUDE_CODE_VERSION=x.y.z for reproducible tags.
# Auto-updates are disabled: rebuild the image to change versions.
ARG CLAUDE_CODE_VERSION=stable
RUN curl -fsSL https://claude.ai/install.sh | bash -s ${CLAUDE_CODE_VERSION} && \
    cp -L /root/.local/bin/claude /usr/local/bin/claude && \
    chmod 755 /usr/local/bin/claude && \
    rm -rf /root/.local/bin/claude /root/.local/share/claude /root/.claude /root/.claude.json
ENV DISABLE_AUTOUPDATER=1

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
