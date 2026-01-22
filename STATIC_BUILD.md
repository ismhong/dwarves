# Static Build Guide for Pahole

This document describes how to build fully static, portable pahole binaries for multiple architectures using Docker.

## Quick Start

```bash
# Build for all platforms (linux/amd64 + linux/arm64)
cd docker && docker buildx bake -f docker-bake.hcl

# Build for x86_64 only
cd docker && docker buildx bake -f docker-bake.hcl binaries-amd64

# Build for arm64 only
cd docker && docker buildx bake -f docker-bake.hcl binaries-arm64

# Or use the convenience script
./docker/build.sh           # all platforms
./docker/build.sh amd64     # x86_64 only
./docker/build.sh arm64     # arm64 only
```

Binaries are output to `dist/` directory.

## Prerequisites

- Docker with buildx support
- For cross-architecture builds: QEMU user-mode emulation

```bash
# Check buildx is available
docker buildx version

# Set up QEMU for cross-platform builds (if not already configured)
docker run --privileged --rm tonistiigi/binfmt --install all
```

## Build Targets

| Target | Platforms | Output |
|--------|-----------|--------|
| `binaries` | linux/amd64, linux/arm64 | `dist/linux_amd64/`, `dist/linux_arm64/` |
| `binaries-amd64` | linux/amd64 | `dist/linux-amd64/` |
| `binaries-arm64` | linux/arm64 | `dist/linux-arm64/` |
| `runtime` | linux/amd64, linux/arm64 | Docker image `pahole:latest` |

## Output Binaries

The static build produces these executables:

- `pahole` - Main tool for analyzing structure layouts
- `pfunct` - Function analysis tool
- `pdwtags` - DWARF tag dumper
- `codiff` - Code difference analyzer
- `dtagnames` - DWARF tag name extractor
- `ctracer` - C tracer utility
- `pglobal` - Global variable analyzer
- `prefcnt` - Reference counter
- `scncopy` - Section copy utility
- `syscse` - System call size extractor

## Verifying Static Linking

```bash
# Check binary type
file dist/linux-amd64/pahole
# Expected: ELF 64-bit LSB executable, x86-64, ... statically linked

# Verify no dynamic dependencies
ldd dist/linux-amd64/pahole
# Expected: "not a dynamic executable" or "statically linked"
```

## Technical Details

### Why Static Linking is Non-Trivial

Pahole depends on elfutils (libdw, libelf) which have complex transitive dependencies. Static linking requires careful handling of:

1. **Compression Libraries**: libdw.a and libelf.a require:
   - `libzstd.a` - Zstandard compression
   - `liblzma.a` - LZMA/XZ compression
   - `libbz2.a` - Bzip2 compression
   - `libz.a` - Zlib compression

2. **musl libc Compatibility**: Alpine uses musl, which requires:
   - `libfts.a` - File tree traversal (not in musl)
   - `libobstack.a` - Object stack allocation (not in musl)
   - `libargp.a` - Argument parsing (not in musl)

3. **Link Order**: Static linking is order-sensitive. Libraries must appear **after** the objects that reference them. The elfutils libraries must come before the compression libraries.

### Build Configuration

The Dockerfile uses these CMake settings:

```cmake
-DCMAKE_BUILD_TYPE=Release
-DBUILD_SHARED_LIBS=OFF
-DLIBBPF_EMBEDDED=ON
-DCMAKE_EXE_LINKER_FLAGS="-static"
-DCMAKE_FIND_LIBRARY_SUFFIXES=".a"
-DDWARF_LIBRARY=/usr/lib/libdw.a
-DELF_LIBRARY=/usr/lib/libelf.a
-DZLIB_LIBRARY=/usr/lib/libz.a
-DOBSTACK_LIBRARY=/usr/lib/libobstack.a
```

### Link Order Fix

CMake doesn't handle static library ordering well. The Dockerfile patches the generated link commands:

```bash
sed -i 's|libobstack.a|libobstack.a /usr/lib/libzstd.a /usr/lib/liblzma.a /usr/lib/libbz2.a /usr/lib/libfts.a|g' CMakeFiles/*/link.txt
```

This appends the compression and musl-compat libraries after obstack, ensuring proper symbol resolution.

### Alpine Packages Required

```
build-base cmake git linux-headers
elfutils-dev
zlib-dev zlib-static
bzip2-dev bzip2-static
xz-dev xz-static
zstd-dev zstd-static
argp-standalone
musl-obstack-dev
musl-fts-dev
```

## Customization

### Change Output Directory

```bash
OUTPUT_DIR=/path/to/output docker buildx bake -f docker/docker-bake.hcl binaries
# or
./docker/build.sh -o /path/to/output all
```

### Change Alpine Version

Edit `docker/docker-bake.hcl`:

```hcl
variable "ALPINE_VERSION" {
  default = "3.21"  # Change this
}
```

### Build Runtime Image

```bash
docker buildx bake -f docker/docker-bake.hcl runtime
docker run --rm -v /path/to/vmlinux:/vmlinux:ro pahole:latest /vmlinux
```

## Troubleshooting

### "undefined reference to" Errors

If you see undefined references to compression functions (`ZSTD_*`, `lzma_*`, `BZ2_*`), the link order fix didn't apply. Check that the sed command in Dockerfile matches your CMake output.

### Cross-compilation Fails

Ensure QEMU is set up:

```bash
docker run --privileged --rm tonistiigi/binfmt --install all
```

### Build Cache Issues

```bash
docker buildx prune
docker buildx bake -f docker/docker-bake.hcl --no-cache binaries
```

## Files

```
docker/
├── Dockerfile         # Multi-stage static build
├── docker-bake.hcl    # buildx configuration
└── build.sh           # Convenience wrapper script
```

## License

SPDX-License-Identifier: GPL-2.0-only
