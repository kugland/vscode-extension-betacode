{inputs, ...}: {
  perSystem = {
    pkgs,
    lib,
    system,
    ...
  }: let
    # VS Code is unfree; allow just that one package for the integration tests.
    vscode =
      (import inputs.nixpkgs {
        inherit system;
        config.allowUnfreePredicate = pkg: lib.getName pkg == "vscode";
      }).vscode;

    # The test runner needs the Electron binary, not the `code` CLI wrapper
    # (which detaches and exits 0 immediately). Only the Linux layout is
    # known here; elsewhere the tests fall back to a downloaded VS Code.
    vscodeExecutable =
      lib.optionalString (pkgs.stdenv.hostPlatform.isLinux && lib.meta.availableOn pkgs.stdenv.hostPlatform vscode)
      "${vscode}/lib/vscode/code";
  in {
    devshells.default = {
      packages = with pkgs; [
        nodejs
        typescript-language-server
      ];
      env = lib.optional (vscodeExecutable != "") {
        name = "VSCODE_EXECUTABLE_PATH";
        value = vscodeExecutable;
      };
      commands = [
        {
          help = "Install npm dependencies";
          name = "deps";
          command = "npm ci";
        }
        {
          help = "Compile the extension (tsc)";
          name = "build";
          command = "npm run compile -- \"$@\"";
        }
        {
          help = "Run the VS Code integration tests (Nix VS Code on Linux, downloaded elsewhere)";
          # Not named `test`: that would be shadowed by the shell builtin.
          name = "check";
          command = "npm test";
        }
        {
          help = "Lint the sources (biome)";
          name = "lint";
          command = "npm run lint";
        }
        {
          help = "Package the extension as a .vsix";
          name = "package";
          command = "npm run package";
        }
      ];
    };
  };
}
