#!/bin/sh
# Refuse to replace an existing release with a different firmware variant.
set -eu

if [ "$#" -ne 2 ]; then
	echo "Usage: $0 <release-tag> <ipv4|ipv6>" >&2
	exit 2
fi

tag=$1
variant=$2
repository=${GITHUB_REPOSITORY:-}

case "$variant" in
	ipv4)
		expected='IPv4-only (default)'
		other='IPv6-enabled'
		;;
	ipv6)
		expected='IPv6-enabled'
		other='IPv4-only (default)'
		;;
	*)
		echo "error: variant must be ipv4 or ipv6" >&2
		exit 2
		;;
esac

if [ -n "$repository" ]; then
	repo_args="--repo $repository"
else
	repo_args=""
fi

# shellcheck disable=SC2086
body=$(gh release view "$tag" $repo_args --json body --jq .body 2>/dev/null) || {
	echo "No existing release at $tag; variant $variant is eligible to publish."
	exit 0
}

case "$body" in
	*"$expected"*)
		echo "Existing release $tag already contains the $variant variant."
		;;
	*"$other"*|*)
		if [ -n "$body" ]; then
			echo "error: existing release $tag does not contain the requested $variant variant" >&2
			exit 1
		fi
		echo "No existing release metadata; variant $variant is eligible to publish."
		;;
esac
