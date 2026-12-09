{
  description = "Formance Helm charts dev env";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1.*.tar.gz";

    # Published stable Go compiler only.
    nixpkgs-go-stable = {
      url = "https://api.flakehub.com/f/pinned/NixOS/nixpkgs/0.2605.1019730%2Brev-9aa1957a97793db1ac0df0b9f6a9d1da286a24f9/01a22af5-e363-7c83-9e10-1b820ee2cf91/source.tar.gz";
      flake = false;
    };

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  # Nothing in these shells may be compiled locally: every package must come
  # from the binary cache or from an upstream release artefact. Do not override
  # `go`/`buildGoModule` in nixpkgs, it pushes Go tools off the binary cache.
  outputs = { self, nixpkgs, nur, nixpkgs-go-stable }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forEachSupportedSystem = f:
        nixpkgs.lib.genAttrs supportedSystems (system:
          let
            pkgs = import nixpkgs {
              inherit system;
              overlays = [ nur.overlays.default ];
              config.allowUnfree = true;
            };
          in
          f { inherit pkgs system; }
        );

      # Prebuilt binary from a GitHub release tarball.
      githubRelease = pkgs: { pname, version, bin, url, sha256 }:
        pkgs.stdenvNoCC.mkDerivation {
          inherit pname version;
          src = pkgs.fetchurl { inherit url sha256; };
          sourceRoot = ".";
          dontConfigure = true;
          dontBuild = true;
          dontFixup = true;
          installPhase = ''
            install -Dm755 "$(find . -type f -name ${bin} | head -n1)" "$out/bin/${bin}"
          '';
        };

      # golangci-lint must be built with a Go >= the one in the shell, which
      # nixpkgs' cached build is not: use the upstream release instead.
      golangciLint = {
        version = "2.16.0";
        sha256 = {
          x86_64-linux = "9bb2f6f4a1d527a30f4dbf185efcb6435e86578f3bef62eb0a476467ca15e758";
          aarch64-linux = "528fd13315d32c624407cbd1f8e0193cbb469c3911ff5c998fbc5a40091e1066";
          x86_64-darwin = "7710ab59de86192b35ec8426689c2f872a76ee4bd9bb32d1b5250a46bcdbe073";
          aarch64-darwin = "8f3104e0d219eab74e020263cc3b7a19f5b8868bbf4778ccce2eaaa86bfe5bcf";
        };
      };

      # Not packaged in nixpkgs.
      chartReleaser = {
        version = "1.7.0";
        sha256 = {
          x86_64-linux = "121a16d4e38b348decb977b8257d4bddab3323681c1819bab4870603138087cf";
          aarch64-linux = "45c4087ee4450af5ccc54fd4c20fd2f740cb0a50c097e4c2ed64ba28f0255537";
          x86_64-darwin = "bdaed0d489f4d17ed0c84c5413be9c50acc1481169d37e0ca5d629498ec52417";
          aarch64-darwin = "4c825ccfb7eb4f2b7a155e598ea11dd127996b787ad272128041162f63861564";
        };
      };

      goos = system: if nixpkgs.lib.hasSuffix "darwin" system then "darwin" else "linux";
      goarch = system: if nixpkgs.lib.hasPrefix "aarch64" system then "arm64" else "amd64";
    in
    {
      packages = forEachSupportedSystem ({ pkgs, system }:
        let
          platform = sep: "${goos system}${sep}${goarch system}";
        in
        {
          golangci-lint = githubRelease pkgs {
            pname = "golangci-lint";
            inherit (golangciLint) version;
            bin = "golangci-lint";
            url = "https://github.com/golangci/golangci-lint/releases/download/v${golangciLint.version}/golangci-lint-${golangciLint.version}-${platform "-"}.tar.gz";
            sha256 = golangciLint.sha256.${system};
          };

          chart-releaser = githubRelease pkgs {
            pname = "chart-releaser";
            inherit (chartReleaser) version;
            bin = "cr";
            url = "https://github.com/helm/chart-releaser/releases/download/v${chartReleaser.version}/chart-releaser_${chartReleaser.version}_${platform "_"}.tar.gz";
            sha256 = chartReleaser.sha256.${system};
          };
        });

      # One shell per CI job, holding only what that job runs, plus `default`
      # with everything for local development.
      devShells = forEachSupportedSystem ({ pkgs, system }:
        let
          go = (import nixpkgs-go-stable { inherit system; }).go_1_27;
          tools = self.packages.${system};

          mkShell = packages: pkgs.mkShell {
            GOTOOLCHAIN = "local";
            inherit packages;
          };

          # `just helm-publish`
          publish = with pkgs; [ just kubernetes-helm ];
          # `just helm-all`
          package = publish ++ (with pkgs; [ helm-docs yq ]);
          # `just pre-commit`: helm-all, tests, lint and README generation
          pre-commit = package ++ [ go tools.golangci-lint ];
          # `just release`
          release = package ++ [ tools.chart-releaser ];
        in
        {
          publish = mkShell publish;
          package = mkShell package;
          pre-commit = mkShell pre-commit;
          release = mkShell release;

          default = mkShell (pre-commit ++ [ tools.chart-releaser ] ++ (with pkgs; [
            gotools
            ginkgo
            pkgs.nur.repos.goreleaser.goreleaser-pro
            kustomize_4
            mockgen
          ]));
        }
      );
    };
}
