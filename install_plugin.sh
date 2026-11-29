#!/usr/bin/env bash
#
# Install or update the mahjong.koplugin on a Kindle.
#
# Two transport paths are supported, and the script always tries them in
# this order:
#
#   1. SSH — preferred. A SSH server runs on the Kindle at root@192.168.2.213
#      (login: root, empty password). Files are pushed with rsync over ssh to
#      /mnt/us/koreader/plugins. The running KOReader is stopped first (over
#      SSH) so state saves cleanly and the new plugin loads on restart.
#
#   2. USB mass-storage (fallback when SSH is unreachable). The Kindle is
#      plugged into Windows, which assigns it some drive letter (E:, F:, …).
#      The script asks Windows which drive holds koreader/plugins (preferring
#      the volume labelled "Kindle"), mounts it in WSL, and syncs the plugin
#      into <drive>/koreader/plugins. Use --drive to override detection.
#
# Usage:
#   ./install_plugin.sh                    # install/update (leave the device mounted)
#   ./install_plugin.sh --unmount          # USB path: install/update, then unmount
#   ./install_plugin.sh --drive E:         # USB path: force the Kindle's drive letter
#   KINDLE_DRIVE=F: ./install_plugin.sh    # same, via the environment
#   KINDLE_MOUNT=/mnt/kindle ./install_plugin.sh
#                                          # USB path: mount point override
#
# After installing, fully restart KOReader on the Kindle (plugins load at
# startup) and open the menu: Tools -> Mahjong Solitaire. With the SSH path
# this script stops KOReader before syncing and relaunches it afterwards, so
# no manual restart is needed. The USB path leaves KOReader running; restart
# it manually.
# Requires sshpass (only for the SSH path): `sudo apt-get install sshpass`.
#
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_SRC="$REPO_DIR/mahjong.koplugin"

# --- SSH transport settings -----------------------------------------------
SSH_HOST="192.168.2.213"
SSH_USER="root"
SSH_PASS=""
SSH_DEST_KOREADER="/mnt/us/koreader"
SSH_PLUGINS_DIR="$SSH_DEST_KOREADER/plugins"
SSH_PLUGIN_DEST="$SSH_PLUGINS_DIR/mahjong.koplugin"
# The Kindle's ssh server has an empty root password, so we need sshpass.
# Use `-e` (password from $SSHPASS) so an empty password never becomes a
# word that gets re-split. Disable host-key checking for this private device.
export SSHPASS="$SSH_PASS"
SSH_OPTS=(-o ConnectTimeout=6 -o StrictHostKeyChecking=no -o UserKnownHostsFile="$HOME/.ssh/kindle_known_hosts" -o PreferredAuthentications=password -o PubkeyAuthentication=no -o KbdInteractiveAuthentication=no)
SSH_CMD=(sshpass -e ssh "${SSH_OPTS[@]}" "$SSH_USER@$SSH_HOST")

# --- USB mass-storage settings (fallback) ---------------------------------
# KINDLE_MOUNT is only used when the detected drive is not already mounted in
# WSL. KINDLE_DRIVE / --drive force a drive letter when auto-detection cannot
# pick the right volume.
KINDLE_MOUNT="${KINDLE_MOUNT:-/mnt/kindle}"
KINDLE_DRIVE="${KINDLE_DRIVE:-}"

usage() {
    sed -n '/^# Usage:/,/^# Requires/p' "$0" | sed 's/^# \{0,1\}//'
}

UNMOUNT_AFTER=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --unmount)
            UNMOUNT_AFTER=true
            ;;
        --drive)
            shift
            if [[ -z "${1:-}" ]]; then
                echo "ERROR: --drive needs a drive letter (e.g. --drive E:)" >&2
                exit 2
            fi
            KINDLE_DRIVE="$1"
            ;;
        --drive=*)
            KINDLE_DRIVE="${1#*=}"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: unknown argument: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

# Normalize a Windows drive letter to the "X:" form drvfs expects.
normalize_drive() {
    local drive="${1:-}"
    drive="$(printf '%s' "$drive" | tr -d '[:space:]' | tr '[:lower:]' '[:upper:]')"
    case "$drive" in
        [A-Z]) drive="${drive}:" ;;
        [A-Z]:) ;;
        *) return 1 ;;
    esac
    printf '%s' "$drive"
}

if [[ -n "$KINDLE_DRIVE" ]]; then
    KINDLE_DRIVE_INPUT="$KINDLE_DRIVE"
    if ! KINDLE_DRIVE="$(normalize_drive "$KINDLE_DRIVE")"; then
        echo "ERROR: '$KINDLE_DRIVE_INPUT' is not a drive letter (expected e.g. E: or E)." >&2
        exit 2
    fi
fi

echo "==> Mahjong plugin install/update"
echo "    source : $PLUGIN_SRC"

if [[ ! -d "$PLUGIN_SRC" ]]; then
    echo "ERROR: plugin source not found at $PLUGIN_SRC" >&2
    exit 1
fi

verify_copy() {
    local src="$1" dst="$2"
    if diff -r "$src" "$dst" >/dev/null; then
        echo "==> OK: plugin files identical on device"
    else
        echo "ERROR: copied files differ from source!" >&2
        return 1
    fi
}

# ---------------------------------------------------------------------------
# Method 1: push over SSH (preferred). Also stops the running KOReader.
# ---------------------------------------------------------------------------
try_ssh() {
    echo "==> Trying SSH transport to $SSH_USER@$SSH_HOST ..."
    if ! "${SSH_CMD[@]}" 'true' >/dev/null 2>&1; then
        echo "    SSH not reachable; falling back to USB mount."
        return 1
    fi

    # Resolve the koreader path on the device. Note: busybox readlink has no
    # -m, so just test the expected path (Dropbear/sshd on a Kindle always
    # sees /mnt/us).
    local remote_koreader="$SSH_DEST_KOREADER"
    if ! "${SSH_CMD[@]}" "test -d '$remote_koreader'" 2>/dev/null; then
        echo "ERROR: remote KOReader dir not found at $remote_koreader." >&2
        echo "       Is this a jailbroken Kindle with KOReader installed?" >&2
        return 1
    fi
    local remote_plugins="$remote_koreader/plugins"
    local remote_dest="$remote_plugins/mahjong.koplugin"

    restart_remote() {
        echo "==> Restarting KOReader after an incomplete install"
        "${SSH_CMD[@]}" \
            "cd $remote_koreader && (./koreader.sh >/var/tmp/koreader.log 2>&1 &); true" \
            >/dev/null 2>&1 || true
    }

    if ! "${SSH_CMD[@]}" "test -d '$remote_plugins'" 2>/dev/null; then
        echo "ERROR: remote KOReader plugins dir not found at $remote_plugins." >&2
        echo "       Is this a jailbroken Kindle with KOReader installed?" >&2
        return 1
    fi

    # Stop the running KOReader instance before syncing, so stale files are
    # not held open and it saves state cleanly. SIGTERM to the reader.lua UI
    # process gives KOReader a chance to flush state (SIGKILL would lose it).
    echo "==> Stopping running KOReader instance"
    "${SSH_CMD[@]}" \
        "pkill -TERM reader.lua 2>/dev/null; " \
        "pkill -TERM koreader.sh 2>/dev/null; " \
        "sleep 1; pkill -KILL -f reader.lua 2>/dev/null; true" \
        >/dev/null 2>&1 || true

    echo "==> Syncing plugin to $remote_dest"
    if ! "${SSH_CMD[@]}" "mkdir -p '$remote_dest'"; then
        echo "ERROR: could not create the remote plugin directory." >&2
        restart_remote
        return 1
    fi
    local ssh_e="sshpass -e ssh"
    local ssh_opt escaped_opt
    for ssh_opt in "${SSH_OPTS[@]}"; do
        printf -v escaped_opt '%q' "$ssh_opt"
        ssh_e+=" $escaped_opt"
    done
    if ! rsync -rt --delete -e "$ssh_e" \
            "$PLUGIN_SRC/" "$SSH_USER@$SSH_HOST:$remote_dest/"; then
        echo "ERROR: rsync over SSH failed." >&2
        restart_remote
        return 1
    fi

    # Verify the copy: rsync checksum dry-run reports nothing when the trees
    # are identical. This needs no extra tooling on the (busybox) device.
    if rsync -rcn --delete -e "$ssh_e" \
            "$PLUGIN_SRC/" "$SSH_USER@$SSH_HOST:$remote_dest/" 2>/dev/null | head -1 | grep -q .; then
        echo "ERROR: copied files differ from source!" >&2
        restart_remote
        return 1
    fi
    echo "==> OK: plugin files identical on device"

    # Relaunch KOReader so the freshly-installed plugin is loaded. The
    # koreader.sh script must run from /mnt/us/koreader; launch it in a
    # detached subshell so it survives this SSH session ending. BusyBox has
    # no nohup, so `(cmd &)` inside the remote command is the way.
    echo "==> Restarting KOReader"
    "${SSH_CMD[@]}" \
        "cd $remote_koreader && (./koreader.sh >/var/tmp/koreader.log 2>&1 &); true" \
        >/dev/null 2>&1

    echo
    echo "Installed over SSH and KOReader relaunched."
    echo "Open the menu: Tools -> Mahjong Solitaire."
    return 0
}

# ---------------------------------------------------------------------------
# Method 2: USB mass-storage copy (fallback if SSH is unreachable).
# ---------------------------------------------------------------------------

# Ask Windows for the drive that holds koreader/plugins. The Kindle's volume
# label is preferred, then any non-C: disk with koreader/plugins. KINDLE_DRIVE
# / --drive skips detection.
detect_kindle_drive() {
    local found
    if [[ -n "$KINDLE_DRIVE" ]]; then
        printf '%s' "$KINDLE_DRIVE"
        return 0
    fi
    if command -v powershell.exe >/dev/null 2>&1; then
        found="$(powershell.exe -NoProfile -Command - 2>/dev/null <<'PS' | tr -d '\r' | head -1
$disks = Get-CimInstance Win32_LogicalDisk |
    Where-Object { $_.DeviceID -ne 'C:' } |
    Sort-Object @{Expression={ if ($_.VolumeName -eq 'Kindle') { 0 } else { 1 } }}, DeviceID
foreach ($d in $disks) {
    if ($d.VolumeName -eq 'Kindle' -or (Test-Path ($d.DeviceID + '\koreader\plugins'))) {
        $d.DeviceID
        break
    }
}
PS
)"
        if [[ -n "$found" ]]; then
            normalize_drive "$found" && return 0
        fi
    fi
    return 1
}

# A Kindle that is already mounted (either by WSL or by hand) whose plugins dir
# is visible. This covers hosts without Windows drive letters (native Linux).
find_mounted_kindle() {
    local mp
    while read -r _ mp _; do
        case "$mp" in
            /mnt/*|/media/*|/run/media/*) ;;
            *) continue ;;
        esac
        if [[ -d "$mp/koreader/plugins" ]]; then
            printf '%s' "$mp"
            return 0
        fi
    done < /proc/mounts
    return 1
}

# Where an already-mounted drive lives (WSL auto-mounts drives at /mnt/<letter>,
# but the mount point can be elsewhere). Prints the path, or fails.
existing_mount_for_drive() {
    local drive="$1" letter candidate
    letter="$(printf '%s' "$drive" | tr -d ':' | tr '[:upper:]' '[:lower:]')"
    candidate="/mnt/$letter"
    if [[ -d "$candidate" ]] && command -v mountpoint >/dev/null 2>&1 \
        && mountpoint -q "$candidate"; then
        printf '%s' "$candidate"
        return 0
    fi
    candidate="$(awk -v d="$drive" \
        '$3 ~ /^(drvfs|9p)$/ && index($1, d) == 1 { print $2; exit }' /proc/mounts 2>/dev/null)"
    if [[ -n "$candidate" ]]; then
        printf '%s' "$candidate"
        return 0
    fi
    return 1
}

usb_copy() {
    local drive mount_point="" plugins_dir plugin_dest mounted_here=false

    cleanup_mount() {
        if $mounted_here; then
            sudo umount "$mount_point" 2>/dev/null || true
            mounted_here=false
        fi
    }

    if [[ -n "$KINDLE_DRIVE" ]]; then
        drive="$KINDLE_DRIVE"
    elif drive="$(detect_kindle_drive)"; then
        :
    elif mount_point="$(find_mounted_kindle)"; then
        drive=""
        echo "==> Using already-mounted Kindle at $mount_point"
    else
        echo "ERROR: could not find the Kindle as a USB drive." >&2
        echo "       Connect it in USB mass-storage mode (not charging only), then retry." >&2
        echo "       If Windows assigned an unusual letter, pass --drive E: (see --help)." >&2
        return 1
    fi

    if [[ -z "$mount_point" ]]; then
        echo "==> Kindle drive: $drive"
        if mount_point="$(existing_mount_for_drive "$drive")"; then
            echo "==> Using existing mount at $mount_point"
        else
            mount_point="$KINDLE_MOUNT"
            echo "==> Mounting $drive at $mount_point"
            sudo mkdir -p "$mount_point" 2>/dev/null || true
            if ! sudo mount -t drvfs "$drive" "$mount_point" 2>/dev/null; then
                sudo umount "$mount_point" 2>/dev/null || true
                if ! sudo mount -t drvfs "$drive" "$mount_point" 2>/dev/null; then
                    echo "ERROR: could not mount $drive at $mount_point." >&2
                    return 1
                fi
            fi
            mounted_here=true
        fi
    fi

    plugins_dir="$mount_point/koreader/plugins"
    plugin_dest="$plugins_dir/mahjong.koplugin"

    if [[ ! -d "$plugins_dir" ]]; then
        echo "ERROR: KOReader plugins dir not found at $plugins_dir." >&2
        echo "       Is this a jailbroken Kindle with KOReader installed?" >&2
        cleanup_mount
        return 1
    fi

    # 2. Sync the plugin dir (mirrors: also removes stale files). FAT16/32 has
    #    no Unix perms/groups, so do NOT use -a (that fails on ownership).
    echo "==> Syncing plugin to $plugin_dest"
    mkdir -p "$plugin_dest"
    rsync -r --delete "$PLUGIN_SRC/" "$plugin_dest/"

    # 3. Verify the copy is identical to the source.
    if ! verify_copy "$PLUGIN_SRC" "$plugin_dest"; then
        cleanup_mount
        return 1
    fi

    echo
    echo "Installed. On the Kindle, fully restart KOReader, then open"
    echo "the menu: Tools -> Mahjong Solitaire."

    if $UNMOUNT_AFTER; then
        echo "==> Unmounting $mount_point"
        sudo umount "$mount_point"
    fi
    return 0
}

if try_ssh; then
    exit 0
fi

echo "==> Falling back to USB mass-storage copy."
usb_copy
