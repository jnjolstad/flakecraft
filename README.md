# flakecraft

Nix flake and generator that give a Blood project a pinned compiler, Clang, and `wasm-ld` through `nix develop` or `nix run`.

Independent project by Njølstad Digital. Not affiliated with or endorsed by Anomaly. Blood is named only to describe compatibility or subject matter.

## What it does

Blood projects often need the same compiler, C toolchain, and WebAssembly linker on every machine. flakecraft fetches official Blood release archives, checks them against a committed checksum manifest, and wraps the compiler so `std-store` and `share` stay next to the real binary.

It also ships `flakecraft`, a Blood CLI that reads a project's `toolchain` pin and generates a project flake. The CLI prints the flake by default and refuses to overwrite existing files unless you pass `--force`.

## Supported systems

| System | Status |
| --- | --- |
| `x86_64-linux` | Supported and tested in CI |
| `aarch64-linux` | Supported and tested in CI |
| `aarch64-darwin` | Supported and tested in CI |
| `x86_64-darwin`, Windows | Unsupported: upstream does not publish those host archives for this flake |

On Linux the package patches the official binary's ELF interpreter and library path so it runs on NixOS, then executes that patched compiler directly. The wrapper does not start Blood through a separate dynamic loader, because that would make the sealed `std-store` reject the process.

## Installation

You need Nix with flakes enabled.

```sh
nix run github:jnjolstad/flakecraft -- --version
nix develop github:jnjolstad/flakecraft
```

From a checkout:

```sh
nix develop
blood --version
```

The default compiler is Blood 0.0.29. Blood 0.0.28 is also pinned in `checksums.json`.

## Quick start

Generate a flake for an existing Blood project. Preview is the default:

```sh
blood new hello && cd hello
# add toolchain: "0.0.29" to package.blood if it is missing
nix run github:jnjolstad/flakecraft#flakecraft -- --dir .
nix run github:jnjolstad/flakecraft#flakecraft -- --dir . --apply
nix develop
blood test
```

Start from the template:

```sh
nix flake init -t github:jnjolstad/flakecraft
nix develop
blood test
```

A sample package lives in `samples/hello`. After `nix develop`:

```sh
cd samples/hello
blood test
blood build --target wasm32-unknown-unknown -o hello.wasm
```

This README example is the same program as `samples/hello/main.blood`:

```blood
namespace hello

pub fn greet() -> str {
    "hello from flakecraft\n"
}

pub fn main() needs { std.sys.Stdio } fails { std.sys.IoError } {
    std.sys.Stdio.write_out(greet())?
}

test "greets" {
    assert greet() == "hello from flakecraft\n"
}
```

## Configuration

`checksums.json` is the version manifest. Each release lists the official archive name, SHA-256 hex digest, and Nix SRI hash for every supported system.

Select another pinned compiler from Nix:

```nix
flakecraft.lib.mkBlood {
  inherit pkgs;
  version = "0.0.28";
}
```

The flake also exports `packages.<system>.blood_0_0_28` and `packages.<system>.blood_0_0_29`.

Generator flags:

| Flag | Meaning |
| --- | --- |
| `--dir DIR` | Project directory (default `.`) |
| `--version X.Y.Z` | Override the manifest pin |
| `--flake-url URL` | Flake input URL (default `github:jnjolstad/flakecraft`) |
| `--apply` | Write `flake.nix` |
| `--force` | Allow `--apply` to replace an existing `flake.nix` |
| `--help` | Show usage |

The generator reads `toolchain` from `workspace.blood` first, then `package.blood`. If neither file sets a pin, it uses 0.0.29. Unsupported versions are rejected.

## Limitations

- Only Blood 0.0.28 and 0.0.29 are in the checksum manifest.
- Compiler CI runs on Linux x86-64, Linux arm64, and macOS arm64 using the official Blood 0.0.29 archives for those hosts. The Nix flake job still runs on Linux x86-64. Intel macOS is omitted because Blood 0.0.29 does not publish a macOS x86-64 archive.
- The Linux wrapper keeps the upstream ELF unchanged. It does not rebuild Blood from source.
- Intel macOS and Windows hosts are unsupported.
- The generator writes `flake.nix` only. It does not create `flake.lock`; run `nix flake lock` in the project afterwards.
- Blood remains early pre-alpha. Do not treat this packaging as an official toolchain.

## Tested compiler version

Blood 0.0.29 (`toolchain: "0.0.29"`).

## License

MIT. See [LICENSE](LICENSE). Official Blood archives are downloaded from [anomalyco/blood releases](https://github.com/anomalyco/blood/releases) and are not redistributed in this repository.
