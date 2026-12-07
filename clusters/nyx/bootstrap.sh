#!/usr/bin/env bash

set -e

GITHUB_TOKEN="$(gh auth token)"
export GITHUB_TOKEN

flux bootstrap github \
	--owner=joker9944 \
	--repository=k8s-config \
	--path=clusters/nyx/flux \
	--version=v2.9.5 \
	--personal
