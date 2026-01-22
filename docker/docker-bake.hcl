// docker-bake.hcl - Multi-architecture build configuration for pahole
// Usage: docker buildx bake -f docker/docker-bake.hcl [target]
//
// SPDX-License-Identifier: GPL-2.0-only

variable "ALPINE_VERSION" {
  default = "3.21"
}

variable "OUTPUT_DIR" {
  default = "./dist"
}

group "default" {
  targets = ["binaries"]
}

target "binaries" {
  dockerfile = "docker/Dockerfile"
  context    = ".."
  target     = "binaries"
  platforms  = ["linux/amd64", "linux/arm64"]
  args = {
    ALPINE_VERSION = "${ALPINE_VERSION}"
  }
  output = ["type=local,dest=${OUTPUT_DIR}"]
}

target "binaries-amd64" {
  inherits  = ["binaries"]
  platforms = ["linux/amd64"]
  output    = ["type=local,dest=${OUTPUT_DIR}/linux-amd64"]
}

target "binaries-arm64" {
  inherits  = ["binaries"]
  platforms = ["linux/arm64"]
  output    = ["type=local,dest=${OUTPUT_DIR}/linux-arm64"]
}

target "runtime" {
  dockerfile = "docker/Dockerfile"
  context    = ".."
  target     = "runtime"
  platforms  = ["linux/amd64", "linux/arm64"]
  args = {
    ALPINE_VERSION = "${ALPINE_VERSION}"
  }
  tags = ["pahole:latest"]
}
