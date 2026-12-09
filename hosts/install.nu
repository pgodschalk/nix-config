#!/usr/bin/env nu

# The Install of a NixOS host, from a rescue system that accepts root
# logins over SSH, such as Hetzner's. Wipes the host's drives: kexec
# into a NixOS installer, partition with disko, install with a build on
# the host, add UEFI entries behind network boot, reboot. Run from the
# repository root, with the rescue system booted:
#
#   hosts/install.nu <host> 'op://<disk passphrase>' 'op://<password>'
#
# The address and the drives come from the host's configuration
# (my.host.uplink, my.host.disks); the 1Password references are the disk
# passphrase and patrick's password for sudo and the console.
#
# A failing command is meant to abort the Install: main's catch reports
# its message alone and its finally removes the secrets, so no step
# wraps its own and no error carries a source label.
#
# nu-lint-ignore-file: unhandled_external_error, catch_builtin_error_try
# nu-lint-ignore-file: add_label_to_error

# The Install carries the disk passphrase and both host keys, and
# LogLevel=ERROR hides OpenSSH's warning on a classical key exchange,
# so only post-quantum hybrids are offered: a server without one fails
# the Install instead of downgrading it.
const KEX = "KexAlgorithms=mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com"

# The installer's host key is throwaway, as nixos-anywhere treats it.
def --wrapped on-target [
    host: string # The address of the host
    ...command: string # What to run there
]: [nothing -> string, string -> string] {
    (
        $in
        | ssh -o UserKnownHostsFile=/dev/null
            -o StrictHostKeyChecking=no -o LogLevel=ERROR -o $KEX
            $"root@($host)" ...$command
    )
}

def known-host [host: string, pub: path]: nothing -> string {
    let key = open --raw $pub | split row " " | first 2 | str join " "
    $"($host) ($key)"
}

# Installs NixOS on <host> over its rescue system.
# nu-lint-ignore: max_positional_params
def main [
    name: string # A host under hosts/
    disk_ref: string # op:// reference to the disk passphrase
    password_ref: string # op:// reference to patrick's password
]: nothing -> nothing {
    let refs = [$disk_ref $password_ref]
    if not ($refs | all { str starts-with op:// }) {
        print --stderr (
            "usage: hosts/install.nu <host> 'op://<disk passphrase>'"
            + " 'op://<password>'"
        )
        exit 64
    }
    let here = $"hosts/($name)"
    if not ($"($here)/default.nix" | path exists) {
        print --stderr (
            $"install: no ($here)/default.nix;"
            + " run from the root of nix-config"
        )
        exit 64
    }

    let config = $".#nixosConfigurations.($name).config"
    let host = (
        nix eval --json $"($config).my.host.uplink.addresses"
        | from json
        | first
        | parse "{address}/{prefix}"
        | first
        | get address
    )
    let disks = (
        nix eval --json $"($config).my.host.disks"
        | from json
        | each {|id| $"/dev/disk/by-id/($id)" }
    )

    let tmp = mktemp --directory --tmpdir $"($name)-install.XXXXXX"
    # finally runs on `exit` too, so the passphrase never outlives the
    # run.
    let known_hosts = try {
        let key = $"($tmp)/disk.key"
        # op prints the path it wrote.
        # nu-lint-ignore: redundant_ignore
        op read --no-newline --out-file $key $disk_ref | ignore

        # Host keys made here, so their fingerprints are known before
        # the first login. The initrd's key is a separate one: it lies
        # unencrypted on the ESP.
        let extra = $"($tmp)/extra"
        install -d -m 0755 $"($extra)/etc" $"($extra)/etc/ssh"
        (
            install -d -m 0700 $"($extra)/etc/secrets"
                $"($extra)/etc/secrets/initrd"
        )
        (
            ssh-keygen -q -t ed25519 -N "" -C $"root@($name)"
                -f $"($extra)/etc/ssh/ssh_host_ed25519_key"
        )
        (
            ssh-keygen -q -t ed25519 -N "" -C $"root@($name)-initrd"
                -f $"($extra)/etc/secrets/initrd/ssh_host_ed25519_key"
        )
        let known_hosts = [
            (known-host $host $"($extra)/etc/ssh/ssh_host_ed25519_key.pub")
            (
                known-host $"($name)-initrd"
                    $"($extra)/etc/secrets/initrd/ssh_host_ed25519_key.pub"
            )
        ]

        # Only the SHA-512 crypt hash reaches the server; the password
        # goes from 1Password to openssl through a pipe. The file is
        # 0600 before anything is written to it.
        let hashed = $"($extra)/etc/secrets/patrick-password"
        touch $hashed
        chmod 0600 $hashed
        (
            op read --no-newline $password_ref
            | nix shell --inputs-from . "nixpkgs#openssl" --command
                openssl passwd -6 -stdin
            | save --force $hashed
        )
        if not (open --raw $hashed | str starts-with "$6$") {
            error make {msg: "hashing patrick's password failed"}
        }

        # nixos-anywhere from the pinned nixpkgs. The reboot phase is
        # left out so the UEFI entries go in first.
        let hardware = $"($here)/hardware-configuration.nix"
        (
            nix run --inputs-from . "nixpkgs#nixos-anywhere" --
                --flake $".#($name)"
                --target-host $"root@($host)"
                --ssh-option $KEX
                --build-on remote
                --phases kexec,disko,install
                --disk-encryption-keys /tmp/secret.key $key
                --extra-files $extra
                --generate-hardware-config nixos-generate-config
                $hardware
        )

        # nixos-generate-config writes its own layout; CI checks
        # nixfmt's.
        let nixfmt = .github/scripts/nix-tool.nu nixfmt | str trim
        ^$nixfmt $hardware

        for esp in [/mnt/boot /mnt/boot-fallback] {
            let loader = $"($esp)/EFI/BOOT/BOOTX64.EFI"
            try {
                on-target $host test -f $loader
            } catch {
                error make {msg: $"no fallback loader on ($esp)"}
            }
        }
        try {
            on-target $host test -d /sys/firmware/efi/efivars
        } catch {
            error make {msg: "no EFI variables in the installer"}
        }

        let enter = [
            "nixos-enter --root /mnt --"
            "/nix/var/nix/profiles/system/sw/bin/bash -s --"
            ...$disks
        ]
        (
            open --raw hosts/install/efi-entries.sh
            | on-target $host ($enter | str join " ")
        )

        on-target $host umount --recursive /mnt
        on-target $host zpool export -a
        try { on-target $host "systemctl reboot" }
        $known_hosts
    } catch {|err|
        print --stderr $"install: ($err.msg); not rebooting"
        exit 1
    } finally {
        rm --recursive --force $tmp
    }

    print $"
Installed. Known hosts for ~/.ssh/known_hosts, the booted system's key
under its address and the initrd's under the alias ($name)-initrd, both
on port 22:

($known_hosts | str join "\n")

If ($host) does not answer on port 22 within a few minutes, the reboot
hung \(galaxy's board does this on every warm reset\): power-cycle it,
on Hetzner with an automatic hardware reset in Robot.

Unlock after every boot \(the initrd still admits root\); `ssh ($name)-unlock`
does the same once hosts/($name)/remote.nix names this address:

ssh -o HostKeyAlias=($name)-initrd -t root@($host) systemd-tty-ask-password-agent

Then log in as patrick; with -A, sudo is approved by the agent:

ssh -A patrick@($host)"
}
