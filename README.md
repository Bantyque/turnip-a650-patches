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
curl -fsSL https://raw.githubusercontent.com/OWNER/turnip-a650-patches/main/install.sh | bash -s -- prebuilt banty-ultra
```
## Credits

See [`CREDITS.md`](CREDITS.md): the patches come from the Armada project (two of them are marked as written with LLM
assistance), the base is Mesa (MIT), the scripts are MIT. Not affiliated with Armada, Pocknix or Mesa.
Use at your own risk.

Or build it on the console from source (30-90 minutes, close games first):

```bash
curl -fsSL https://raw.githubusercontent.com/OWNER/turnip-a650-patches/main/install.sh | bash -s -- build ultra
```
