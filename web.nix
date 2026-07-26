{
  lib,
  stdenv,
  fetchFromGitHub,
  nodejs,
  pnpm_11,
  pnpmConfigHook,
  fetchPnpmDeps,
}:

# buzz-web — the Vite/React SPA that the buzz-relay binary serves out of
# BUZZ_WEB_DIR. Built from the `web/` workspace of the same buzz monorepo
# the relay binary comes from, pinned at the same rev as package.nix.
#
# Output is a static directory containing `index.html` + assets, ready to
# be pointed at by BUZZ_WEB_DIR. The relay serves it via tower's ServeDir
# with SPA fallback (unknown paths route back to index.html, except the
# reserved /api, /media, /git, /.well-known prefixes).
#
# pnpm-in-Nix pattern: fetchPnpmDeps + pnpm.configHook materialize a
# reproducible node_modules from pnpm-lock.yaml; patchedDependencies in
# the lockfile (isomorphic-git@1.38.3.patch) apply transparently because
# the patches/ dir is in src.

stdenv.mkDerivation (finalAttrs: {
  pname = "buzz-web";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "gudnuf";
    repo = "buzz";
    rev = "e18020a63f8e78d38405a47a16dc9a5babb5a186";
    hash = "sha256-hLzLe9OMxx/7nvhzFyDuas/X2Lw1EfqIx0aRNTi2KpE=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_11;
    fetcherVersion = 4;
    pnpmWorkspaces = [ "buzz-web" ];
    hash = "sha256-cmar5GeMZXf5poJP5CnuaoXOW+YnqXNTkiWl7AIKasw=";
  };

  nativeBuildInputs = [
    nodejs
    pnpm_11
    pnpmConfigHook
  ];

  pnpmWorkspaces = [ "buzz-web" ];

  buildPhase = ''
    runHook preBuild
    pushd web > /dev/null
    pnpm run build
    popd > /dev/null
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a web/dist/. $out/
    runHook postInstall
  '';

  meta = {
    description = "Web UI for the Buzz communications platform (served by buzz-relay via BUZZ_WEB_DIR)";
    homepage = "https://github.com/block/buzz";
    license = lib.licenses.asl20;
    platforms = lib.platforms.unix;
  };
})
