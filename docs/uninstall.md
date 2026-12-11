# Removing Linux

Everything here happens in **macOS**. It deletes the two Linux partitions and gives the space back to macOS.

1. Boot macOS and open Terminal.
2. List the partitions:
   ```bash
   diskutil list internal
   ```
   Find the two Linux partitions. They're the ones you created: about 1 GB (ARCHEFI, listed as
   `EFI` or with the name ARCHEFI) and the large `Linux Filesystem` one (ARCHROOT). Note their
   identifiers, e.g. `disk0s3` and `disk0s4`.

   **Do not pick `disk0s1`** (the Mac's EFI), the `Apple_APFS` container, or `BOOTCAMP`.

3. Erase each Linux partition into free space (replace `X` with the numbers you found):
   ```bash
   sudo diskutil eraseVolume free none disk0sX
   ```
4. Give the free space back to macOS:
   ```bash
   sudo diskutil apfs resizeContainer disk0s2 0
   ```
   `0` means "grow to fill all the free space next to it". If there's a Boot Camp partition between macOS and
   the freed space, macOS can't grow past it. The space stays free, which is harmless.

5. Optional: turn Secure Boot back on in Recovery (Cmd+R → Utilities → Startup Security Utility → Full Security).

The Mac's own EFI partition and NVRAM were never changed by this guide, so there's nothing else to clean up.
