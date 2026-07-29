{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  openssl,
  git,
}:

# buzz-pair-relay — the ephemeral NIP-AB pairing sidecar of the Buzz platform.
# Serves ONLY the WebSocket pairing route the desktop/iOS apps use to hand off a
# session. No DB, no auth, no persistence, no history: it binds loopback
# (BUZZ_PAIR_RELAY_BIND_ADDR, default 127.0.0.1:5000) and is bounded by design
# (128 conns / 4 KiB frames / 120 s TTL / 6 events per conn / ±120 s freshness /
# dedup). TLS + path-limiting are deliberately the reverse proxy's job.
#
# Built from the SAME buzz monorepo rev as package.nix / web.nix: the crate is
# byte-identical between our deployed rev and upstream HEAD, so it builds
# straight from the rev the relay already runs, reusing the workspace's already
# vendored deps (same Cargo.lock + outputHashes as package.nix).

rustPlatform.buildRustPackage {
  pname = "buzz-pair-relay";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "gudnuf";
    repo = "buzz";
    rev = "e18020a63f8e78d38405a47a16dc9a5babb5a186";
    hash = "sha256-hLzLe9OMxx/7nvhzFyDuas/X2Lw1EfqIx0aRNTi2KpE=";
  };

  # Same vendored git deps as the relay (identical workspace Cargo.lock).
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

  # Build only the pairing sidecar out of the workspace.
  cargoBuildFlags = [
    "-p"
    "buzz-pair-relay"
    "--bin"
    "buzz-pair-relay"
  ];

  # Workspace tests need a live Postgres/mesh-llm dev-deps; not appropriate for
  # a sandboxed package build (the sidecar's own tests pass on turtle at rc=0).
  doCheck = false;

  nativeBuildInputs = [
    pkg-config
    cmake
    git
  ];
  buildInputs = [ openssl ];
  env.OPENSSL_NO_VENDOR = "1";

  meta = {
    description = "Ephemeral NIP-AB pairing sidecar for the Buzz platform (buzz-pair-relay)";
    homepage = "https://github.com/block/buzz";
    license = lib.licenses.asl20;
    mainProgram = "buzz-pair-relay";
    platforms = lib.platforms.linux;
  };
}
