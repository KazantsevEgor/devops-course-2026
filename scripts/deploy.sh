#!/usr/bin/env bash
set -euo pipefail

case $#:$* in
    0:) preview=() ;;
    1:--dry-run) preview=(--dry-run) ;;
    *) printf 'Использование: %s [--dry-run]\n' "$0" >&2; exit 1 ;;
esac
repo=$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)
if [[ ! -f "$repo/site/index.html" ]]; then
    printf 'Отсутствует site/index.html\n' >&2
    exit 1
fi
if [[ -n $(git -C "$repo" status --porcelain --untracked-files=normal) ]]; then
    printf 'Перед деплоем зафиксируйте изменения в Git\n' >&2
    exit 1
fi
dest=${DEPLOY_DESTINATION:-devops:/var/www/devops-site/}
url=${DEPLOY_URL:-https://devops.local/}
ca=${DEPLOY_CA:-$HOME/devops.crt}
resolve=${DEPLOY_RESOLVE:-}
rsync -avz --delete --chmod=D755,F644 "${preview[@]}" "$repo/site/" "$dest" || exit 1
if ((${#preview[@]})); then
    exit 0
fi
tls=(--cacert "$ca")
if [[ -n "$resolve" ]]; then
    tls+=(--resolve "$resolve")
fi
if ! curl --fail --silent --show-error --max-time 10 "${tls[@]}" -o /dev/null "$url"; then
    printf 'Ошибка проверки HTTPS после доставки\n' >&2
    exit 1
fi
git -C "$repo" rev-parse --short HEAD
