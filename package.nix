{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  openssl,
  git,
  stdenv,
}:

# buzz-relay — the WebSocket relay binary of the Buzz communications platform
# (the crate formerly known as "sprout"). This derivation builds ONLY the
# `buzz-relay` binary out of the 24-crate workspace.
#
# `rustPlatform` is expected to be built from the Rust 1.95 toolchain supplied
# by rust-overlay (see flake.nix). The workspace pins Rust 1.95.0 via
# rust-toolchain.toml; nixpkgs' default rustc (1.92 here) is too old.

rustPlatform.buildRustPackage {
  pname = "buzz-relay";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "gudnuf";
    repo = "buzz";
    rev = "e18020a63f8e78d38405a47a16dc9a5babb5a186";
    hash = "sha256-hLzLe9OMxx/7nvhzFyDuas/X2Lw1EfqIx0aRNTi2KpE=";
  };

  # The workspace depends on two crates from a pinned git rev of
  # github.com/Mesh-LLM/mesh-llm. cargo records ~38 member crates from that
  # repo in Cargo.lock; every git+ source must be hashed here. All entries
  # share the same revision, hence the same vendor hash.
  cargoLock = {
    lockFile = ./Cargo.lock;
    outputHashes = {
      "aws-creds-0.39.1" = "sha256-QAAm1phmeLFtDRgfDCoHijN1ce/rYzh18KziOUbL+hw=";
      "mesh-llm-api-client-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-api-server-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-build-info-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-client-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-config-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-embedded-runtime-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-events-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-gpu-bench-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-guardrails-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-hardware-profile-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-host-runtime-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-identity-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-native-runtime-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-node-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-plugin-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-plugin-manager-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-protocol-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-routing-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-runtime-install-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-sdk-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-skills-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-system-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-types-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-llm-ui-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "mesh-mixture-of-agents-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "model-artifact-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "model-hf-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "model-package-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "model-ref-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "model-resolver-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "openai-frontend-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-cache-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-coordinator-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-ffi-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-metrics-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-protocol-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-runtime-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-server-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
      "skippy-topology-0.73.1" = "sha256-2ArkxK7Ze13mqkQB+JkuqVSCLeHpdxXHMZ0592VyEWw=";
    };
  };

  # Build only the relay binary out of the workspace.
  cargoBuildFlags = [
    "-p"
    "buzz-relay"
    "--bin"
    "buzz-relay"
  ];

  # The workspace's tests need a live Postgres/Redis and pull in the mesh-llm
  # dev-dependencies; neither is appropriate for a sandboxed package build.
  doCheck = false;

  nativeBuildInputs = [
    pkg-config
    cmake
    git
  ];

  # openssl is defensive: the relay's TLS paths use rustls, but some transitive
  # crates can still link openssl depending on feature resolution.
  buildInputs = [ openssl ];

  # rust-s3 / openssl-sys discovery.
  env = {
    OPENSSL_NO_VENDOR = "1";
  };

  meta = {
    description = "WebSocket relay server for the Buzz communications platform (buzz-relay)";
    homepage = "https://github.com/block/buzz";
    license = lib.licenses.asl20;
    mainProgram = "buzz-relay";
    platforms = lib.platforms.linux;
  };
}
