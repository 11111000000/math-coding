{
  description = "math-coding v5 — source-linked evidence and re-evaluation";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/e94cb152ed51bd6e24eb4a41f1460252beb52cd2";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        ocamlPackages = pkgs.ocamlPackages;
        minimalOcamlDeps = packageSet: with packageSet; [ yojson digestif eqaf omd xmlm uutf uchar ];
        ocamlDeps = (with ocamlPackages; [ ocaml dune_3 ]) ++ minimalOcamlDeps ocamlPackages;
        # The node of the development shell comes from a package the binary
        # cache can provide. The full `nodejs` forbids substitutes, so a fresh
        # machine compiles it from the sources for twenty minutes. The slim
        # package carries the same node and the same npm, only the build of
        # the rest of the distribution is left out.
        nodePackages = [
          pkgs.nodejs-slim_22
          (pkgs.lib.getOutput "npm" pkgs.nodejs-slim_22)
          (pkgs.lib.getOutput "corepack" pkgs.nodejs-slim_22)
        ];
        staticOcamlPackages = pkgs.pkgsStatic.ocamlPackages.overrideScope (_: super: {
          yojson = super.yojson.overrideAttrs (_: { doCheck = false; });
          digestif = super.digestif.overrideAttrs (_: { doCheck = false; });
          omd = super.omd.overrideAttrs (_: { doCheck = false; });
          xmlm = super.xmlm.overrideAttrs (_: { doCheck = false; });
        });
        # The packages of the two JavaScript projects of the repository live
        # in the store. A check of the console runs in a copy of the tree, and
        # a copy carries no packages: every copy used to install them again,
        # and the installation of the network is paid for every copy. The
        # store holds the packages once, and the copy takes them from there.
        #
        # The node of the slim package has no python of its own, and the
        # hooks of npm want one; the derivation below needs neither the hooks
        # nor the python, and it installs the packages with the npm of the
        # slim package.
        nodeWithNpm = pkgs.symlinkJoin {
          name = "node-with-npm";
          paths = [
            pkgs.nodejs-slim_22
            (pkgs.lib.getOutput "npm" pkgs.nodejs-slim_22)
          ];
        };
        consoleDeps = { name, src }:
          pkgs.stdenv.mkDerivation {
            inherit name src;
            nativeBuildInputs = [ nodeWithNpm pkgs.cacert ];
            # The builder has no resolver of its own: Nix mounts the file of
            # the machine only when that file names a server outside the
            # loopback, and the stub of systemd-resolved is on the loopback.
            # The build of the packages therefore takes the network of the
            # machine and the file system of the machine, and it fetches
            # nothing but the packages of the lock file, without the scripts
            # of the packages.
            useHostNetwork = true;
            __noChroot = true;
            # The derivation is not fixed-output: a fixed-output derivation
            # may not reference the store, and the tools of the build are
            # store paths. The path of the output follows from the inputs, so
            # the packages are built once and the store keeps them; the lock
            # file of the project names the versions and the checksums, so
            # the tree is the same tree every time.
            installPhase = ''
              runHook preInstall
              export HOME="$TMPDIR/home"
              export npm_config_cache="$TMPDIR/npm-cache"
              # The sandbox of the builder has no certificates of its own,
              # and npm does not trust a registry it cannot verify.
              export NIX_SSL_CERT_FILE="${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
              export SSL_CERT_FILE="$NIX_SSL_CERT_FILE"
              export NODE_EXTRA_CA_CERTS="$NIX_SSL_CERT_FILE"
              mkdir -p "$HOME" "$npm_config_cache"
              npm ci --ignore-scripts --no-audit --no-fund
              mkdir -p "$out"
              cp -r node_modules "$out/node_modules"
              runHook postInstall
            '';
          };
        siteLibs = packageSet: pkg: "${pkg}/lib/ocaml/${packageSet.ocaml.version}/site-lib";
        ocamlPath = pkgs.lib.concatMapStringsSep ":" (siteLibs ocamlPackages) ocamlDeps;
        mkBinary = { name, target }:
          pkgs.stdenv.mkDerivation {
            inherit name;
            src = ./.;
            nativeBuildInputs = [ ocamlPackages.ocaml ocamlPackages.dune_3 ] ++ ocamlDeps;
            buildInputs = minimalOcamlDeps ocamlPackages;
            OCAMLPATH = ocamlPath;
            buildPhase = ''
              runHook preBuild
              dune build --root . ${target}
              runHook postBuild
            '';
            installPhase = ''
              runHook preInstall
              mkdir -p $out/bin
              cp _build/default/${target} $out/bin/${name}
              runHook postInstall
            '';
          };
      in
      {
        devShells.default = pkgs.mkShell {
          name = "math-coding-5-dev";
          packages = ocamlDeps ++ (with pkgs; [ bash git coreutils findutils gnused ]) ++ nodePackages;
          shellHook = ''
            export PATH="${ocamlPackages.ocaml}/bin:$PATH"
            export OCAMLPATH="${ocamlPath}"
            # The notice goes to stderr: `nix develop -c mathc map --json` must
            # produce nothing but the map on stdout, and the banner is the
            # shell's chatter, not the method's answer.
            echo "math-coding 5 dev shell" >&2
            echo "  dune:   $(which dune)" >&2
            echo "  ocaml:  $(ocaml --version)" >&2
            echo "" >&2
            echo "  build:  dune build --root ." >&2
            echo "  test:   dune runtest --root . --force" >&2
            echo "  method: dune exec --root . ./bin/mathc.exe -- map" >&2
            # The development shell stays in the store. `nix develop` roots it
            # only while the shell is open, and without a root of its own the
            # collector of garbage takes the whole toolchain away. The script
            # writes the root in the cache of the user, so no administrator is
            # needed for it.
            sh "${self}/scripts/keep-dev-shell.sh" \
              || echo "math-coding: the dev shell was not kept in the store" >&2
          '';
        };

        # The packages of the console, for the checks that run in a copy of
        # the tree and would install them again.
        packages.console-plugin-deps = consoleDeps {
          name = "math-coding-console-plugin-deps";
          src = pkgs.lib.cleanSourceWith {
            src = ./plugin/math-coding-console;
            filter = path: type:
              let base = pkgs.lib.baseNameOf (toString path);
              in !(base == "node_modules") && !(base == "dist");
          };
        };
        packages.console-page-deps = consoleDeps {
          name = "math-coding-console-page-deps";
          src = pkgs.lib.cleanSourceWith {
            src = ./console;
            filter = path: type:
              let base = pkgs.lib.baseNameOf (toString path);
              in !(base == "node_modules") && !(base == "dist");
          };
        };

        packages.default = mkBinary { name = "mathc"; target = "bin/mathc.exe"; };
        packages.stand = pkgs.symlinkJoin {
          name = "mathc-with-stand";
          paths = [
            (mkBinary { name = "mathc"; target = "bin/mathc.exe"; })
            (mkBinary { name = "stand"; target = "bin/stand.exe"; })
          ];
        };

        packages.portable = pkgs.pkgsStatic.stdenv.mkDerivation {
          name = "mathc-portable";
          src = ./.;
          nativeBuildInputs = [ staticOcamlPackages.ocaml staticOcamlPackages.dune_3 ]
            ++ minimalOcamlDeps staticOcamlPackages;
          buildInputs = minimalOcamlDeps staticOcamlPackages;
          OCAMLPATH = pkgs.lib.concatMapStringsSep ":" (siteLibs staticOcamlPackages)
            (minimalOcamlDeps staticOcamlPackages);
          NIX_LDFLAGS = "-static";
          dontPatchElf = true;
          # The static runtime of OCaml 5 reserves the stack for its signal
          # handlers, and the sandbox of the builder offers less than it
          # needs: the compiler dies with "Failed to allocate signal stack"
          # before it reads a file. The limit of the shell that starts the
          # build does not reach the builder, so the bigger stack is asked
          # for here, where the compiler actually runs.
          shellHook = ''
            ulimit -s 65536 || true
          '';
          buildPhase = ''
            runHook preBuild
            dune build --root . bin/mathc.exe bin/stand.exe
            runHook postBuild
          '';
          installPhase = ''
            runHook preInstall
            mkdir -p $out/bin
            cp _build/default/bin/mathc.exe $out/bin/mathc
            cp _build/default/bin/stand.exe $out/bin/stand
            runHook postInstall
          '';
        };
      });
}
