{
  description = "Flake for ibis-office";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    crane.url = "github:ipetkov/crane";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
      crane,
    }:
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
      system:
      let
        pkgs = import nixpkgs { inherit system; };
        craneLib = crane.mkLib pkgs;
        version = "0.8.12";

        src = pkgs.fetchFromGitHub {
          owner = "ibisjp";
          repo = "ibis-office";
          rev = "v${version}";
          hash = "sha256-CFtZIzShVXOxR/pR41akLDM0vtr2YQcwDISsrv49O9E=";
          fetchSubmodules = true;
        };

        dummySrc = craneLib.mkDummySrc {
          inherit src;
          extraDummyScript = ''
            rm -rf $out/forks
            cp -r ${src}/forks $out/forks
          '';
        };

        commonArgs = {
          pname = "ibis-office";
          inherit version;
          strictDeps = true;

          nativeBuildInputs = with pkgs; [
            pkg-config
            makeWrapper
          ];

          buildInputs = with pkgs; [
            fontconfig
            libxcb
            libxkbcommon
            wayland
          ];
        };

        cargoArtifacts = craneLib.buildDepsOnly (
          commonArgs
          // {
            inherit dummySrc;
          }
        );

        ibis-office = craneLib.buildPackage (
          commonArgs
          // {
            inherit src cargoArtifacts;
            doCheck = false;

            postFixup = ''
              for bin in $out/bin/*; do
                wrapProgram "$bin" \
                  --prefix LD_LIBRARY_PATH : "${
                    pkgs.lib.makeLibraryPath (
                      with pkgs;
                      [
                        wayland
                        libxkbcommon
                        libglvnd
                        vulkan-loader
                        libX11
                        libXcursor
                        libXi
                        libxcb
                      ]
                    )
                  }"
              done
            '';
          }
        );
      in
      {
        checks = {
          inherit ibis-office;
        };

        packages.default = ibis-office;

        formatter = pkgs.nixfmt;
      }
    );
}
