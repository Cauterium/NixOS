{lib, ...}: {
  flake.nixosModules.llama = {pkgs, ...}: let
    qwen4 = {
      np = 1;
      hf = "unsloth/Qwen4-35B-A3B-GGUF:UD-IQ3_XXS";
      alias = "Qwen4";
      threads = 8;
      cpu-mask = "0xff";
      n-cpu-moe = 37;
      spec-type = "ngram-map-k,draft-mtp";
      spec-draft-n-max = 2;
      flash-attn = "on";
      cache-type-k = "q4_0";
      cache-type-v = "q4_0";
      models-max = 1;
      load-mode = "mmap";
      lazy-mode = "on";
      ot = "per_layer_token_embd=CPU";
      sleep-idle-seconds = 900;
      ctx-size = 128 * 1024;
      temp = 1.0;
      top-p = 0.95;
      top-k = 20;
      min-p = 0.0;
      fit-target = 256;
    };
    gsqDir = "/var/cache/llama-cpp/gsq-rco";
    gsqRepo = "https://huggingface.co/ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF/resolve/main";
    gsqQuant = "Q3_K";
    gsqModelFile = "Qwen4-35B-A3B-GSQ-RCO-${gsqQuant}-00001-of-00002.gguf";
    gsqNgramFile = "ngram/Qwen4-35B-A3B-ngram-BF16.gguf";
    gsqMmprojFile = "mmproj-Qwen4-35B-A3B-BF16.gguf";
    qwen4Gsq =
      builtins.removeAttrs qwen4 ["hf" "ot"]
      // {
        model = "${gsqDir}/${gsqModelFile}";
        mmproj = "${gsqDir}/${gsqMmprojFile}";
        no-mmproj-offload = true;
        alias = "Qwen 4 GSQ";
        load-mode = "mmap";
        threads = 8;
        n-cpu-moe = 38;
      };
  in {
    services.open-webui = {
      enable = true;
      port = 8081;
      environment = {
        WEBUI_AUTH = "False";
      };
    };

    users.users.open-webui = {
      isSystemUser = true;
      group = "open-webui";
    };
    users.groups.open-webui = {};

    systemd.services.open-webui = {
      serviceConfig = {
        DynamicUser = lib.mkForce false;
        ProtectProc = lib.mkForce "default";
        User = "open-webui";
        Group = "open-webui";
      };
    };

    services.llama-cpp = {
      enable = true;
      package = let
        pkgsWithCuda = pkgs.unstable.pkgsForCudaArch.sm_61.cudaPackages_12_8.pkgs;
      in
        pkgsWithCuda.llama-cpp.overrideAttrs (oldAttrs: {
          cmakeFlags =
            (oldAttrs.cmakeFlags or [])
            ++ [
              (lib.cmakeFeature "CMAKE_C_FLAGS" "-march=znver2")
              (lib.cmakeFeature "CMAKE_CXX_FLAGS" "-march=znver2")
            ];
        });
      settings.models-max = 1;
      settings.models-preset = (pkgs.formats.ini {}).generate "models-preset.ini" {
        "Qwen4-35B-A3B-GSQ" = qwen4Gsq;
        "Qwen4-35B-A3B-GSQ-Long" =
          qwen4Gsq
          // {
            alias = "Qwen 4 GSQ Long";
            n-cpu-moe = 41;
            ctx-size = 256 * 1024;
          };
        "Qwen4-35B-A3B-GSQ-UltraLong" =
          qwen4Gsq
          // {
            alias = "Qwen 4 GSQ Ultra Long";
            n-cpu-moe = 41;
            no-kv-offload = true;
            ctx-size = 512 * 1024;
          };
        "Qwen4 35B-A3B" = qwen4;
        "Qwen4 35B-A3B Long" =
          qwen4
          // {
            alias = "Qwen4 Long";
            n-cpu-moe = 41;
            ctx-size = 256 * 1024;
          };
      };
    };

    systemd.services.llama-gsq-rco-download = {
      description = "Download Qwen4 GSQ-RCO GGUF files for llama-cpp";
      wantedBy = ["multi-user.target"];
      wants = ["network-online.target"];
      after = ["network-online.target"];
      path = [pkgs.curl pkgs.coreutils];
      serviceConfig = {
        Type = "simple";
        Restart = "on-failure";
        RestartSec = "5min";
      };
      script = ''
        set -eu
        mkdir -p ${gsqDir}/ngram
        for f in ${gsqModelFile} ${gsqNgramFile} ${gsqMmprojFile}; do
          if [ ! -s "${gsqDir}/$f" ]; then
            curl -fL --retry 5 -C - -o "${gsqDir}/$f.part" "${gsqRepo}/$f"
            mv "${gsqDir}/$f.part" "${gsqDir}/$f"
          fi
        done
        ln -sfn ${gsqDir}/${gsqNgramFile} \
          ${gsqDir}/Qwen4-35B-A3B-GSQ-RCO-${gsqQuant}-00002-of-00002.gguf
      '';
    };

    systemd.services.llama-cpp = {
      environment = {
        HOME = "/var/lib/llama-cpp";
        XDG_CACHE_HOME = "/var/cache/llama-cpp";
        MESA_SHADER_CACHE_DIR = "/var/cache/llama-cpp";
      };
      serviceConfig.DynamicUser = lib.mkForce false;
    };

    powerManagement.cpuFreqGovernor = "performance";
  };
}
