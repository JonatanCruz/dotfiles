#!/usr/bin/env bash
set -euo pipefail
[ "$(../indice.sh ../guia)" = "$(printf '%s\n' Agua Riego)" ]
