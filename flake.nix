{
  description = "Nix flake and generator for a pinned Blood compiler toolchain";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      eachSystem = nixpkgs.lib.genAttrs systems;
      manifest = builtins.fromJSON (builtins.readFile ./checksums.json);

      mkBloodFor = pkgs: import ./nix/mk-blood.nix { inherit pkgs manifest; };

      mkFlakecraft = { pkgs, blood }:
        pkgs.stdenv.mkDerivation {
          pname = "flakecraft";
          version = "0.1.0";
          src = self;
          nativeBuildInputs = [ blood pkgs.clang pkgs.lld ];
          buildPhase = ''
            runHook preBuild
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"
            export BLOOD_TOOLCHAIN=local
            blood --version | grep -F "0.0.29"
            blood check
            blood test
            blood lint
            blood build flakecraft.main -o flakecraft
            runHook postBuild
          '';
          installPhase = ''
            runHook preInstall
            mkdir -p "$out/bin"
            cp flakecraft "$out/bin/flakecraft"
            runHook postInstall
          '';
        };
    in {
      lib = {
        inherit manifest;
        defaultVersion = manifest.default;
        versions = builtins.attrNames manifest.releases;
        mkBlood = mkBloodFor;
      };

      packages = eachSystem (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          mkBlood = mkBloodFor pkgs;
          blood = mkBlood { version = manifest.default; };
          blood_0_0_28 = mkBlood { version = "0.0.28"; };
          blood_0_0_29 = mkBlood { version = "0.0.29"; };
          flakecraft = mkFlakecraft { inherit pkgs blood; };
        in {
          inherit blood flakecraft blood_0_0_28 blood_0_0_29;
          default = blood;
        });

      apps = eachSystem (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.blood}/bin/blood";
          meta.description = "Run the pinned Blood compiler";
        };
        blood = {
          type = "app";
          program = "${self.packages.${system}.blood}/bin/blood";
          meta.description = "Run the pinned Blood compiler";
        };
        flakecraft = {
          type = "app";
          program = "${self.packages.${system}.flakecraft}/bin/flakecraft";
          meta.description = "Generate a Blood project flake";
        };
      });

      devShells = eachSystem (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          blood = self.packages.${system}.blood;
        in {
          default = pkgs.mkShell {
            packages = [
              blood
              self.packages.${system}.flakecraft
              pkgs.clang
              pkgs.lld
            ];
            BLOOD_TOOLCHAIN = "local";
          };
        });

      checks = eachSystem (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          blood = self.packages.${system}.blood;
          flakecraft = self.packages.${system}.flakecraft;
        in {
          blood-version = pkgs.runCommand "blood-version" { nativeBuildInputs = [ blood ]; } ''
            blood --version | grep -F "${manifest.default}"
            mkdir -p "$out"
          '';

          sample = pkgs.runCommand "flakecraft-sample" {
            nativeBuildInputs = [ blood pkgs.clang pkgs.lld ];
          } ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME" work
            cp -R ${./samples/hello} work/hello
            chmod -R u+w work
            cd work/hello
            blood test
            blood build hello.main -o hello
            ./hello | grep -F "hello from flakecraft"
            blood build --target wasm32-unknown-unknown -o hello.wasm
            test -s hello.wasm
            mkdir -p "$out"
          '';

          generator = pkgs.runCommand "flakecraft-generator" {
            nativeBuildInputs = [ flakecraft blood ];
          } ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME" work/demo
            cat > work/demo/package.blood <<'EOF'
Package {
    name: "demo"
    toolchain: "0.0.29"
    entry: "demo.main"
}
EOF
            flakecraft --dir work/demo > preview.txt
            grep -F "preview" preview.txt
            grep -F 'version = "0.0.29"' preview.txt
            test ! -e work/demo/flake.nix
            flakecraft --dir work/demo --apply
            test -f work/demo/flake.nix
            if flakecraft --dir work/demo --apply; then
              echo "expected overwrite refusal" >&2
              exit 1
            fi
            flakecraft --dir work/demo --apply --force
            if flakecraft --dir work/missing; then
              echo "expected missing directory failure" >&2
              exit 1
            fi
            if flakecraft --wat; then
              echo "expected unknown flag failure" >&2
              exit 1
            fi
            mkdir -p "$out"
          '';
        });

      templates.default = {
        path = ./templates/default;
        description = "Starter Blood package with a flakecraft flake, Clang, and wasm-ld";
        welcomeText = ''
          Independent Blood + Nix starter from flakecraft.
          Run: nix develop
               blood test
        '';
      };

      formatter = eachSystem (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
