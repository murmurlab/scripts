#! /bin/bash

# --- Global state ---
script_name="${0##*/}"

dry_run=false
verify_archive=false
verify_only=false
verbose=false
compression_method="gzip"
compression_explicit=false
compression_binary=""
error_log_file=""
source_dir=""
output_archive=""
output_dir=""
final_archive=""
find_exit_code=0
tar_exit_code=0
verify_exit_code=0
scanned_entry_count=0
entries_to_archive_count=0
archived_entry_count=0
vanished_entry_count=0

declare -a positional_args=()
declare -a exclude_paths=()
declare -a normalized_exclude_paths=()
declare -a tar_exclude_args=()
declare -a tar_compression_args=()
declare -a tar_args=()
declare -a scanned_entries=()
declare -a entries_to_archive=()
declare -a archived_entries=()

# --- Help & path utilities ---
show_short_usage() {
	cat <<EOF
Usage: $0 [OPTIONS] <OUTPUT_ARCHIVE> <SOURCE_DIR> [EXCLUDE_PATH...]
       $0 -n|--dry-run [OPTIONS] [OUTPUT_ARCHIVE] <SOURCE_DIR> [EXCLUDE_PATH...]
       $0 -t|--verify [OPTIONS] <ARCHIVE_FILE>
Run '$0 --help' for detailed usage and options.
EOF
}

show_help() {
	cat <<EOF
${script_name} - Create compressed, timestamped tar backups of a directory

USAGE:
  $0 [OPTIONS] <OUTPUT_ARCHIVE> <SOURCE_DIR> [EXCLUDE_PATH...]
  $0 -n|--dry-run [OPTIONS] [OUTPUT_ARCHIVE] <SOURCE_DIR> [EXCLUDE_PATH...]
  $0 -t|--verify [OPTIONS] <ARCHIVE_FILE>

ARGUMENTS:
  OUTPUT_ARCHIVE          Target archive file path. Parent directories are created
                          automatically via 'mkdir -p'. Upon completion, a timestamp
                          (DDMMYYYYTHHMMSS) is inserted before the archive extension.
                          Optional in dry-run mode.
  SOURCE_DIR              Source directory to scan and back up (must exist & be readable).
  EXCLUDE_PATH...         Optional path(s) or pattern(s) passed to tar via '--exclude='.
  ARCHIVE_FILE            Existing archive to test in standalone '--verify' mode.

OPTIONS:
  -c, --compression <METHOD>
                          Select compression algorithm (default: gzip).
                          Accepts: gzip (gz), pigz, bzip2 (bz2), xz,
                                   zstd (zst), zstd-fast (zst-fast, zstd1), none (off).
  -n, --dry-run, --check  Verify backup pipeline by archiving to /dev/null.
                          Skips directory creation, archive writing, and rename.
  -t, --verify, --test    Run archive integrity verification ('tar -t' read-through
                          test). With <OUTPUT_ARCHIVE> <SOURCE_DIR>, verifies both
                          archive stream integrity and that every scanned non-excluded
                          entry (file, symlink, directory) is present inside the archive
                          before renaming; with a single <ARCHIVE_FILE>, verifies an
                          existing archive (auto-detecting compression unless '-c' is
                          specified). Cannot be combined with '-n'.
  -v, --verbose           Show configuration summary, scanned entry count, tar entry list,
                          and rename output on stdout. By default, only errors are
                          printed to stderr.
  -l, --log-file <FILE>   Write find/tar error output to FILE instead of stderr.
  -h, --help              Display this detailed help message and exit.
  --                      Stop parsing options; treat remaining arguments as positional.

COMPRESSION METHODS:
  gzip      (gz)           Standard gzip compression (default; single-threaded).
  pigz                     Multi-threaded gzip compression (all CPU cores).
  bzip2     (bz2)          Higher compression ratio than gzip, slower.
  xz                       Very high compression ratio (multi-threaded: xz -T0).
  zstd      (zst)          Fast modern compression (multi-threaded: zstd -T0).
  zstd-fast (zst-fast,     Maximum speed compression (multi-threaded: zstd -T0 -1).
             zstd1)
  none      (tar, off)     No compression (plain tar archive).

BEHAVIOR:
  1. Validates CLI options, compression tool availability, and SOURCE_DIR.
  2. Creates target parent directory via 'mkdir -p' (normal mode only).
  3. Prunes excluded paths during 'find' and collects readable files, symlinks
     (including broken links), and readable directories into 'scanned_entries' /
     'entries_to_archive' (reused for archiving and verification).
  4. Pipes NUL-delimited 'entries_to_archive' paths into
     'tar --no-recursion --ignore-failed-read' (preserving directory permissions,
     empty directories, and symlinks while tolerating ephemeral files that vanish
     during a live backup).
  5. Verifies tar exit status, non-empty output archive, optional archive integrity
     and entry-membership check ('--verify'; warns on entries that vanished from
     disk during backup, fails if any existing entry is missing), and non-colliding
     final path before renaming with a timestamp.

EXAMPLES:
  # Standard gzip backup excluding ~/tmp and ~/sgoinfre:
  $0 ~/tmp/homeless.tar.gz ~/ ~/tmp ~/sgoinfre

  # Fast zstd backup with verbose output:
  $0 -v -c zstd ~/backups/home.tar.zst ~/ ~/tmp ~/sgoinfre

  # Maximum-speed multi-core zstd backup with integrity test before rename:
  $0 -t -c zstd-fast ~/backups/home.tar.zst ~/ ~/tmp ~/sgoinfre

  # Multi-threaded pigz backup redirecting errors to a log file:
  $0 -c pigz -l ~/backup_errors.log ~/backups/home.tar.gz ~/ ~/tmp ~/sgoinfre

  # Backup with post-creation integrity test before rename:
  $0 -t -c zstd ~/backups/home.tar.zst ~/ ~/tmp ~/sgoinfre

  # Standalone integrity check on an existing archive:
  $0 -t -v ~/backups/home_30112026T163300.tar.zst

  # Dry-run verification without an output archive path:
  $0 -n ~/ ~/tmp ~/sgoinfre

  # Dry-run verification keeping the full backup command intact:
  $0 -n -c zstd ~/tmp/homeless.tar.zst ~/ ~/tmp ~/sgoinfre

EXIT STATUS:
  0   Completed cleanly without errors.
  1   Invalid usage/options, missing path/compressor, pre-mv check failure,
      find error, or non-fatal tar warning (e.g. file changed during read).
  2   Fatal tar error or archive integrity verification failure (archive not renamed).
EOF
}

build_timestamped_path() {
	local archive_path="$1"
	local timestamp_str="$2"
	local archive_dir archive_base archive_stem archive_ext

	archive_dir="$(dirname -- "$archive_path")"
	archive_base="$(basename -- "$archive_path")"

	case "$archive_base" in
		*.tar.gz|*.tar.bz2|*.tar.xz|*.tar.zst|*.tar.lz4|*.tar.lzma|*.tar.Z)
			archive_ext=".tar.${archive_base##*.}"
			archive_stem="${archive_base%"$archive_ext"}"
			;;
		?*.*)
			archive_ext=".${archive_base##*.}"
			archive_stem="${archive_base%"$archive_ext"}"
			;;
		*)
			archive_ext=""
			archive_stem="$archive_base"
			;;
	esac

	if [ "$archive_dir" = "/" ]; then
		printf '/%s' "${archive_stem}_${timestamp_str}${archive_ext}"
	elif [ "$archive_dir" = "." ] && [[ "$archive_path" != ./* ]]; then
		printf '%s' "${archive_stem}_${timestamp_str}${archive_ext}"
	else
		printf '%s' "${archive_dir}/${archive_stem}_${timestamp_str}${archive_ext}"
	fi
}

# --- Argument parsing & configuration ---
parse_options() {
	positional_args=()
	while [ $# -gt 0 ]; do
		case "$1" in
			-c|--compression)
				if [ $# -lt 2 ] || [[ "$2" == -* ]]; then
					echo "error: option '$1' requires a compression method (gzip, pigz, bzip2, xz, zstd, zstd-fast, none)" >&2
					exit 1
				fi
				compression_method="$2"
				compression_explicit=true
				shift 2
				;;
			--compression=*)
				compression_method="${1#*=}"
				if [ -z "$compression_method" ]; then
					echo "error: option '--compression' requires a non-empty method" >&2
					exit 1
				fi
				compression_explicit=true
				shift
				;;
			-n|--dry-run|--check)
				dry_run=true
				shift
				;;
			-t|--verify|--test)
				verify_archive=true
				shift
				;;
			-v|--verbose)
				verbose=true
				shift
				;;
			-l|--log-file)
				if [ $# -lt 2 ] || [[ "$2" == -* ]]; then
					echo "error: option '$1' requires a file path" >&2
					exit 1
				fi
				error_log_file="$2"
				shift 2
				;;
			--log-file=*)
				error_log_file="${1#*=}"
				if [ -z "$error_log_file" ]; then
					echo "error: option '--log-file' requires a non-empty file path" >&2
					exit 1
				fi
				shift
				;;
			-h|--help)
				show_help
				exit 0
				;;
			--)
				shift
				positional_args+=("$@")
				break
				;;
			-*)
				echo "error: unknown option: $1" >&2
				show_short_usage >&2
				exit 1
				;;
			*)
				positional_args+=("$1")
				shift
				;;
		esac
	done
}

validate_option_combinations() {
	if [ "$dry_run" = true ] && [ "$verify_archive" = true ]; then
		echo "error: options '--dry-run' and '--verify' cannot be used together (dry-run writes to /dev/null)" >&2
		exit 1
	fi
}

configure_compression() {
	local requested_method="${1,,}"

	case "$requested_method" in
		gzip|gz)
			compression_method="gzip"
			compression_binary="gzip"
			tar_compression_args=("--gzip")
			;;
		pigz)
			compression_method="pigz"
			compression_binary="pigz"
			tar_compression_args=("--use-compress-program=pigz")
			;;
		bzip2|bz2)
			compression_method="bzip2"
			compression_binary="bzip2"
			tar_compression_args=("--bzip2")
			;;
		xz)
			compression_method="xz"
			compression_binary="xz"
			tar_compression_args=("--use-compress-program=xz -T0")
			;;
		zstd|zst)
			compression_method="zstd"
			compression_binary="zstd"
			tar_compression_args=("--use-compress-program=zstd -T0")
			;;
		zstd-fast|zst-fast|zstd1)
			compression_method="zstd-fast"
			compression_binary="zstd"
			tar_compression_args=("--use-compress-program=zstd -T0 -1")
			;;
		none|tar|off)
			compression_method="none"
			compression_binary=""
			tar_compression_args=()
			;;
		*)
			echo "error: unsupported compression method: '$1' (supported: gzip, pigz, bzip2, xz, zstd, zstd-fast, none)" >&2
			exit 1
			;;
	esac

	if [ -n "$compression_binary" ] && ! command -v "$compression_binary" >/dev/null 2>&1; then
		echo "error: required compression tool not found in PATH: $compression_binary" >&2
		exit 1
	fi
}

resolve_positional_args() {
	exclude_paths=()
	verify_only=false
	if [ "$dry_run" = true ]; then
		if [ $# -lt 1 ]; then
			echo "error: missing required argument: <SOURCE_DIR>" >&2
			show_short_usage >&2
			exit 1
		fi
		output_archive="/dev/null"
		if [ $# -ge 2 ] && [ ! -d "$1" ] && [ -d "$2" ]; then
			source_dir="$2"
			exclude_paths=("${@:3}")
		else
			source_dir="$1"
			exclude_paths=("${@:2}")
		fi
	elif [ "$verify_archive" = true ] && [ $# -eq 1 ]; then
		verify_only=true
		output_archive="$1"
	else
		if [ $# -lt 2 ]; then
			if [ "$verify_archive" = true ]; then
				echo "error: missing required arguments: <ARCHIVE_FILE> or <OUTPUT_ARCHIVE> <SOURCE_DIR>" >&2
			else
				echo "error: missing required arguments: <OUTPUT_ARCHIVE> <SOURCE_DIR>" >&2
			fi
			show_short_usage >&2
			exit 1
		fi
		output_archive="$1"
		source_dir="$2"
		exclude_paths=("${@:3}")
	fi
}

# --- Validation & target preparation ---
validate_source_dir() {
	if [ ! -d "$source_dir" ]; then
		echo "error: source directory does not exist: $source_dir" >&2
		exit 1
	fi
	if [ ! -r "$source_dir" ]; then
		echo "error: source directory is not readable: $source_dir" >&2
		exit 1
	fi
	while [[ "$source_dir" == */ && "$source_dir" != "/" ]]; do
		source_dir="${source_dir%/}"
	done
	if [ -L "$source_dir" ]; then
		source_dir="${source_dir}/"
	fi
}

prepare_output_target() {
	if [ -d "$output_archive" ]; then
		echo "error: output archive path is an existing directory: $output_archive" >&2
		exit 1
	fi
	output_dir="$(dirname -- "$output_archive")"
	if ! mkdir -p -- "$output_dir"; then
		echo "error: failed to create target directory: $output_dir" >&2
		exit 1
	fi
	if [ ! -w "$output_dir" ]; then
		echo "error: target directory is not writable: $output_dir" >&2
		exit 1
	fi
}

prepare_error_log() {
	if [ -z "$error_log_file" ]; then
		return 0
	fi
	local log_dir
	log_dir="$(dirname -- "$error_log_file")"
	if ! mkdir -p -- "$log_dir" || ! : > "$error_log_file"; then
		echo "error: cannot initialize log file: $error_log_file" >&2
		exit 1
	fi
}

# --- Scanning & archiving ---
normalize_exclude_paths() {
	normalized_exclude_paths=()
	local raw_pattern clean_pattern
	for raw_pattern in "${exclude_paths[@]}"; do
		clean_pattern="$raw_pattern"
		while [[ "$clean_pattern" == */ && "$clean_pattern" != "/" ]]; do
			clean_pattern="${clean_pattern%/}"
		done
		if [ -n "$clean_pattern" ]; then
			normalized_exclude_paths+=("$clean_pattern")
		fi
	done
}

scan_source_dir() {
	scanned_entries=()
	local -a find_args=(-H "$source_dir")
	local pattern first_prune=true

	if [ "${#normalized_exclude_paths[@]}" -gt 0 ]; then
		find_args+=("(")
		for pattern in "${normalized_exclude_paths[@]}"; do
			if [ "$first_prune" = false ]; then
				find_args+=(-o)
			fi
			first_prune=false
			if [[ "$pattern" == /* ]]; then
				find_args+=(-path "$pattern")
			elif [[ "$pattern" == */* ]]; then
				find_args+=(-path "$pattern" -o -path "*/$pattern")
			else
				find_args+=(-name "$pattern")
			fi
		done
		find_args+=(")" -prune -o)
	fi

	find_args+=("(" "(" -type f -readable ")" -o -type l -o "(" -type d -readable ")" ")" -print0)

	if [ -n "$error_log_file" ]; then
		mapfile -d '' -t scanned_entries < <(find "${find_args[@]}" 2>>"$error_log_file")
	else
		mapfile -d '' -t scanned_entries < <(find "${find_args[@]}")
	fi
	wait "$!"
	find_exit_code=$?
	scanned_entry_count=${#scanned_entries[@]}
}

is_path_excluded() {
	local candidate_path="$1"
	local pattern

	for pattern in "${normalized_exclude_paths[@]}"; do
		if [ "$pattern" = "/" ]; then
			if [[ "$candidate_path" == /* ]]; then
				return 0
			fi
		elif [[ "$pattern" == /* ]]; then
			if [[ "$candidate_path" == $pattern || "$candidate_path" == $pattern/* ]]; then
				return 0
			fi
		else
			if [[ "$candidate_path" == $pattern || "$candidate_path" == $pattern/* || "$candidate_path" == */$pattern || "$candidate_path" == */$pattern/* ]]; then
				return 0
			fi
		fi
	done
	return 1
}

filter_excluded_entries() {
	entries_to_archive=()
	local entry_path

	if [ "${#normalized_exclude_paths[@]}" -eq 0 ]; then
		entries_to_archive=("${scanned_entries[@]}")
	else
		for entry_path in "${scanned_entries[@]}"; do
			if ! is_path_excluded "$entry_path"; then
				entries_to_archive+=("$entry_path")
			fi
		done
	fi
	entries_to_archive_count=${#entries_to_archive[@]}
}

emit_entries_to_archive() {
	if [ "${#entries_to_archive[@]}" -gt 0 ]; then
		printf '%s\0' "${entries_to_archive[@]}"
	fi
}

emit_expected_member_names() {
	if [ "${#entries_to_archive[@]}" -gt 0 ]; then
		printf '%s\n' "${entries_to_archive[@]}" | sed -e 's|^//*||' -e 's|//*$||' -e '/^$/d'
	fi
}

emit_archived_member_names() {
	if [ "${#archived_entries[@]}" -gt 0 ]; then
		printf '%s\n' "${archived_entries[@]}" | sed -e 's|^//*||' -e 's|//*$||' -e '/^$/d'
	fi
}

build_tar_args() {
	tar_exclude_args=("${normalized_exclude_paths[@]/#/--exclude=}")
	tar_args=(--no-recursion --ignore-failed-read)
	if [ "${#tar_exclude_args[@]}" -gt 0 ]; then
		tar_args+=("${tar_exclude_args[@]}")
	fi
	if [ "${#tar_compression_args[@]}" -gt 0 ]; then
		tar_args+=("${tar_compression_args[@]}")
	fi
	tar_args+=(-c)
	if [ "$verbose" = true ]; then
		tar_args+=(-v)
	fi
	tar_args+=(-f "$output_archive" -C "$source_dir" --null -T -)
}

print_verbose_summary() {
	if [ "$dry_run" = true ]; then
		echo "Mode:               dry-run"
	else
		echo "Mode:               backup"
	fi
	echo "Source dir:         $source_dir"
	echo "Output path:        $output_archive"
	echo "Compression:        $compression_method"
	echo "Verify:             $verify_archive"
	echo "Scanned entries:    $scanned_entry_count"
	echo "Entries to archive: $entries_to_archive_count"
	echo "Exclude paths:      ${exclude_paths[*]:-(none)}"
	echo "Tar excludes:       ${tar_exclude_args[*]:-(none)}"
	echo
}

run_tar_archive() {
	if [ -n "$error_log_file" ]; then
		emit_entries_to_archive | tar "${tar_args[@]}" 2>>"$error_log_file"
	else
		emit_entries_to_archive | tar "${tar_args[@]}"
	fi
	local -a pipe_statuses=("${PIPESTATUS[@]}")
	tar_exit_code=${pipe_statuses[1]}
}

# --- Post-archive verification & completion ---
finalize_dry_run() {
	if [ "$find_exit_code" -eq 0 ] && [ "$tar_exit_code" -eq 0 ]; then
		if [ "$verbose" = true ]; then
			echo "Dry-run completed successfully ($entries_to_archive_count entries checked, $scanned_entry_count scanned)."
		fi
		exit 0
	fi
	echo "error: dry-run finished with errors (find exit: $find_exit_code, tar exit: $tar_exit_code)" >&2
	if [ "$tar_exit_code" -ne 0 ]; then
		exit "$tar_exit_code"
	fi
	exit "$find_exit_code"
}

validate_archive_before_rename() {
	if [ "$tar_exit_code" -gt 1 ]; then
		echo "error: tar failed with fatal exit code $tar_exit_code; skipping rename." >&2
		exit "$tar_exit_code"
	elif [ "$tar_exit_code" -eq 1 ]; then
		echo "warning: tar finished with warnings (exit code 1)." >&2
	fi

	if [ ! -f "$output_archive" ]; then
		echo "error: expected archive file does not exist: $output_archive" >&2
		exit 1
	fi
	if [ ! -s "$output_archive" ]; then
		echo "error: created archive file is empty: $output_archive" >&2
		exit 1
	fi

	local timestamp
	timestamp="$(date "+%d%m%YT%H%M%S")"
	final_archive="$(build_timestamped_path "$output_archive" "$timestamp")"

	if [ "$output_archive" = "$final_archive" ]; then
		echo "error: computed destination path equals source archive path: $final_archive" >&2
		exit 1
	fi
	if [ -e "$final_archive" ]; then
		echo "error: destination archive already exists, refusing to overwrite: $final_archive" >&2
		exit 1
	fi
}

verify_archived_entries_membership() {
	local target_archive="$1"
	local -a candidate_missing_entries=()
	local -a real_missing_entries=()
	local -a vanished_entries=()
	local member_name disk_path
	local real_missing_count=0 vanished_count=0
	local display_limit=20
	local idx=0

	mapfile -t candidate_missing_entries < <(
		LC_ALL=C comm -23 \
			<(emit_expected_member_names | LC_ALL=C sort -u) \
			<(emit_archived_member_names | LC_ALL=C sort -u)
	)

	for member_name in "${candidate_missing_entries[@]}"; do
		if [[ "$source_dir" == /* ]]; then
			disk_path="/${member_name}"
		else
			disk_path="$member_name"
		fi

		if [ -e "$disk_path" ] || [ -L "$disk_path" ]; then
			real_missing_entries+=("$member_name")
		else
			vanished_entries+=("$member_name")
		fi
	done

	vanished_count=${#vanished_entries[@]}
	real_missing_count=${#real_missing_entries[@]}
	vanished_entry_count=$vanished_count

	if [ "$vanished_count" -gt 0 ]; then
		echo "warning: ${vanished_count} entry(ies) vanished during backup and were skipped:" >&2
		for ((idx = 0; idx < vanished_count; idx++)); do
			if [ "$verbose" = false ] && [ "$idx" -ge "$display_limit" ]; then
				echo "  ... and $((vanished_count - display_limit)) more vanished entry(ies) (use -v to list all)" >&2
				break
			fi
			echo "  - ${vanished_entries[$idx]}" >&2
		done
	fi

	if [ "$real_missing_count" -gt 0 ]; then
		echo "error: archive membership verification failed: ${real_missing_count} expected entry(ies) missing from '$target_archive'" >&2
		for ((idx = 0; idx < real_missing_count; idx++)); do
			if [ "$verbose" = false ] && [ "$idx" -ge "$display_limit" ]; then
				echo "  ... and $((real_missing_count - display_limit)) more missing entry(ies) (use -v to list all)" >&2
				break
			fi
			echo "  - ${real_missing_entries[$idx]}" >&2
		done
		exit 2
	fi
}

verify_archive_integrity() {
	local target_archive="$1"
	local -a verify_tar_args=()
	vanished_entry_count=0

	if [ ! -e "$target_archive" ]; then
		echo "error: archive file does not exist: $target_archive" >&2
		exit 1
	fi
	if [ ! -f "$target_archive" ]; then
		echo "error: archive path is not a regular file: $target_archive" >&2
		exit 1
	fi
	if [ ! -r "$target_archive" ]; then
		echo "error: archive file is not readable: $target_archive" >&2
		exit 1
	fi
	if [ ! -s "$target_archive" ]; then
		echo "error: archive file is empty: $target_archive" >&2
		exit 1
	fi

	if [ "${#tar_compression_args[@]}" -gt 0 ]; then
		verify_tar_args+=("${tar_compression_args[@]}")
	fi
	verify_tar_args+=(--quoting-style=literal -t -f "$target_archive")

	if [ "$verbose" = true ]; then
		if [ "$verify_only" = true ]; then
			echo "Mode:          verify"
			echo "Archive:       $target_archive"
			if [ "$compression_explicit" = true ]; then
				echo "Compression:   $compression_method"
			else
				echo "Compression:   auto"
			fi
		else
			echo "Verifying archive integrity and entry membership: $target_archive"
		fi
	fi

	archived_entries=()
	if [ -n "$error_log_file" ]; then
		mapfile -t archived_entries < <(tar "${verify_tar_args[@]}" 2>>"$error_log_file")
	else
		mapfile -t archived_entries < <(tar "${verify_tar_args[@]}")
	fi
	wait "$!"
	verify_exit_code=$?
	archived_entry_count=${#archived_entries[@]}

	if [ "$verify_exit_code" -ne 0 ]; then
		echo "error: archive integrity verification failed (tar exit: $verify_exit_code): $target_archive" >&2
		exit "$verify_exit_code"
	fi

	if [ "$verify_only" = false ]; then
		verify_archived_entries_membership "$target_archive"
	fi

	if [ "$verbose" = true ]; then
		if [ "$verify_only" = true ]; then
			echo "Integrity check passed: $target_archive (${archived_entry_count} entries verified)."
		elif [ "$vanished_entry_count" -gt 0 ]; then
			local verified_present_count=$((entries_to_archive_count - vanished_entry_count))
			echo "Integrity check passed: $target_archive (${verified_present_count}/${entries_to_archive_count} expected entries verified in archive; ${vanished_entry_count} vanished during backup)."
		else
			echo "Integrity check passed: $target_archive (${entries_to_archive_count}/${entries_to_archive_count} expected entries verified in archive)."
		fi
	fi
}

rename_archive_with_timestamp() {
	local -a mv_args=()
	if [ "$verbose" = true ]; then
		mv_args+=(-v)
	fi

	if ! mv "${mv_args[@]}" -- "$output_archive" "$final_archive"; then
		echo "error: failed to rename archive '$output_archive' to '$final_archive'" >&2
		exit 1
	fi

	if [ "$verbose" = true ]; then
		echo "Backup created: $final_archive ($entries_to_archive_count entries archived)"
	fi
}

finalize_backup() {
	validate_archive_before_rename
	if [ "$verify_archive" = true ]; then
		verify_archive_integrity "$output_archive"
	fi
	rename_archive_with_timestamp

	if [ "$tar_exit_code" -ne 0 ]; then
		exit "$tar_exit_code"
	fi
	if [ "$find_exit_code" -ne 0 ]; then
		echo "error: directory scan completed with errors (find exit: $find_exit_code)" >&2
		exit "$find_exit_code"
	fi
	exit 0
}

# --- Entry point ---
main() {
	parse_options "$@"
	validate_option_combinations
	if [ "$compression_explicit" = true ]; then
		configure_compression "$compression_method"
	fi
	resolve_positional_args "${positional_args[@]}"

	if [ "$verify_only" = true ]; then
		prepare_error_log
		verify_archive_integrity "$output_archive"
		exit 0
	fi

	if [ "$compression_explicit" = false ]; then
		configure_compression "$compression_method"
	fi

	validate_source_dir
	if [ "$dry_run" = false ]; then
		prepare_output_target
	fi
	prepare_error_log

	normalize_exclude_paths
	scan_source_dir
	filter_excluded_entries
	build_tar_args
	if [ "$verbose" = true ]; then
		print_verbose_summary
	fi
	run_tar_archive

	if [ "$dry_run" = true ]; then
		finalize_dry_run
	else
		finalize_backup
	fi
}

main "$@"
