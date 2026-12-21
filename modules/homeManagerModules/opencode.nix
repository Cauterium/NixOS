{...}: {
  flake.homeManagerModules.opencode = {
    programs.opencode = {
      enable = true;
      settings = {
        provider = {
          "llama.cpp" = {
            npm = "@ai-sdk/openai-compatible";
            name = "LLaMA Local";
            options.baseURL = "http://127.0.0.1:8080/v1";
            models = {
              "Qwen4-35B-A3B-GSQ" = {
                name = "Qwen4-35B-A3B-GSQ";
                # Must match ctx-size in nixosModules/llama.nix
                limit = {
                  context = 128 * 1024;
                  output = 32 * 1024;
                };
              };

              "Qwen4-35B-A3B-GSQ-Long" = {
                name = "Qwen4-35B-A3B-GSQ-Long";
                # Must match ctx-size in nixosModules/llama.nix
                limit = {
                  context = 256 * 1024;
                  output = 32 * 1024;
                };
              };

              "Qwen4-35B-A3B-GSQ-UltraLong" = {
                name = "Qwen4-35B-A3B-GSQ-UltraLong";
                # Must match ctx-size in nixosModules/llama.nix
                limit = {
                  context = 512 * 1024;
                  output = 32 * 1024;
                };
              };

              "Qwen4 35B-A3B" = {
                name = "Qwen4 35B-A3B";
                # Must match ctx-size in nixosModules/llama.nix
                limit = {
                  context = 128 * 1024;
                  output = 32 * 1024;
                };
              };
              "Qwen4 35B-A3B Long" = {
                name = "Qwen4 35B-A3B Long";
                # Must match ctx-size in nixosModules/llama.nix
                limit = {
                  context = 256 * 1024;
                  output = 32 * 1024;
                };
              };
            };
          };
        };
      };
    };
  };
}
