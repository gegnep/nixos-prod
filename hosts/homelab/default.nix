{ inputs, config, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    ./factorio.nix
    ../../modules/nixos
  ];

  networking.hostName = "homelab";
  services.tailscale.port = 41651;

  boot = {
    binfmt.emulatedSystems = [ "aarch64-linux" ];
    loader.systemd-boot.memtest86.enable = true;
  };

  powerManagement.cpuFreqGovernor = "performance";

  system.stateVersion = "26.05";

  environment.systemPackages = [ inputs.colmena.packages.x86_64-linux.colmena ];

  mySystem = {
    backup.mountPoint = "/backup";
    power.ignorePowerKey = true;

    storage = {
      snapshots.enable = true;
      nfs.enable = true;
      scrub.enable = true;
    };

    network = {
      uplink = "enp12s0";
      tailscale.exitNode = true;
    };

    hardware = {
      nvidia.enable = false;
      amd = {
        enable = true;
        lactGpus = [
          "1002:7551-148C:2443-0000:13:00.0" # PCIE1
          "1002:7551-1849:5413-0000:16:00.0" # PCIE3

        ];
      };
      intel.enable = true;
    };

    # Open WebUI runs on sidecar; Caddy and the *.homelab wildcard stay here.
    proxy.vhosts.open-webui = {
      sub = "ai";
      upstream = "sidecar:3010";
      dashboard = {
        name = "Open WebUI";
        description = "Chat frontend (sidecar)";
      };
    };
    # sidecar's llama-swap UI; homelab's own registers as llm.homelab.
    proxy.vhosts.llm-sidecar = {
      sub = "llm-sidecar";
      upstream = "sidecar:8180";
      dashboard = {
        name = "llama-swap (sidecar)";
        description = "Small models, RTX 3060";
        path = "/ui/";
      };
    };

    proxy.externalTiles = {
      rustypaste = {
        name = "rustypaste";
        description = "Pastebin";
        href = "https://p.pengeg.com";
        group = "Public";
      };
      immich = {
        name = "Immich";
        description = "Photos";
        href = "http://outpost:2283";
      };
      ntfy = {
        name = "ntfy";
        description = "Alerts (web UI)";
        href = "https://ntfy.pengeg.com";
        group = "Public";
      };
      printcam = {
        name = "Core One+ (Gen2) Camera";
        description = "Live view (auth)";
        href = "https://cam.pengeg.com";
        group = "Public";
      };
    };

    services = {
      smartd.enable = true;
      atuin = {
        enable = true;
        openRegistration = true;
      };
      buildServer.enable = true;
      flake-builder = {
        enable = true;
        hosts = [
          "blackbox"
          "nixpad"
          "theseus"
        ];
      };
      restic.enable = true;
      resticServer = {
        enable = true;
        port = 8010;
        tailnetAddress = "100.68.176.20";
        clients = [
          "blackbox"
          "nixpad"
          "ovh"
          "sidecar"
          "oracle"
        ];
      };
      unifi-backup.enable = true;
      # Second offsite copy of exactly what B2 gets (client repos included), on
      # outpost's raid1. After the 02:00 prune and the 03:00 B2 window, before
      # the clients' 23:00 push.
      resticClient = {
        enable = true;
        server = "outpost";
        paths = config.services.restic.backups.b2.paths;
        exclude = config.services.restic.backups.b2.exclude;
        oneFileSystem = false; # /var/lib/models/gguf is its own subvolume, like B2
        onCalendar = "05:00 UTC";
      };

      homepage.enable = true;
      caddy.enable = true;
      pihole.enable = true;
      syncthing.enable = true;
      cgit.enable = true;
      ntfy = {
        enable = true;
        baseUrl = "https://ntfy.pengeg.com";
      };
      beszel = {
        hub.enable = true;
        agent = {
          enable = true;
          amd = true;
          intel = true;
          smart = true;
          containers = true;
        };
      };
      printcam = {
        enable = true;
        cameraHost = "10.0.0.242"; # Buddy3D Cam
        collector.printerHost = "10.0.0.180"; # Core One+ (PrusaLink + UDP metrics)
        collector.metricsSources = [
          "10.0.0.36"
          "10.0.0.180"
        ]; # eth + wifi
      };

      # Front door for coding agents and the big models. llama.cpp's default
      # -sm layer spreads a model over both R9700s; -sm none -mg N pins one.
      inference = {
        enable = true;
        settings.includeAliasesInList = true;
        acceleration = "rocm";
        # Tensor parallel over both cards; `ai add --engine radiance`.
        radiance.enable = true;
        # GLM-5.3-Flash, layer split with a pinned RAM tier; `ai add --engine maya`.
        maya.enable = true;
      };
      unsloth = {
        enable = true;
        acceleration = "rocm";
        port = 3000;
        autoStart = false; # on demand: `ai train on|off` swaps it with llama-swap
      };
      tinyfish-search = {
        enable = true;
        listenAddresses = [
          "127.0.0.1"
          "100.68.176.20"
        ];
        tokenSecrets = [
          "owui-search-token"
          "twitch-bot-search-token"
        ];
      };
      mcp-nixos.enable = false;
    };
  };
}
