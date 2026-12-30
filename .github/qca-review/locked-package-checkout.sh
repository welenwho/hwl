# SPDX-License-Identifier: MIT
# Sourced via BASH_ENV only for the unmodified production Packages.sh.
# Replace its shallow branch clone with the same pinned checkout used in review.
git() {
	local url destination revision
	if [[ $# != 7 || $1 != clone || $2 != --depth=1 || $3 != --single-branch || $4 != --branch ]]; then
		printf 'Unexpected git command in locked package checkout: %s\n' "${1:-<none>}" >&2
		return 1
	fi
	url=$6
	destination=$7
	revision=$(awk -v url="$url" '$1 == url { print $2 }' "${WRT_PACKAGE_LOCK:?}") || return 1
	if [[ ! $revision =~ ^[0-9a-f]{40}$ ]]; then
		printf 'Missing or ambiguous package lock: %s\n' "$url" >&2
		return 1
	fi
	mkdir "$destination" &&
		command git init -q "$destination" &&
		command git -C "$destination" remote add origin "$url" &&
		command git -C "$destination" fetch --no-tags --depth=1 origin "$revision" &&
		command git -C "$destination" checkout -q --detach FETCH_HEAD &&
		[[ $(command git -C "$destination" rev-parse HEAD) == "$revision" ]] || return 1
	printf '%s %s\n' "$url" "$revision" >> "${WRT_PACKAGE_REVISIONS:?}"
}
