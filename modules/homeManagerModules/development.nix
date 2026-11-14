{...}: {
  flake.homeManagerModules.development = {
    pkgs,
    lib,
    config,
    ...
  }: {
    options = {
      development.vscode.additional-extensions = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [];
        description = "Additional VSCode extensions to install.";
      };
    };

    config = {
      home.packages = with pkgs; [
        # jetbrains.pycharm
        python3
        cmake
        libgcc
        gcc

        bacon
        cargo
        cargo-flamegraph
        clippy
        rustc
        rustfmt
        # jetbrains.rust-rover

        eclipses.eclipse-platform
        jdk21
      ];

      programs.vscode = {
        enable = true;
        package = pkgs.vscode.overrideAttrs (old: {
          # ln: target 'resources/app/node_modules/@vscode/ripgrep/bin/rg': No such file or directory
          postPatch =
            builtins.replaceStrings
            ["resources/app/node_modules/@vscode/ripgrep/bin/rg"]
            ["resources/app/node_modules/@vscode/ripgrep-universal/bin/linux-x64/rg"]
            old.postPatch;
        });
        profiles.default.extensions = with pkgs.vscode-extensions;
          [
            arrterian.nix-env-selector
            enkia.tokyo-night
            github.copilot
            jnoortheen.nix-ide
            llvm-vs-code-extensions.vscode-clangd
            ms-vscode-remote.remote-ssh-edit
            ms-vscode.remote-explorer
            rust-lang.rust-analyzer
            usernamehw.errorlens
          ]
          ++ config.development.vscode.additional-extensions;
      };
    };
  };
}
