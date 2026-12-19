#!/bin/bash

enable_display_manager() {
  local service_name

  service_name="${1}"

  if [[ -z "${service_name}" ]]; then
    return 1
  fi

  # Enable only (no --now): starting the display manager would kill the
  # current session mid-install. It starts on next boot.
  run_cmd sudo systemctl enable "${service_name}"
  log_info "${service_name} enabled; reboot to start the desktop"
}

# Install the extensions listed in gnome-extensions.txt via gnome-extensions-cli.
install_gnome_extensions() {
  local list_file uuid

  list_file="${SCRIPT_DIR}/gnome-extensions.txt"

  if [[ ! -f "${list_file}" ]]; then
    log_error "Extension list not found: ${list_file}"
    return 1
  fi

  aur_pkg gnome-extensions-cli

  if is_dry_run; then
    log_info "[DRY RUN] Would install extensions from ${list_file}"
    return 0
  fi

  while IFS= read -r uuid; do
    [[ -z "${uuid}" || "${uuid}" == \#* ]] && continue
    # --filesystem works without a running GNOME session; one failure
    # (e.g. no build for this shell version) shouldn't stop the rest.
    if gext --filesystem install "${uuid}" && gext --filesystem enable "${uuid}"; then
      log_info "Installed extension ${uuid}"
    else
      log_error "Failed to install extension ${uuid}"
    fi
  done < "${list_file}"
}

install_desktop() {
  local choice

  choice="$(gum choose "GNOME" "KDE Plasma" "Hyprland")"

  case "${choice}" in
    "GNOME")
      pkg gdm \
        dbus \
        gnome-shell \
        gnome-session \
        gnome-settings-daemon \
        gnome-control-center \
        gnome-terminal \
        gsettings-desktop-schemas \
        nautilus \
        gnome-keyring \
        gnome-tweaks \
        extension-manager
      enable_display_manager gdm
      if gum confirm "Do you want to install the GNOME extensions from gnome-extensions.txt?"; then
        install_gnome_extensions
      fi
      ;;
    "KDE Plasma")
      pkg plasma kde-applications sddm
      enable_display_manager sddm
      ;;
    "Hyprland")
      pkg hyprland \
        sddm \
        kitty \
        wofi \
        waybar \
        hyprpaper \
        hyprpolkitagent \
        dolphin \
        xdg-desktop-portal-hyprland \
        xdg-desktop-portal-gtk \
        qt5-wayland \
        qt6-wayland \
        noto-fonts \
        noto-fonts-emoji \
        ttf-jetbrains-mono-nerd
      enable_display_manager sddm
      ;;
  esac
}
