# Mirrors the primary ESP onto the second drive's, so either drive can
# boot on its own. Skipped while the second ESP is not mounted, such as
# after that drive has failed.
#
# An rsync that fails is meant to end the script with its status.
#
# nu-lint-ignore-file: unhandled_external_error

# The launcher's --include-path is what finds the module.
# nu-lint-ignore: nu_parse_error
use argv.nu

# The script takes no arguments; reading them is what takes the
# launcher's variable out of every child's environment.
# nu-lint-ignore: redundant_ignore
argv | ignore

if (mountpoint --quiet /boot-fallback | complete).exit_code != 0 {
    print --stderr "sync-esp: /boot-fallback is not mounted; not mirroring"
    exit 0
}

# FAT stores modification times at two-second resolution. The random
# seed stays per ESP rather than being cloned.
(
    # Deleting what the primary ESP lacks is what makes it a mirror.
    # nu-lint-ignore: dangerous_file_operations
    rsync --recursive --times --modify-window=1 --delete
        --exclude=/loader/random-seed
        /boot/ /boot-fallback/
)
