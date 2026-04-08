# Challenge Modules

This folder lets you add/remove vulnerable challenge blocks without editing `build/build.sh`.

## Layout

- `enabled.list`: ordered list of challenge scripts to run during install
- `scripts/*.sh`: challenge modules executed inside target VM during setup

## How it works

During build, the entire `challenges/` directory is copied into installer media under:

- `/cdrom/preseed/challenges`

During post-install setup, `chroot_setup.sh` reads:

- `/cdrom/preseed/challenges/enabled.list`

and executes each listed script from:

- `/cdrom/preseed/challenges/scripts/<name>.sh`

## Add a new challenge

1. Create a script in `challenges/scripts/`, for example:
   - `02_world_writable_backup.sh`
2. Make it idempotent where possible (safe if re-run).
3. Add that filename to `enabled.list` (one per line).
4. Rebuild the ISO.

## Disable a challenge

- Remove it from `enabled.list` or comment it out with `#`.

