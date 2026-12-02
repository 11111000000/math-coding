{
  description = "math-coding v7 — source-linked evidence and re-evaluation";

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
        siteLibs = packageSet: pkg: "${pkg}/lib/ocaml/${packageSet.ocaml.version}/site-lib";
        ocamlPath = pkgs.lib.concatMapStringsSep ":" (siteLibs ocamlPackages) ocamlDeps;
        mkBinary = { name, target }:
          pkgs.stdenv.mkDerivation {
            inherit name;
            src = ./.;
            # The sandbox of the builder hands the build a home it cannot
            # write into, and dune creates its cache under the home before it
            # reads a file: the build died with "Don't know how to build
            # missing-target", and the reader saw a failed build instead of a
            # failed cache. The home of the build is a directory it owns.
            HOME = "/tmp";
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
          name = "math-coding-7-dev";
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

        # The packages of the two JavaScript projects are not built by a
        # derivation here. The builder of Nix has no resolver of its own:
        # the nameserver of the machine is the stub of systemd-resolved on
        # the loopback, and the sandbox has a network of its own, so the
        # registry is out of reach; and a build without a chroot is refused
        # when the sandbox is strict, which is the sandbox of the runner of
        # the gate. The job installs the packages itself, in the tree of the
        # job, and the checks of the console take them from there.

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
          # The home of the build is a directory it owns, for the same reason
          # as the other packages: the sandbox of the builder cannot write
          # into the home it hands over.
          HOME = "/tmp";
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
