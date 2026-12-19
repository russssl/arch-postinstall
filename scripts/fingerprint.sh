#!/bin/bash

# USB IDs only supported by the python-validity driver (not mainline libfprint).
VALIDITY_IDS=(138a:0090 138a:0091 138a:0094 138a:0097 06cb:009a)

# Print USB IDs (vid:pid) of devices that look like fingerprint readers.
detect_fingerprint_readers() {
  if ! command -v lsusb >/dev/null; then
    pkg usbutils
  fi

  lsusb | grep -Ei 'finger|validity|goodix|elan|authentec|upek|synaptics.*(touch|mis)' \
    | grep -oE 'ID [0-9a-f]{4}:[0-9a-f]{4}' | cut -d' ' -f2 | sort -u || true
}

install_fingerprint() {
  local id readers=() validity=0 id_pattern

  mapfile -t readers < <(detect_fingerprint_readers)

  if [[ "${#readers[@]}" -eq 0 ]]; then
    log_info "No fingerprint reader detected, skipping"
    return 0
  fi

  for id in "${readers[@]}"; do
    log_info "Detected fingerprint reader: ${id}"
    for id_pattern in "${VALIDITY_IDS[@]}"; do
      [[ "${id}" == "${id_pattern}" ]] && validity=1
    done
  done

  if [[ "${validity}" -eq 1 ]]; then
    # Not supported by libfprint: use the python-validity driver + open-fprintd.
    log_info "Reader needs python-validity (AUR) instead of fprintd"
    if pacman -Qq fprintd &>/dev/null; then
      run_cmd sudo pacman -Rns --noconfirm fprintd
    fi
    aur_pkg fprintd-clients-git open-fprintd python-validity
    run_cmd sudo systemctl enable --now python3-validity.service open-fprintd.service
    run_cmd sudo systemctl enable open-fprintd-resume.service open-fprintd-suspend.service
  else
    pkg fprintd
  fi

  log_info "Enroll a finger with: fprintd-enroll"
  log_info "Then add 'auth sufficient pam_fprintd.so' to /etc/pam.d/system-auth (or use authselect-style tools) to log in with it"
}
