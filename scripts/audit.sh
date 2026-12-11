#!/usr/bin/env bash
set -uo pipefail

section=${1:-all}
case "$section" in all|ssh|web|docker) ;; *) printf 'Использование: %s [all|ssh|web|docker]\n' "$0" >&2; exit 2 ;; esac
if (( EUID != 0 )); then
    exec sudo -- bash "$0" "$@"
fi
pass=0
fail=0

check() {
    local description=$1 expected=$2 actual=$3
    if [[ "$actual" == "$expected" ]]; then
        printf '  [OK]   %s\n' "$description"
        ((pass++))
    else
        printf '  [FAIL] %s (ожидалось «%s», получено «%s»)\n' "$description" "$expected" "$actual"
        ((fail++))
    fi
}

ssh_option() {
    awk -v option="$1" '$1 == option {print $2; exit}' <<< "$ssh_settings"
}

printf 'Аудит конфигурации %s\n' "$(hostname -f)"
if [[ "$section" == all || "$section" == ssh ]]; then
    printf '[1] SSH\n'
    ssh_settings=$(sshd -T) || exit 1
    check 'Вход root запрещён' no "$(ssh_option permitrootlogin)"
    check 'Парольная аутентификация отключена' no "$(ssh_option passwordauthentication)"
    check 'SSH использует порт 2222' 2222 "$(ssh_option port)"
    check 'Лимит попыток SSH' 3 "$(ssh_option maxauthtries)"
    printf '[2] Межсетевой экран\n'
    firewall=$(LC_ALL=C ufw status verbose) || exit 1
    check 'UFW активен' active "$(awk '$1 == "Status:" {print $2; exit}' <<< "$firewall")"
    check 'Политика входящего трафика' deny "$(awk '$1 == "Default:" {print $2; exit}' <<< "$firewall")"
    check 'Правило ограничения SSH' yes "$(grep -Eq '^2222/tcp[[:space:]]+LIMIT' <<< "$firewall" && echo yes || echo no)"
    printf '[3] Локальные учётные записи\n'
    awk -F: '$3 >= 1000 && $3 < 65534 {printf "  %s (uid=%s)\n",$1,$3}' /etc/passwd
fi

if [[ "$section" == all || "$section" == web ]]; then
    printf '[4] Веб-сервер\n'
    seconds=${AUDIT_CERT_MIN_SECONDS:-2592000}
    check 'Nginx активен' active "$(systemctl is-active nginx)"
    check 'Синтаксис Nginx' valid "$(nginx -t >/dev/null 2>&1 && echo valid || echo invalid)"
    check "Остаток срока сертификата не меньше $seconds секунд" valid "$(openssl x509 -in /etc/ssl/certs/devops.crt -noout -checkend "$seconds" >/dev/null && echo valid || echo invalid)"
    public_writes=$(find /var/www/devops-site -perm -o+w -print 2>/dev/null) || public_writes='ошибка чтения каталога'
    key_mode=$(stat -c '%a' /etc/ssl/private/devops.key 2>/dev/null) || key_mode='ключ недоступен'
    check 'Ресурс защищён от записи всеми, права ключа 600' '600:' "$key_mode:$public_writes"
fi

if [[ "$section" == all || "$section" == docker ]]; then
    printf '[5] Контейнеризация\n'
    check 'Docker активен' active "$(systemctl is-active docker)"
    check 'PostgreSQL отвечает' healthy "$(docker inspect -f '{{.State.Health.Status}}' app-db-1 2>/dev/null)"
    listeners=$(ss -H -ltn 'sport = :5000 or sport = :5432') || exit 1
    invalid=$(awk '$4 !~ /^127\.0\.0\.1:/ {print $4}' <<< "$listeners")
    check 'Нет внешних портов 5000 и 5432' '' "$invalid"
    check 'Файл /home/devops/app/.env с правами 600' 600 "$(stat -c '%a' /home/devops/app/.env 2>/dev/null)"
fi

printf 'Пройдено %s, не пройдено %s\n' "$pass" "$fail"
(( fail == 0 ))
