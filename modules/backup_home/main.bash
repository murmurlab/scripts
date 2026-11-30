#!/bin/bash

# runner sources modules; keep settings, functions and directory changes isolated.
(
if (( BASH_VERSINFO[0] < 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
  printf 'Yedekleme modülü Bash 4.4 veya üzerini gerektirir.\n' >&2
  exit 1
fi

backup_script="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/backup-home.bash"
mode=backup
source_dir="$HOME"
output_archive=""
existing_archive=""
compression=gzip
verify_compression=auto
verify_after=false
verbose=false
log_path=""
excludes=()
command_args=()

expand_home() {
  case "$1" in
    '~') printf '%s' "$HOME" ;;
    '~/'*) printf '%s/%s' "$HOME" "${1#\~/}" ;;
    *) printf '%s' "$1" ;;
  esac
}

pause_menu() {
  read -r -p 'Devam etmek için Enter... ' unused || return 0
}

edit_path() {
  local value
  printf 'Yeni değer (boş: koru, -: temizle): '
  read -r value || return 0
  case "$value" in
    '') return 0 ;;
    '-') printf -v "$1" '%s' '' ;;
    *) printf -v "$1" '%s' "$(expand_home "$value")" ;;
  esac
}

edit_excludes() {
  local selection value index
  while true; do
    printf '\nHariç tutulan yollar/desenler:\n'
    for index in "${!excludes[@]}"; do
      printf '  %d) %s\n' "$((index + 1))" "${excludes[index]}"
    done
    printf 'e) Ekle   s) Sil   q) Geri\n'
    read -r -p 'Seçim: ' selection || return 0
    case "$selection" in
      e)
        read -r -p 'Yol/desen (tırnak eklemeden, tek değer): ' value || return 0
        if [[ -n "$value" ]]; then
          excludes+=("$(expand_home "$value")")
        fi
        ;;
      s)
        read -r -p 'Silinecek sıra numarası: ' value || return 0
        if [[ "$value" =~ ^[1-9][0-9]{0,8}$ ]] && (( value <= ${#excludes[@]} )); then
          unset 'excludes[value-1]'
          excludes=("${excludes[@]}")
        else
          printf 'Geçersiz sıra numarası.\n'
        fi
        ;;
      q|0|'') return 0 ;;
      *) printf 'Geçersiz seçim.\n' ;;
    esac
  done
}

edit_mode() {
  local selection
  printf '1) Yedek oluştur\n2) Deneme (--dry-run)\n3) Mevcut arşivi doğrula\n'
  read -r -p 'Seçim: ' selection || return 0
  case "$selection" in
    1) mode=backup ;;
    2) mode=dry-run ;;
    3) mode=verify ;;
    *) printf 'Geçersiz seçim.\n' ;;
  esac
}

edit_compression() {
  local selection
  printf 'gzip | pigz | bzip2 | xz | zstd | zstd-fast | none\n'
  if [[ "$mode" == verify ]]; then
    printf 'auto: mevcut arşivin sıkıştırmasını otomatik algıla\n'
  fi
  read -r -p 'Sıkıştırma: ' selection || return 0
  case "$selection" in
    gzip|pigz|bzip2|xz|zstd|zstd-fast|none)
      if [[ "$mode" == verify ]]; then
        verify_compression="$selection"
      else
        compression="$selection"
      fi
      ;;
    auto)
      if [[ "$mode" == verify ]]; then
        verify_compression=auto
      else
        printf 'Otomatik algılama yalnızca mevcut arşivi doğrularken kullanılabilir.\n'
      fi
      ;;
    *) printf 'Geçersiz sıkıştırma yöntemi.\n' ;;
  esac
}

build_command() {
  local method="$compression" tool canonical_source
  local -a required_tools=(bash tar dirname basename mkdir)
  command_args=(bash "$backup_script")
  if [[ ! -r "$backup_script" ]]; then
    printf 'Yedekleme scripti okunamıyor: %s\n' "$backup_script" >&2
    return 1
  fi

  if [[ "$mode" == verify ]]; then
    method="$verify_compression"
    if [[ ! -f "$existing_archive" || ! -r "$existing_archive" || ! -s "$existing_archive" ]]; then
      printf 'Okunabilir, boş olmayan bir mevcut arşiv seçin.\n' >&2
      return 1
    fi
    if [[ -n "$log_path" && "$log_path" -ef "$existing_archive" ]]; then
      printf 'Hata günlüğü doğrulanacak arşivle aynı dosya olamaz.\n' >&2
      return 1
    fi
    command_args+=(--verify)
  else
    required_tools+=(find date mv sed sort comm)
    if [[ ! -d "$source_dir" || ! -r "$source_dir" || ! -x "$source_dir" ]]; then
      printf 'Okunabilir ve erişilebilir bir kaynak dizin seçin.\n' >&2
      return 1
    fi
    canonical_source="$(cd -- "$source_dir" && pwd -P)" || return 1
    if [[ "$mode" == backup ]]; then
      if [[ -z "$output_archive" ]]; then
        printf 'Çıktı arşiv yolunu belirtin.\n' >&2
        return 1
      fi
      if [[ -e "$output_archive" || -L "$output_archive" ]]; then
        printf 'Çıktı yolu zaten mevcut; farklı bir yol seçin: %s\n' "$output_archive" >&2
        return 1
      fi
      [[ "$verify_after" == true ]] && command_args+=(--verify)
    else
      command_args+=(--dry-run)
    fi
  fi

  case "$method" in
    auto|none) ;;
    zstd-fast) required_tools+=(zstd) ;;
    *) required_tools+=("$method") ;;
  esac
  for tool in "${required_tools[@]}"; do
    if ! command -v "$tool" >/dev/null 2>&1; then
      printf 'Gerekli araç bulunamadı: %s\n' "$tool" >&2
      return 1
    fi
  done
  if [[ "$(tar --version 2>/dev/null)" != *'GNU tar'* ]]; then
    printf 'Bu script GNU tar gerektirir.\n' >&2
    return 1
  fi
  if [[ "$mode" != verify && "$(find --version 2>/dev/null)" != *'GNU findutils'* ]]; then
    printf 'Bu script GNU find gerektirir.\n' >&2
    return 1
  fi

  [[ "$method" != auto ]] && command_args+=(--compression "$method")
  [[ "$verbose" == true ]] && command_args+=(--verbose)
  [[ -n "$log_path" ]] && command_args+=("--log-file=$log_path")
  command_args+=(--)
  case "$mode" in
    verify) command_args+=("$existing_archive") ;;
    backup) command_args+=("$output_archive" "$canonical_source" "${excludes[@]}") ;;
    dry-run) command_args+=("$canonical_source" "${excludes[@]}") ;;
  esac
  return 0
}

run_backup() {
  local status
  if ! build_command; then
    pause_menu
    return 0
  fi
  printf '\nÇalıştırılan komut: '
  printf '%q ' "${command_args[@]}"
  printf '\n\n'
  if "${command_args[@]}"; then
    status=0
    printf '\nİşlem başarıyla tamamlandı.\n'
  else
    status=$?
    printf '\nİşlem hatayla tamamlandı.\n'
  fi
  printf 'Çıkış kodu: %s\n' "$status"
  pause_menu
}

while true; do
  active_compression="$compression"
  [[ "$mode" == verify ]] && active_compression="$verify_compression"
  printf '\n=== backup_home ===\n'
  printf '1) İşlem: %s\n' "$mode"
  printf '2) Kaynak dizin: %s\n' "${source_dir:-(boş)}"
  printf '3) Çıktı arşivi: %s\n' "${output_archive:-(boş)}"
  printf '4) Doğrulanacak mevcut arşiv: %s\n' "${existing_archive:-(boş)}"
  printf '5) Hariç tutulan yollar/desenler (%d)\n' "${#excludes[@]}"
  for exclusion in "${excludes[@]}"; do printf '   - %s\n' "$exclusion"; done
  printf '6) Sıkıştırma: %s\n' "$active_compression"
  printf '7) Yedekleme sonrası doğrulama: %s (yalnızca backup)\n' "$verify_after"
  printf '8) Ayrıntılı çıktı: %s\n' "$verbose"
  printf '9) Hata günlüğü: %s\n' "${log_path:-(kapalı)}"
  printf 'r) Çalıştır   h) Script yardımı   q/0/Enter) Ana menü\n'
  printf 'backup: kaynak + çıktı; dry-run: kaynak; verify: mevcut arşiv.\n'
  read -r -p 'Seçim: ' selection || break
  case "$selection" in
    1) edit_mode ;;
    2) edit_path source_dir ;;
    3) edit_path output_archive ;;
    4) edit_path existing_archive ;;
    5) edit_excludes ;;
    6) edit_compression ;;
    7)
      if [[ "$mode" == backup ]]; then
        if [[ "$verify_after" == true ]]; then verify_after=false; else verify_after=true; fi
      else
        printf 'Bu seçenek yalnızca yedek oluştururken kullanılır.\n'
      fi
      ;;
    8) if [[ "$verbose" == true ]]; then verbose=false; else verbose=true; fi ;;
    9) edit_path log_path ;;
    r) run_backup ;;
    h) bash "$backup_script" --help; pause_menu ;;
    q|0|'') break ;;
    *) printf 'Geçersiz seçim.\n' ;;
  esac
done
)
