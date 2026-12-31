{ pkgs, manifest }:
{ version ? manifest.default }:
let
  inherit (pkgs) lib stdenv;
  system = stdenv.hostPlatform.system;
  releases = manifest.releases;
  release =
    if builtins.hasAttr version releases then
      releases.${version}
    else
      throw "flakecraft: Blood ${version} is not in checksums.json";
  platform =
    if builtins.hasAttr system release then
      release.${system}
    else
      throw "flakecraft: Blood ${version} is not packaged for ${system}";
  src = pkgs.fetchurl {
    url = "https://github.com/anomalyco/blood/releases/download/v${version}/${platform.asset}";
    hash = platform.sri;
  };
  isLinux = stdenv.hostPlatform.isLinux;
  interpreter = stdenv.cc.bintools.dynamicLinker;
  libPath = lib.makeLibraryPath [ pkgs.glibc ];
  clangBin = "${pkgs.clang}/bin/clang";
  wasmClang = "${pkgs.clang.cc}/bin/clang";
  wasmLd = "${pkgs.lld}/bin/wasm-ld";
  binPath = lib.makeBinPath [ pkgs.clang pkgs.lld ];
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "blood";
  inherit version src;
  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  dontFixup = true;
  nativeBuildInputs = lib.optionals isLinux [ pkgs.patchelf ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/blood" "$out/bin" "$out/share"
    tar -xzf "$src" -C "$out/libexec/blood" --no-same-owner
    chmod 0755 "$out/libexec/blood/blood"
    if [ -f "$out/libexec/blood/blood-dev" ]; then
      chmod 0755 "$out/libexec/blood/blood-dev"
    fi
    ${lib.optionalString isLinux ''
      # Keep the compiler identity usable: patch the ELF interpreter and
      # library path, then exec the real binary so std-store stays bound
      # to that compiler rather than to a dynamic loader trampoline.
      for program in blood blood-dev; do
        if [ -f "$out/libexec/blood/$program" ]; then
          patchelf --set-interpreter "${interpreter}" --set-rpath "${libPath}" "$out/libexec/blood/$program"
        fi
      done
    ''}
    chmod 0555 "$out/libexec/blood/blood"
    if [ -f "$out/libexec/blood/blood-dev" ]; then
      chmod 0555 "$out/libexec/blood/blood-dev"
    fi
    test -x "$out/libexec/blood/blood"
    test -s "$out/libexec/blood/std-store/sysroot.k2"
    if [ -d "$out/libexec/blood/share" ]; then
      cp -R "$out/libexec/blood/share/." "$out/share/"
    fi

    wrap() {
      prog="$1"
      substitute ${./wrapper.sh} "$out/bin/$prog" \
        --replace-fail '@clang@' '${clangBin}' \
        --replace-fail '@wasmClang@' '${wasmClang}' \
        --replace-fail '@wasmLd@' '${wasmLd}' \
        --replace-fail '@stdStore@' "$out/libexec/blood/std-store" \
        --replace-fail '@binPath@' '${binPath}' \
        --replace-fail '@libexec@' "$out/libexec/blood"
      chmod 0555 "$out/bin/$prog"
    }
    wrap blood
    if [ -x "$out/libexec/blood/blood-dev" ]; then
      wrap blood-dev
    fi
    runHook postInstall
  '';

  meta = {
    description = "Pinned Blood compiler ${version} from the official release archive";
    homepage = "https://github.com/anomalyco/blood";
    license = lib.licenses.mit;
    mainProgram = "blood";
    platforms = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
