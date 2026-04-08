# Nex-Experience CTF ISO

This folder contains the build system and artifacts for a **Debian-based CTF ISO/VM** (“Nex-Experience”).

## Structure

- `build/`: ISO builder (and cached inputs)
  - `build/build.sh`: main build script
  - `build/debian-13.4.0-amd64-netinst.iso`: upstream Debian installer ISO (cached)
  - `build/isohdpfx.bin`: extracted isohybrid MBR template (cached)
- `config/`: build/config inputs (e.g. `iso_config`)
- `docs/`: project documentation
- `work/`: working directory created during builds (safe to delete; auto-recreated)
- `output/`: final build artifacts (the custom ISO lands here)
- `assets/`: images for documentation/UI (e.g. `assets/nex-experience.png`)
- `scripts/`: reserved for helper scripts (currently empty)

## Build

Run the builder from the `build/` directory:

```bash
cd build
chmod +x build.sh
./build.sh
```

The output ISO will be written to:

- `output/Nex-Experience-CTF-Debian12.iso`

## Run (QEMU)

```bash
qemu-system-x86_64 -cdrom "output/Nex-Experience-CTF-Debian12.iso" -m 2048
```

## Credentials (inside the VM)

- `nexus / nexuspass123`
- Rabbit hole user: `prime / prime123`

## Notes

- `work/` is a build workdir and is regenerated on each run.
- More details live in `docs/README.md`.

