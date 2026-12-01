let
  inherit (builtins.fromJSON (builtins.readFile ../package.json)) version;
in {
  perSystem = {
    pkgs,
    config,
    ...
  }: let
    inherit (pkgs) lib;

    # The extension has no runtime `dependencies` (it only imports `vscode`),
    # so the build needs no node_modules: esbuild bundles src/extension.ts into
    # out/extension.js (with `vscode` left external). That means there is
    # no npmDepsHash to keep in sync, and package.json/package-lock.json can
    # change freely without touching Nix. Typechecking is left to `npm run
    # compile` in the dev shell.
    vsix = pkgs.stdenvNoCC.mkDerivation {
      pname = "betacode-vsix";
      inherit version;
      src = lib.cleanSource ../.;

      nativeBuildInputs = [pkgs.esbuild pkgs.jq pkgs.vsce];

      # vsce insists on running `vscode:prepublish` (which shells out to npm),
      # but the buildPhase below already produced the output it would build.
      postPatch = ''
        jq 'del(.scripts["vscode:prepublish"])' package.json > package.json.new
        mv package.json.new package.json
      '';

      buildPhase = ''
        runHook preBuild
        rm -rf out
        esbuild src/extension.ts \
          --bundle \
          --outfile=out/extension.js \
          --format=cjs \
          --platform=node \
          --target=es2020 \
          --external:vscode
        vsce package --no-dependencies --out betacode-${version}.vsix
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        install -Dm644 betacode-${version}.vsix $out/betacode-${version}.vsix
        runHook postInstall
      '';
    };
  in {
    # Derives `overlays.default` from these attrs (flake-parts easyOverlay).
    overlayAttrs = {
      vscode-betacode = config.packages.betacode;
    };

    packages = {
      # Unpacked into the layout home-manager's `programs.vscode.extensions`
      # (and `vscode-with-extensions`) expects.
      betacode = pkgs.vscode-utils.buildVscodeExtension {
        pname = "betacode";
        inherit version;
        src = "${vsix}/betacode-${version}.vsix";
        vscodeExtPublisher = "kugland";
        vscodeExtName = "betacode";
        vscodeExtUniqueId = "kugland.betacode";
        meta = with lib; {
          description = "Type polytonic Greek into VS Code";
          homepage = "https://github.com/kugland/vscode-extension-betacode";
          license = licenses.gpl3;
          maintainers = [maintainers.kugland];
          platforms = platforms.all;
        };
      };
      inherit vsix;
      default = config.packages.betacode;
    };
    legacyPackages = {
      betacode = config.packages.betacode;
      vsix = config.packages.vsix;
      default = config.packages.default;
    };
  };
}
