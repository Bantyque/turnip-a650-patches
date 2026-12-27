Put your own Mesa patches here (files ending in .patch, applied last, in name order).
To turn a Mesa commit into such a file, in a clone of Mesa:
    git format-patch -1 <commit-sha> -o /path/to/rp5-turnip/patches-extra/
The patch has to apply to the Mesa snapshot the build uses (BASE=armada or BASE=pocknix);
DRY_RUN=1 ./build-turnip.sh tells you whether it does.
