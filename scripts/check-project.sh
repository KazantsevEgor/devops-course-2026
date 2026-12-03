#!/usr/bin/env bash
set -eu

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
status=0
for file in README.md about_me.md goals.md docs/project.md docs/tasks.md; do
    if [[ ! -s "$root/$file" ]]; then
        printf 'Отсутствует или пустой файл: %s\n' "$file" >&2
        status=1
    fi
done

if (( status == 0 )); then
    printf 'Структура репозитория в порядке.\n'
fi
exit "$status"
