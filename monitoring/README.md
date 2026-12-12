# Мониторинг учебной Ubuntu

На VM создайте файл `.env` с правами 600 и параметром `GF_SECURITY_ADMIN_PASSWORD`. Храните пароль только на VM. Проверьте конфигурацию командой `docker compose config -q` и запустите стек командой `docker compose up -d`.

Порты Prometheus 9090 и Grafana 3000 привязаны к loopback VM. Для браузера перенаправьте их через SSH, например `ssh -N -L 9090:127.0.0.1:9090 -L 3000:127.0.0.1:3000 devops`. Импортируйте `dashboard.json` в Grafana и выберите источник с UID `prometheus-lab`.

Команда `docker compose down` останавливает стек и сохраняет тома. В `prometheus-data` хранится история метрик, а в `grafana-data` — настройки Grafana и сохранённые дашборды.
