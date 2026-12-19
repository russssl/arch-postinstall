#!/bin/bash

# Print the GPU vendors found (nvidia / amd / intel), one per line.
# Uses PCI class codes (0300 VGA, 0302 3D, 0380 display) and the vendor ID,
# so unrelated devices (Wi-Fi, etc.) and words like "Corporation" never match.
detect_gpus() {
  local vendor_ids

  if ! command -v lspci >/dev/null; then
    pkg pciutils
  fi

  vendor_ids="$(lspci -nn | grep -E '\[03(00|02|80)\]' | grep -oE '\[[0-9a-f]{4}:[0-9a-f]{4}\]' | cut -d: -f1 | tr -d '[' | sort -u || true)"

  grep -qx '10de' <<<"${vendor_ids}" && echo nvidia
  grep -qx '1002' <<<"${vendor_ids}" && echo amd
  grep -qx '8086' <<<"${vendor_ids}" && echo intel
  return 0
}

# Print the headers package matching each installed kernel (needed for DKMS).
kernel_headers_packages() {
  local kernel found=0

  for kernel in linux linux-lts linux-zen linux-hardened; do
    if pacman -Qq "${kernel}" &>/dev/null; then
      echo "${kernel}-headers"
      found=1
    fi
  done

  if [[ "${found}" -eq 0 ]]; then
    echo "linux-headers"
  fi
}

install_gaming() {
  local gpu headers
  local gpus=()

  mapfile -t gpus < <(detect_gpus)

  if [[ "${#gpus[@]}" -eq 0 ]]; then
    log_error "No supported GPU detected; installing Steam and Lutris only"
  fi

  for gpu in "${gpus[@]}"; do
    log_info "Detected GPU: ${gpu}"
    case "${gpu}" in
      nvidia)
        mapfile -t headers < <(kernel_headers_packages)
        pkg "${headers[@]}" nvidia-open-dkms nvidia-utils lib32-nvidia-utils
        ;;
      amd)
        pkg mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon
        ;;
      intel)
        pkg mesa lib32-mesa vulkan-intel lib32-vulkan-intel
        ;;
    esac
  done

  pkg steam lutris
}
