# Credits and licenses

- **Mesa / Turnip** is MIT licensed. The driver built here is Mesa with the patches listed below applied.
- **`patches/`** (0001-0034) are taken unchanged from the [Armada](https://github.com/armada-os/armada) project
  (`packages/armada-turnip/patches`), written by its contributors. Armada licenses modifications of bundled software
  under the terms of the software being modified (here: MIT). The notes are in `patches/ARMADA-PATCHES.md`.
  Two of the patches carry LLM-assistance trailers in their headers: `0025` (`Generated-by: LLM`) and
  `0033` (`Assisted-by: LLM`).
- **`patches-pocknix/`** are the two patches that [Pocknix OS](https://github.com/shuuri-labs/pocknix-os) carries for
  its own Turnip snapshot (used with `BASE=pocknix`).
- **The scripts** (`build-turnip.sh`, `install.sh`, the workflow) and the optional autotune tunables step are MIT
  licensed (see `LICENSE`).

This is an unofficial community build. It is not affiliated with or endorsed by Armada, Pocknix or the Mesa project.
