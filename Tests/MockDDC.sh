#!/bin/bash
set -eu
[[ $1 == display && $2 == uuid=00000000-0000-4000-8000-000000000001 && $4 == luminance ]] || exit 2
case "$3" in
  get) [[ $# == 4 ]] && printf '%s\n' "${MOCK_CURRENT-55}" ;;
  max) [[ $# == 4 ]] && printf '%s\n' "${MOCK_MAXIMUM-100}" ;;
  set) [[ $# == 5 ]] && printf 'Writing %s\n' "${MOCK_ACK-$5}" ;;
  *) exit 2 ;;
esac
