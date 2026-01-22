# syntax=docker/dockerfile:1
# Multi-architecture static build for pahole
# Usage: docker buildx bake -f docker/docker-bake.hcl
#
# SPDX-License-Identifier: GPL-2.0-only

ARG ALPINE_VERSION=3.21

# =============================================================================
# Stage 1: Build environment
# =============================================================================
FROM alpine:${ALPINE_VERSION} AS builder

RUN echo "http://mirror.twds.com.tw/alpine/v3.21/main" > /etc/apk/repositories && \
    echo "http://mirror.twds.com.tw/alpine/v3.21/community" >> /etc/apk/repositories

RUN apk add --no-cache \
    build-base \
    cmake \
    elfutils-dev \
    zlib-dev \
    zlib-static \
    bzip2-dev \
    bzip2-static \
    xz-dev \
    xz-static \
    zstd-dev \
    zstd-static \
    linux-headers \
    argp-standalone \
    musl-obstack-dev \
    musl-fts-dev \
    git

# Copy source code
WORKDIR /src
COPY . .

# Initialize git submodules (libbpf)
RUN if [ -d .git ]; then \
        git submodule update --init --recursive; \
    elif [ ! -f lib/bpf/src/btf.h ]; then \
        echo "Error: libbpf submodule not found and not in git repo" && exit 1; \
    fi

# Build static pahole
RUN mkdir -p build && cd build && \
    cmake \
        -DCMAKE_BUILD_TYPE=Release \
        -DBUILD_SHARED_LIBS=OFF \
        -DLIBBPF_EMBEDDED=ON \
        -DCMAKE_EXE_LINKER_FLAGS="-static" \
        -DCMAKE_FIND_LIBRARY_SUFFIXES=".a" \
        -DDWARF_LIBRARY=/usr/lib/libdw.a \
        -DELF_LIBRARY=/usr/lib/libelf.a \
        -DZLIB_LIBRARY=/usr/lib/libz.a \
        -DOBSTACK_LIBRARY=/usr/lib/libobstack.a \
        .. && \
    sed -i 's|libobstack.a|libobstack.a /usr/lib/libzstd.a /usr/lib/liblzma.a /usr/lib/libbz2.a /usr/lib/libfts.a|g' CMakeFiles/*/link.txt && \
    make -j$(nproc) VERBOSE=1

# Verify static linking
RUN file /src/build/pahole && \
    ldd /src/build/pahole 2>&1 | grep -q "Not a valid dynamic program" || \
    ldd /src/build/pahole 2>&1 | grep -q "statically linked" || \
    (echo "Warning: Binary may not be fully static" && ldd /src/build/pahole)

# =============================================================================
# Stage 2: Minimal output (extract binaries only)
# =============================================================================
FROM scratch AS binaries

# Copy built executables
COPY --from=builder /src/build/pahole /pahole
COPY --from=builder /src/build/pfunct /pfunct
COPY --from=builder /src/build/pdwtags /pdwtags
COPY --from=builder /src/build/codiff /codiff
COPY --from=builder /src/build/dtagnames /dtagnames
COPY --from=builder /src/build/ctracer /ctracer
COPY --from=builder /src/build/pglobal /pglobal
COPY --from=builder /src/build/prefcnt /prefcnt
COPY --from=builder /src/build/scncopy /scncopy
COPY --from=builder /src/build/syscse /syscse

# =============================================================================
# Stage 3: Runtime image (optional, for testing)
# =============================================================================
FROM alpine:${ALPINE_VERSION} AS runtime

# Install minimal runtime dependencies (for dynamic analysis)
RUN apk add --no-cache elfutils

COPY --from=builder /src/build/pahole /usr/local/bin/pahole
COPY --from=builder /src/build/pfunct /usr/local/bin/pfunct
COPY --from=builder /src/build/pdwtags /usr/local/bin/pdwtags
COPY --from=builder /src/build/codiff /usr/local/bin/codiff
COPY --from=builder /src/build/dtagnames /usr/local/bin/dtagnames

ENTRYPOINT ["pahole"]
