# Учебный сервер Ubuntu

## 1. Виртуальная машина

Ubuntu Server 24.04 amd64 в VirtualBox. Первый адаптер — NAT, второй — Host-only. Начальный снимок — `01-clean-install`. Фактический адрес Host-only уточните через `ip -br addr`. Для этого стенда использовался 192.168.56.101.

## 2. Пользователь и ключи

Установите `openssh-server` и `ufw`. Создайте `devops` и добавьте его в группу `sudo`. Сгенерируйте пару Ed25519 на рабочем компьютере. Сохраните открытый ключ в `/home/devops/.ssh/authorized_keys`, права каталога 700 и файла 600. Сверьте ключ сервера по отпечатку. Проверьте новое SSH-подключение отдельным сеансом до отключения пароля.

## 3. Целевая конфигурация SSH

В `/etc/ssh/sshd_config.d/00-devops-hardening.conf` задайте `Port 2222`, `PermitRootLogin no`, `PubkeyAuthentication yes`, `PasswordAuthentication no`, `PermitEmptyPasswords no`, `MaxAuthTries 3`, `AllowUsers devops` и `X11Forwarding no`. Проверьте `sshd -t` и `sshd -T`. Если работает `ssh.socket`, синхронизируйте его с настройкой SSH и проверьте `ss -tlpn`. На этой VM управляющее перенаправление VirtualBox ещё направлено на порт гостя 22. Перенастройте его до завершения перехода, сохранив отдельный доступ к консоли VM.

## 4. Межсетевой экран

До включения UFW разрешите нужный порт SSH. Настройте `ufw default deny incoming`, `ufw default allow outgoing`, `ufw limit 2222/tcp`, `ufw allow 80/tcp`, `ufw allow 443/tcp` и `ufw logging medium`. Проверьте `ufw status verbose` и новый сеанс SSH.

## 5. Разрешение имён

В файле hosts управляющего компьютера укажите реальный IP Host-only и `devops.local`. На VM настройте имя `devops-vm` и локальное FQDN `devops-vm.devops.local` в /etc/hosts. На хосте проверьте разрешение имени средствами ОС.

## 6. Снимки

Целевые снимки `02-keys-configured` после проверки ключа и `03-ssh-hardened` после проверки ужесточённой конфигурации. Делайте их последовательно, на соответствующих этапах.

## 7. Аудит

Запустите `bash scripts/audit.sh` на VM. Параметры `ssh`, `web` и `docker` позволяют проверить отдельные части. Код 1 означает хотя бы одну непройденную проверку.

## 8. Веб-сервер

На Ubuntu установите `nginx` и `rsync`. Конфигурация ресурса `/etc/nginx/sites-available/devops-site` подключена ссылкой из `sites-enabled`. Включите редирект HTTP 301 на HTTPS и TLS 1.2/1.3. Файлы ресурса в `/var/www/devops-site` принадлежат `devops:devops`. Права каталогов 755, файлов 644.

```bash
sudo openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
  -keyout /etc/ssl/private/devops.key -out /etc/ssl/certs/devops.crt \
  -subj '/CN=devops.local' -addext 'subjectAltName=DNS:devops.local'
sudo chmod 600 /etc/ssl/private/devops.key
sudo chmod 644 /etc/ssl/certs/devops.crt
sudo nginx -t
sudo systemctl reload nginx
```

Запустите `bash scripts/deploy.sh --dry-run` из Git-рабочей копии. Затем `bash scripts/deploy.sh` доставляет сайт через SSH и проверяет HTTPS с сертификатом `~/devops.crt`. Снимок после проверки — `04-nginx-https`.

## 9. Контейнеризация

Docker Engine установлен из официального apt-репозитория Docker с плагином Compose. Проект в `/home/devops/app`, параметры хранятся в `.env` с правами 600. Из каталога проекта выполните `docker compose up -d --wait`. Приложение использует PostgreSQL по имени `db` в сети `backend`. Именованный том `app_db_data` сохраняет счётчик. Порт приложения 5000 слушает 127.0.0.1, порт 5432 наружу не опубликован.

Nginx направляет `/app/` на `http://127.0.0.1:5000/`. Проверьте `/app/health` и статическую страницу `/` по HTTPS, затем запустите аудит. Целевой снимок — `05-docker-compose`.
