#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

DRY_RUN=0
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=1
fi
export DRY_RUN

# Log everything to a file by re-running under `script` (keeps a real TTY so
# gum prompts and pacman progress still work).
if [[ -z "${POSTINSTALL_LOGGING:-}" ]] && command -v script >/dev/null; then
  LOG_FILE="${HOME}/postinstall-$(date +%Y%m%d-%H%M%S).log"
  echo "Logging to ${LOG_FILE}"
  export POSTINSTALL_LOGGING=1
  printf -v cmd '%q ' bash "${BASH_SOURCE[0]}" "$@"
  exec script -qefa "${LOG_FILE}" -c "${cmd}"
fi

TARGET_USER="${USER:-$(id -un)}"

source "${SCRIPT_DIR}/scripts/common.sh"
source "${SCRIPT_DIR}/scripts/gaming.sh"
source "${SCRIPT_DIR}/scripts/fingerprint.sh"
source "${SCRIPT_DIR}/scripts/desktop.sh"
source "${SCRIPT_DIR}/scripts/devtools.sh"
source "${SCRIPT_DIR}/scripts/apps.sh"
source "${SCRIPT_DIR}/scripts/aliases.sh"

ensure_gum

base_packages=(
  base-devel
  git
  gum
  curl
  wget
  tar
  zip
  unzip
  htop
  fastfetch
  vim
  usbutils
  gvfs-goa
  tree
)

echo "Updating system"
update_system
ensure_multilib

echo "Installing base packages"
pkg "${base_packages[@]}"

if gum confirm "Do you want to install Paru?"; then
  install_paru
fi

if gum confirm "Do you want to add default folders for user?"; then
  pkg xdg-user-dirs
  xdg-user-dirs-update
fi

if gum confirm "Do you want to set up Tailscale?"; then
  install_tailscale
fi

if gum confirm "Do you want to install Solaar to manage Logitech devices?"; then
  pkg solaar
fi

if gum confirm "Do you want to install dev tools?"; then
  install_devtools
fi

if gum confirm "Do you want to install apps?"; then
  install_apps
fi

if gum confirm "Do you want to install gaming packages?"; then
  install_gaming
fi

if gum confirm "Do you want to install syncthing and enable it?"; then
  pkg syncthing
  run_cmd sudo systemctl enable --now "syncthing@${TARGET_USER}.service"
fi

if gum confirm "Do you want to set up the fingerprint reader (if present)?"; then
  install_fingerprint
fi

if gum confirm "Do you want to install Docker and Docker Compose?"; then
  pkg docker docker-compose
  run_cmd sudo systemctl enable --now docker.socket
  run_cmd sudo usermod -aG docker "${TARGET_USER}"
  log_info "Added ${TARGET_USER} to the docker group; log out and back in for it to apply"
fi

if gum confirm "Do you want to install shell aliases?"; then
  install_aliases
fi

if gum confirm "Do you want to set up git config?"; then
  setup_git
fi

if gum confirm "Do you want to generate a new SSH key?"; then
  if is_dry_run; then
    log_info "[DRY RUN] Would generate ~/.ssh/id_ed25519"
  elif [[ -f "${HOME}/.ssh/id_ed25519" ]]; then
    log_info "SSH key ~/.ssh/id_ed25519 already exists, skipping"
  else
    ssh_comment="$(gum input --placeholder "Comment for the key (e.g. email, optional)" || true)"
    mkdir -p "${HOME}/.ssh"
    chmod 700 "${HOME}/.ssh"
    ssh-keygen -t ed25519 -C "${ssh_comment}" -f "${HOME}/.ssh/id_ed25519"
    eval "$(ssh-agent -s)"
    ssh-add "${HOME}/.ssh/id_ed25519"
    echo "Public key:"
    cat "${HOME}/.ssh/id_ed25519.pub"
  fi
fi

if gum confirm "Do you want to install a desktop environment?"; then
  install_desktop
fi

if gum confirm "Do you want to remove orphaned packages?"; then
  if command -v paru &> /dev/null; then
    run_cmd paru -c
  else
    mapfile -t orphans < <(pacman -Qtdq 2>/dev/null || true)
    if [[ "${#orphans[@]}" -gt 0 ]]; then
      run_cmd sudo pacman -Rns --noconfirm "${orphans[@]}"
    else
      echo "No orphaned packages found"
    fi
  fi
fi
