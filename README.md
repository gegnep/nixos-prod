# nixos-prod

NixOS flake for my homelab and VPS fleet.

## Hosts

| Host | Machine | Role |
|------|---------|------|
| **homelab** | Ryzen 5 3600, 64 GB, 2× R9700 + Arc A310 | DNS, dashboards, git, inference (llama.cpp/ROCm, Radiance, Maya), Unsloth Studio, tinyfish-search, printcam, Factorio (currently off), backups, build farm. |
| **sidecar** | Ryzen 3 3100, RTX 3060 | Open WebUI, openai-oauth, small models (llama.cpp/CUDA). |
| **outpost** | Core i7-6700K, GTX 970, 2× 4 TB raid1 (SMR) | Offsite: restic target (homelab + dad-pc), Immich, direct B2 backups, tailnet exit node + subnet router for my parents' LAN. |
| **ovh** | OVH VPS (x86_64, BIOS/GRUB) | Public edge: per-vhost ACME for `*.pengeg.com`, rustypaste, mcp-nixos, ntfy proxy, cam. |
| **oracle** | Oracle Cloud A1 (aarch64) | Monifactory server. Builds on-target. |

One `mkHost` call in `flake.nix` + `hosts/<name>/{default.nix, disko.nix, hardware-configuration.nix}`. `default.nix` enables `mySystem.*`.

## Options

<details>
<summary>Click to expand</summary>

```text
mySystem
├── notify             { url topic }                                          # _lib/notify.nix
├── proxy                                                                     # _lib/proxy.nix
│   ├── domain                         # homelab | pengeg.com
│   ├── tls / acmeEmail                # ACME on ovh; plain http on homelab
│   ├── vhosts.<key>                   # sub, upstream | rawConfig, dashboard { name description path group }
│   └── externalTiles.<key>            # tiles for services proxied elsewhere
├── network            { uplink tailscale.exitNode }
├── power              { ignorePowerKey }
├── homelabCache.enable                # substitute from Harmonia over tailnet
├── colmenaTarget.enable               # root deploys, key-only, tailnet
├── hardware
│   ├── amd            { enable lactGpus }                                    # rocm, LACT fan curve per card
│   ├── intel.enable
│   └── nvidia.enable                  # open driver + container toolkit
├── backup.mountPoint                  # raid1 mirror (homelab /backup, outpost /data); scrubbed wherever mounted
├── storage            { snapshots nfs scrub }.enable                         # btrbk, NFS export, monthly scrub
└── services
    ├── caddy          { enable environmentFile }
    ├── homepage       { enable port }
    ├── pihole         { enable image timezone upstreams webPort }
    ├── ntfy           { enable port baseUrl }
    ├── beszel
    │   ├── hub        { enable port }
    │   └── agent      { enable nvidia amd intel smart containers }
    ├── inference      { enable acceleration cudaArchitectures port listenAddress macros settings }   # llama-swap + llama.cpp, ai CLI
    │   ├── radiance   { enable image port }                                  # image by digest (pins.json)
    │   └── maya       { enable gpus port }                                   # owned ROCm image, commit (pins.json)
    ├── open-webui     { enable port openaiConnections }
    ├── openai-oauth   { enable port }                                        # codex OAuth → openai-compatible, loopback
    ├── tinyfish-search { enable port listenAddresses tokenSecrets }          # search/fetch shim for Open WebUI
    ├── unsloth        { enable acceleration image port version studioRef autoStart }   # owned image (pins.json)
    ├── printcam       { enable port stream cameraHost connect collector edge }         # go2rtc, Prusa Connect, telemetry; edge on ovh
    ├── cgit           { enable repoDir sshUser package highlightStyle }
    ├── atuin          { enable port openRegistration }
    ├── syncthing      { enable guiPort dataDir lanSync }
    ├── immich         { enable port mediaLocation }                          # tailnet-only photos (outpost)
    ├── factorio       { enable port admins username mods }
    ├── monifactory    { enable image packVersion forgeVersion port memory players mods }
    ├── rustypaste     { enable port url maxContentLength }
    ├── mcp-nixos      { enable port package funnel }
    ├── fail2ban       { enable caddyAuth }
    ├── smartd.enable
    ├── buildServer.enable                                                    # harmonia + nixremote
    ├── flake-builder  { enable repoUrl localPath hosts extraSubstituters onCalendar issueRepo issueLabels }
    ├── restic         { enable paths exclude }                               # → B2
    ├── resticServer   { enable port tailnetAddress dataDir retention clients pruneOnCalendar }
    ├── resticClient   { enable server paths exclude oneFileSystem onCalendar }   # → a resticServer (homelab; outpost for homelab itself)
    └── unifi-backup   { enable host remotePath localPath onCalendar }
```

</details>

## Layout

<details>
<summary>Click to expand</summary>

```text
.
├── flake.nix / flake.lock             # nixosConfigurations + colmena hive from one module list
├── pins.json                          # versions outside nixpkgs (see Deployment)
├── hosts/
│   ├── homelab/                       # + factorio.nix; disko: NVMe + 2×2 TB raid1 → /backup
│   ├── sidecar/                       # disko: NVMe, nodatacow @models/@containers
│   ├── outpost/                       # disko: NVMe + 2×4 TB raid1 → /data
│   ├── ovh/                           # BIOS/GRUB
│   └── oracle/                        # + monifactory.nix; aarch64
├── secrets/<host>.yaml                # sops (age)
├── containers/
│   ├── unsloth/                       # Containerfile{,.rocm}, entrypoint, rocm gemm patch
│   └── maya/                          # ROCm 7.2.1 toolchain; entrypoint fetches Maya by commit
├── pkgs/
│   ├── openai-oauth/                  # ChatGPT OAuth → OpenAI-compatible proxy (node)
│   └── update-pins/                   # nix run .#update-pins
└── modules/
    ├── nixos/
    │   ├── default.nix                # auto-importer
    │   ├── sops.nix                   # defaultSopsFile + shared secrets
    │   ├── _lib/                      # notify.nix (mkFailureUnit), proxy.nix (vhost registry)
    │   ├── core/                      # boot, networking, nix (lix, nh), users, virtualisation (podman),
    │   │                              #   power, pki, colmena-target, homelab-cache
    │   ├── hardware/                  # amd, graphics (intel), nvidia
    │   ├── storage/                   # options, filesystems, btrbk, restic{,-server,-client},
    │   │                              #   unifi-backup, scrub, nfs
    │   ├── services/
    │   │   ├── cgit/                  # + catppuccin css
    │   │   ├── inference/             # inference.nix (llama-swap), radiance.nix, maya.nix,
    │   │   │                          #   ai.sh, engine-shim.sh
    │   │   ├── printcam/              # printcam.nix, collector.py, index.html
    │   │   ├── rustypaste/            # + landing page
    │   │   └── *.nix                  # one file per service (see Options)
    │   └── web/                       # caddy.nix, homepage.nix: the only registry readers
    └── home/                          # nvim (nvf) + zsh from the desktop flake
```

</details>

- **Auto-import**: every `*.nix` under `modules/nixos/` loads on all hosts (`_`-prefixed and nested `default.nix` skipped; `_lib/` imported explicitly).
- **Proxy & alerts**: services declare `proxy.vhosts.<key>` (read only by `caddy.nix` and `homepage.nix`); `mkFailureUnit` wires `onFailure` POSTs to `notify.url`.
- **Names**: `.homelab` (`home dns ai sloth stats git ntfy atuin sync llm llm-sidecar cam radiance maya`); `.pengeg.com` (`p mcp ntfy cam`).
- **Direct tailnet ports**: Harmonia `:5000`, restic REST `:8010`, llama-swap `:8180`, tinyfish-search `:8111`, Immich `:2283` (outpost), ntfy `:2586`, Monifactory `:25565` (oracle).

## Models

llama-swap (`:8180`, OpenAI `/v1` + Anthropic `/v1/messages`) hot-reloads per-model YAMLs from `/var/lib/llama-swap/models.d`, managed via `ai`:

```sh
ai                                                                   # interactive gum menu
ai st | ls | up ID | down [ID] | logs [ID] | bench ID                # state and control
ai pull [--engine E] REPO [GLOB]                                     # pre-download weights
ai add ID --from REPO:GLOB [--engine llama|radiance] [-- ARGS]       # pull weights, register
ai add ID --engine maya --from Maya-S24 [-- --context 65536]         # compile + pack, register
ai maya-setup QUANT | maya-bench QUANT                               # re-run Maya setup / bench
ai edit ID | rm ID [--purge] | train on|off|st                       # train: Studio takes the GPUs
```

- One model holds the GPUs at a time.
- Radiance (`radiance.homelab`) and Maya (`maya.homelab`) run as podman units (`radiance@`, `maya@`) via an engine shim, polkit-scoped to `llama-swap`.
- Re-downloadable weights/cache live in `/var/lib/models/cache/` (nodatacow, unbacked).

## Inputs

[home-manager](https://github.com/nix-community/home-manager) · [nvf](https://github.com/notashelf/nvf) · [disko](https://github.com/nix-community/disko) · [sops-nix](https://github.com/Mic92/sops-nix) · [colmena](https://github.com/nix-community/colmena) · [catppuccin/nix](https://github.com/catppuccin/nix) · [nixpkgs-mcp](https://github.com/NixOS/nixpkgs/tree/02c087f3fe673c9e317f206a627cb6b910336dbe) (pinned rev for `mcp-nixos`) · [gegnep/nixos](https://github.com/gegnep/nixos) (`flake = false`, home modules by store path)

## Deployment

[Colmena](https://colmena.cli.rs) over tailnet as root (key-only); sops decrypts on-host.

```sh
colmena build                                   # eval + build every host, nothing activates
colmena apply --on sidecar,outpost,ovh,oracle   # push over tailnet, activate
colmena apply-local --sudo                      # homelab itself (never SSH-to-self)
```

### Updates

```sh
nix flake update                           # nixpkgs + inputs → flake.lock
nix run .#update-pins [NAME...]            # pins.json → latest upstream (default: every non-null pin)
colmena build                              # then apply as above
```

| Pin | Source | After apply |
|-----|--------|-------------|
| `unsloth` | PyPI version + studio tag | Image rebuilds on next `ai train on` (~10 min, `journalctl -fu unsloth-image`). |
| `radiance` | Docker Hub `latest` digest | `radiance-image` pulls at deploy, non-blocking. |
| `maya` | git tag + commit | `maya-resetup` runs at deploy (non-blocking) for served quants; `ai maya-setup QUANT` only for new args or unrecorded quants. |
| `pihole` | Docker Hub release tag | Container restarts on switch. |
| Base images | `FROM` in `containers/*/Containerfile*` | Hand-bumped. Any edit retags and rebuilds. |

Old images: `sudo podman image prune -f`. Never `podman system prune` (kills the uv cache mount).

## Automation

- **flake-builder** (homelab): nightly bumps `gegnep/nixos`'s `flake.lock`, builds `blackbox`, `nixpad`, and `theseus`, pushes only if all succeed, and keeps them as gcroots.
- **Harmonia**: serves closures to the rest of the fleet (`fallback = true`); `nixremote` takes offloaded builds from `nixpad` over `ssh-ng`.
- **Nightly Claude scan**: triages build failures and files deprecation issues on `gegnep/nixos` (checked against locked revs via `mcp-nixos`).

## Backups

| Layer | What | Where |
|-------|------|-------|
| btrbk | `@home`, `@var-lib` every 4 h | homelab raid1 mirror |
| restic (homelab) | `/home`, `/var/lib`, `/backup/restic` (client repos) | B2 |
| unifi-backup | UCG `.unf` | `/var/lib` (then the layers above) |
| restic REST (homelab) | blackbox, nixpad, ovh, sidecar, oracle | homelab mirror (append-only) |
| restic → outpost | what homelab B2 gets, client repos included (05:00 UTC) | outpost raid1 (append-only, pruned there 02:00) |
| restic REST (outpost) | homelab, dad-pc (custom retention) | outpost raid1 (append-only) |
| restic (outpost) | `/data/immich` (no thumbs/encoded-video), `/data/restic` (excl. homelab) | outpost B2 bucket (03:00) |

Client timers avoid the 02:00 prune and 03:00 B2 window. `/var/lib/models/gguf/` goes to B2 + outpost; `/var/lib/models/cache/` is excluded everywhere.

## Secrets

sops-nix + age (`.sops.yaml`): `secrets/<host>.yaml` encrypted to host + user key. Service secrets live in their module; shared ones in `modules/nixos/sops.nix`.

---
*portions of this configuration were developed in collaboration with a myriad of AI agents; AI suggestions should never replace your own understanding of your system*
