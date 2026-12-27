# Banty Turnip

An unofficial, experimental build of the **Mesa Turnip** Vulkan driver for the **Retroid Pocket 5** (Snapdragon 865,
Adreno 650) running **Pocknix OS**. It is Mesa plus a set of Adreno 650 fixes and optimizations collected from the
[Armada](https://github.com/armada-os/armada) project, packaged as an extra driver you can pick per game in
Pocknix Control. The system driver is not touched, so you can switch back at any time.

> Tested only on a Retroid Pocket 5 with Pocknix OS. In Skyrim it gave about 2-3 FPS more and slightly smoother frame
> times than the system driver; in games that already ran well I could not see a difference. Do not expect miracles.

## What is inside

| Patch set | Patches | What it is for |
|---|---|---|
| `a650` | 0030-0034 | 8-bit storage on A650, descriptor fixes for vkd3d-proton (D3D12) games, GPU hang and UBWC fixes |
| `max` | `a650` + 0010, 0025 | + autotune tweak, + skip cache flushes of host-coherent memory |
| `ultra` | `max` + 0019 | + speculatable descriptor loads (D3D12 games were up to ~10% slower without it) |
| `ultra+ubwc` | `ultra` + 0011, 0012 | + mutable UBWC (`TU_Z_MUTABLE=2`, "Keep Images Compressed") |
| `armada` | all 24 | Armada's complete series |

Details of every patch are in [`patches/ARMADA-PATCHES.md`](patches/ARMADA-PATCHES.md). Patches are applied to a
**pinned Mesa snapshot** (see `build-turnip.sh`), because they only apply to the code they were written against.
Use `BASE=custom MESA_SHA=... MESA_SHA256=...` to try another snapshot; `DRY_RUN=1` tells you whether the patches
still apply.

## Install

Prebuilt driver from the latest release (no compiling):

```bash
curl -fsSL https://raw.githubusercontent.com/OWNER/banty-turnip/main/install.sh | bash -s -- prebuilt banty-ultra
```

Or build it on the console from source (30-90 minutes, close games first):

```bash
curl -fsSL https://raw.githubusercontent.com/OWNER/banty-turnip/main/install.sh | bash -s -- build ultra
```

(Read `install.sh` before piping a script into a shell.) Then open **Pocknix Control -> the game -> Mesa Version** and
pick "Banty Turnip (...)". Remove it with `rm -rf ~/.local/share/pocknix/turnip/<name>`.

Manual build with options: `PATCH_SET=ultra OPT=O3 NAME=my-turnip ./build-turnip.sh` (see the header of
`build-turnip.sh`). `DRY_RUN=1 ./build-turnip.sh` only checks that the patches apply.

## Tunables

Every build can read a few autotune thresholds from environment variables or from `~/.config/banty-turnip.conf`
(`NAME=value` per line). Unset, the driver behaves exactly like the source it was built from:
`TU_AUTOTUNE_BW_MULT`, `TU_AUTOTUNE_SMALL_RP`, `TU_AUTOTUNE_BIG_GMEM_DC`. The values in effect are printed to the
Proton log (`PROTON_LOG=1`, look for `banty-turnip:`). In my tests the defaults were best.

## GitHub Actions

`.github/workflows/build-turnip.yml` builds several variants on free ARM runners. Push a tag (`v0.1.0`) or run it
manually; tagged runs publish the zips as release assets, which is what `install.sh prebuilt` downloads.

## Credits

See [`CREDITS.md`](CREDITS.md): the patches come from the Armada project (two of them are marked as written with LLM
assistance), the base is Mesa (MIT), the scripts are MIT. Not affiliated with Armada, Pocknix or Mesa.
Use at your own risk.
