{
  config,
  pkgs,
  ...
}:
{
  # ============================================================
  # Lix 包管理器（替代 Nix）
  # ============================================================
  nixpkgs.overlays = [
    (final: prev: {
      inherit (prev.lixPackageSets.latest)
        nixpkgs-review
        nix-eval-jobs
        nix-fast-build
        colmena;
    })
  ];
  nix = {
    package = pkgs.lixPackageSets.latest.lix;

    settings = {
        http-connections = 30;
        connect-timeout = 60;
        max-substitution-jobs = 64;
        http3 = true;
        max-connect-timeout = 120;
        download-attempts = 8;
        stalled-download-timeout = 30;
      experimental-features = [
        "nix-command"
        "flakes"
      ];

      # 保持沙箱开启；relaxed 会削弱构建隔离，不建议作为默认。
      sandbox = true;
      auto-optimise-store = false;
      builders-use-substitutes = true;
      max-jobs = "auto";

      # 保留输出和 derivation，避免回收后重复下载。
      keep-outputs = true;
      keep-derivations = true;

      # ============================================================
      # 国内二进制缓存镜像（substituters）
      # ============================================================
      extra-substituters = [
        "https://mirror.sjtu.edu.cn/nix-channels/store"
        "https://mirrors.nju.edu.cn/nix-channels/store"
        "https://cache.lantian.pub/lantian"
        "https://cache.nixos.org/"
        "https://nix-community.cachix.org/"
      ];

      extra-trusted-public-keys = [
        "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };

    # 保留足够的回滚窗口；3 天会让一次失败升级很快失去旧代。
    gc = {
      automatic = true;
      dates = "Sun 03:00";
      options = "--delete-older-than 14d";
      persistent = true;
    };
  };

  # ============================================================
  # 系统级 nix 工具
  # ============================================================
  environment.systemPackages = with pkgs; [
    nixfmt-tree
    nix-diff
    nix-tree

    (writeShellScriptBin "clean-nixos" ''
      set -euo pipefail

      echo "=== Cleaning user-level generations ==="
      ${config.nix.package}/bin/nix-env --delete-generations old

      echo "=== Cleaning system-level generations ==="
      doas ${config.nix.package}/bin/nix-env \
        --profile /nix/var/nix/profiles/system --delete-generations old

      echo "=== Running garbage collection ==="
      doas ${config.nix.package}/bin/nix-collect-garbage -d

      echo "=== Optimizing Nix store ==="
      doas ${config.nix.package}/bin/nix-store --optimize

      echo "=== Updating bootloader entries ==="
      doas nixos-rebuild boot --flake /etc/nixos#NCastleSurvivor

      echo "=== System cleanup and boot update completed! ==="
    '')
  ];
}
