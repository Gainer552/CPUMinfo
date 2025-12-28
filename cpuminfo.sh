#!/usr/bin/env bash
# microcode_report_zero_dep.sh
#
# "Zero-dependency" baseline microcode report:
# - Uses only very common core utilities + kernel virtual filesystems.
# - NO: rdmsr/cpuid/perf/fwupdmgr/dmidecode/journalctl/xxd/lsinitramfs/lsinitcpio/pacman/dpkg/rpm required.
# - Best-effort: if something isn't available, it prints "N/A (missing)" rather than failing.
#
# Output:
# - Color-coded table to terminal
# - Plain-text (ANSI-stripped) table to ./microcode_report_YYYYmmdd_HHMMSS.txt
# - Attempts to set immutable bit via chattr +i (best-effort; may require root and supported FS)

set -u
export LC_ALL=C

#####################################
# Terminal colors (only if TTY)
#####################################
if [[ -t 1 ]]; then
  RST=$'\033[0m'
  BLD=$'\033[1m'
  DIM=$'\033[2m'
  RED=$'\033[31m'
  GRN=$'\033[32m'
  YEL=$'\033[33m'
  BLU=$'\033[34m'
  MAG=$'\033[35m'
  CYN=$'\033[36m'
else
  RST=""; BLD=""; DIM=""
  RED=""; GRN=""; YEL=""; BLU=""; MAG=""; CYN=""
fi

#####################################
# Report file
#####################################
TS="$(date +%Y%m%d_%H%M%S)"
OUT="microcode_report_${TS}.txt"
: > "$OUT" || { echo "ERROR: cannot write to $OUT"; exit 1; }

#####################################
# Helpers
#####################################
have() { command -v "$1" >/dev/null 2>&1; }

# Best-effort sudo prefix (doesn't count as a dependency; script still works without it)
SUDO=""
if [[ "${EUID:-$(id -u)}" -ne 0 ]] && have sudo; then
  SUDO="sudo"
fi

cols() {
  local c
  c="$(tput cols 2>/dev/null || true)"
  [[ -n "${c:-}" ]] && echo "$c" || echo 120
}

strip_ansi() { sed -r 's/\x1B\[[0-9;]*[A-Za-z]//g'; }

wrap() { # wrap to width
  local w="$1"
  fold -s -w "$w"
}

# Emit to terminal (with color) AND to file (plain)
emit_line() {
  local term="$1"
  local plain="$2"
  printf "%b\n" "$term"
  printf "%s\n" "$plain" >> "$OUT"
}

hr() {
  local w; w="$(cols)"
  printf '%*s' "$w" '' | tr ' ' '-'
}

section() {
  local title="$1"
  local line; line="$(hr)"
  emit_line "${MAG}${line}${RST}" "$line"
  emit_line "${BLD}${MAG}${title}${RST}" "$title"
  emit_line "${MAG}${line}${RST}" "$line"
}

# Table row printer with wrapping
row() {
  local label="$1"
  local content="$2"
  local status="${3:-info}" # info|ok|warn|bad

  local w; w="$(cols)"
  local lw=30
  local rw=$(( w - lw - 7 ))
  (( rw < 40 )) && rw=40

  local color="$CYN"
  case "$status" in
    ok)   color="$GRN" ;;
    warn) color="$YEL" ;;
    bad)  color="$RED" ;;
    info) color="$CYN" ;;
  esac

  [[ -z "${content:-}" ]] && content="(no output)"
  local wrapped
  wrapped="$(printf "%s" "$content" | wrap "$rw")"

  local first=1
  while IFS= read -r line; do
    if [[ $first -eq 1 ]]; then
      # terminal
      printf "%b" "${DIM}|${RST} "
      printf "%b" "${BLD}${color}%-${lw}.${lw}s${RST}" "$label"
      printf "%b" " ${DIM}|${RST} "
      printf "%b" "${color}%s${RST}" "$line"
      printf "%b\n" "${DIM} |${RST}"

      # file
      printf "| %-${lw}.${lw}s | %s |\n" "$label" "$line" >> "$OUT"
      first=0
    else
      # terminal continuation
      printf "%b" "${DIM}|${RST} "
      printf "%b" "${DIM}%-${lw}.${lw}s${RST}" ""
      printf "%b" " ${DIM}|${RST} "
      printf "%b" "${color}%s${RST}" "$line"
      printf "%b\n" "${DIM} |${RST}"

      # file continuation
      printf "| %-${lw}.${lw}s | %s |\n" "" "$line" >> "$OUT"
    fi
  done <<< "$wrapped"
}

run() { bash -lc "$1" 2>&1; }

safe_cmd() {
  # label, command, preferred status
  local label="$1"
  local cmd="$2"
  local st="${3:-info}"

  local out
  out="$(run "$cmd")"
  # crude failure hints
  if [[ "$out" == *"not found"* || "$out" == *"No such file"* ]]; then
    row "$label" "$out" "warn"
  else
    row "$label" "$out" "$st"
  fi
}

read_first_present() {
  # Print first readable file from a list
  for f in "$@"; do
    if [[ -r "$f" ]]; then
      cat "$f"
      return 0
    fi
  done
  echo "N/A"
}

#####################################
# Prompt: AMD vs Intel (case statement)
#####################################
echo
echo "${BLD}${BLU}CPU Microcode Report (Zero-Dependency Baseline)${RST}"
echo "Choose CPU make:"
echo "  1) Intel"
echo "  2) AMD"
echo

read -r -p "Enter 1 or 2: " choice
case "$choice" in
  1|intel|Intel|INTEL) CPU_VENDOR="intel" ;;
  2|amd|AMD|Amd)       CPU_VENDOR="amd" ;;
  *)
    echo "Invalid choice. Defaulting to autodetect from /proc/cpuinfo."
    if grep -qi "GenuineIntel" /proc/cpuinfo 2>/dev/null; then CPU_VENDOR="intel"; else CPU_VENDOR="amd"; fi
    ;;
esac

#####################################
# Start report
#####################################
section "Run context"
row "Date/time" "$(date -R)" "ok"
row "Hostname" "$(hostname 2>/dev/null || echo N/A)" "ok"
row "User" "$(id 2>/dev/null || echo N/A)" "ok"
row "Chosen vendor" "$CPU_VENDOR" "ok"
row "Output file" "$PWD/$OUT" "ok"

#####################################
# Vendor + CPU identity (zero-dep)
#####################################
section "Vendor + CPU identity (zero-dep sources)"
row "/proc/cpuinfo (top)" "$(sed -n '1,120p' /proc/cpuinfo 2>/dev/null || echo N/A)" "ok"

# "lscpu" is not guaranteed (util-linux); try it, else fall back to sysfs/proc
if have lscpu; then
  row "lscpu" "$(lscpu 2>/dev/null)" "ok"
else
  row "lscpu" "N/A (missing lscpu). Using sysfs/proc fallback below." "warn"
  row "sysfs: online CPUs" "$(cat /sys/devices/system/cpu/online 2>/dev/null || echo N/A)" "info"
  row "sysfs: present CPUs" "$(cat /sys/devices/system/cpu/present 2>/dev/null || echo N/A)" "info"
  row "sysfs: model name" "$(awk -F: '/model name/{print $2; exit}' /proc/cpuinfo 2>/dev/null | sed 's/^[ \t]*//')" "info"
fi

#####################################
# Microcode version currently loaded
#####################################
section "Microcode version currently loaded"
row "cpuinfo microcode lines" "$(grep -i microcode /proc/cpuinfo 2>/dev/null || echo N/A)" "ok"

# Sysfs microcode version per CPU (often available)
section "Sysfs microcode version (per-CPU if available)"
if compgen -G "/sys/devices/system/cpu/cpu*/microcode/version" >/dev/null 2>&1; then
  row "sysfs microcode versions" "$(for f in /sys/devices/system/cpu/cpu*/microcode/version; do echo "$f: $(cat "$f" 2>/dev/null)"; done)" "ok"
else
  row "sysfs microcode versions" "N/A (no /sys/devices/system/cpu/cpu*/microcode/version entries)" "warn"
fi

#####################################
# Kernel microcode updates (dmesg)
#####################################
section "Kernel microcode updates (dmesg)"
if have dmesg; then
  row "dmesg | grep -i microcode" "$(dmesg 2>/dev/null | grep -i microcode || echo '(no matches)')" "ok"
  row "dmesg -T | grep -i microcode" "$(dmesg -T 2>/dev/null | grep -i microcode || echo '(no matches)')" "ok"
else
  row "dmesg" "N/A (missing dmesg)" "warn"
fi

# journalctl is NOT dependency-free across all Linux; best-effort only
section "Exact boot-time path (journalctl if present)"
if have journalctl; then
  row "journalctl -k | grep -i microcode" "$(journalctl -k 2>/dev/null | grep -i microcode || echo '(no matches)')" "info"
else
  row "journalctl -k" "N/A (journalctl not present; non-systemd system or minimal install)" "warn"
fi

#####################################
# Microcode blobs on disk + payload inventory
#####################################
section "Microcode blobs on disk (ls) + payload inventory"
# Vendor-specific directories
if [[ "$CPU_VENDOR" == "intel" ]]; then
  if [[ -d /lib/firmware/intel-ucode ]]; then
    row "ls /lib/firmware/intel-ucode/" "$(ls -la /lib/firmware/intel-ucode 2>/dev/null || true)" "ok"
  else
    row "ls /lib/firmware/intel-ucode/" "N/A (directory not present)" "warn"
  fi
else
  if [[ -d /lib/firmware/amd-ucode ]]; then
    row "ls /lib/firmware/amd-ucode/" "$(ls -la /lib/firmware/amd-ucode 2>/dev/null || true)" "ok"
  else
    row "ls /lib/firmware/amd-ucode/" "N/A (directory not present)" "warn"
  fi
fi

# General payload inventory
row "ls -l /lib/firmware/*ucode*" "$(ls -l /lib/firmware/*ucode* 2>/dev/null || echo 'N/A (no matches)')" "info"

# Replace xxd with hexdump -C (best-effort, broadly available even in BusyBox)
section "Blob peek (hexdump instead of xxd; first 32 lines each)"
if have hexdump; then
  if [[ "$CPU_VENDOR" == "intel" ]] && compgen -G "/lib/firmware/intel-ucode/*" >/dev/null 2>&1; then
    row "hexdump intel-ucode/*" "$(
      for f in /lib/firmware/intel-ucode/*; do
        [[ -f "$f" ]] || continue
        echo "--- $f ---"
        hexdump -C "$f" 2>/dev/null | head -n 32
      done
    )" "info"
  elif [[ "$CPU_VENDOR" == "amd" ]] && compgen -G "/lib/firmware/amd-ucode/*" >/dev/null 2>&1; then
    row "hexdump amd-ucode/*" "$(
      for f in /lib/firmware/amd-ucode/*; do
        [[ -f "$f" ]] || continue
        echo "--- $f ---"
        hexdump -C "$f" 2>/dev/null | head -n 32
      done
    )" "info"
  else
    row "hexdump ucode blobs" "N/A (no vendor ucode files found to inspect)" "warn"
  fi
else
  row "hexdump" "N/A (missing hexdump)" "warn"
fi

#####################################
# MSRs (rdmsr) — NOT possible w/ zero deps
#####################################
section "MSRs + signature/patch level (rdmsr) — dependency-free limit"
row "modprobe msr" "N/A in strict zero-dependency mode (needs modprobe; even then needs rdmsr userspace)" "warn"
row "rdmsr -a 0x8B" "N/A (requires msr-tools / rdmsr)" "warn"
row "rdmsr -a 0x17" "N/A (requires msr-tools / rdmsr)" "warn"
row "
