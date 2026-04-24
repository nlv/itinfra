#!/usr/bin/env bash
# Проверка фактического состояния nlvomsk.ru (Honest Cepheus, 109.73.206.36)
# против ожидаемого по плейбукам itinfra.
# Запуск: ssh root@nlvomsk.ru 'bash -s' < check/nlvomsk.sh

set -u
hr() { printf '\n=== %s ===\n' "$1"; }

hr "Hostname & OS"
hostname
cat /etc/os-release | grep -E '^(NAME|VERSION)='

hr "nginx"
systemctl is-enabled nginx 2>/dev/null; systemctl is-active nginx 2>/dev/null
nginx -v 2>&1
echo "--- sites-enabled ---"
ls -la /etc/nginx/sites-enabled/ 2>/dev/null
echo "--- модуль dav-ext установлен? ---"
dpkg -l libnginx-mod-http-dav-ext 2>/dev/null | tail -1

hr "Docker + rss-bridge"
which docker && docker --version
systemctl is-active docker 2>/dev/null
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}' 2>/dev/null
echo "--- rss-bridge отвечает на :3000? ---"
curl -sS -o /dev/null -w 'HTTP %{http_code}\n' http://localhost:3000/ || echo "нет ответа"

hr "Сайт pkdoverije"
ls -la /var/www/pkdoverije 2>/dev/null | head -5
[ -d /var/www/pkdoverije/.git ] && (cd /var/www/pkdoverije && git remote -v && git log -1 --format='%h %ai %s')

hr "WebDAV"
ls -la /var/www/webdav 2>/dev/null | head -5
ls -la /etc/nginx/.htpasswd 2>/dev/null

hr "Let's Encrypt сертификаты"
command -v certbot >/dev/null && certbot certificates 2>/dev/null | grep -E 'Certificate Name|Domains|Expiry'
ls /etc/letsencrypt/live/ 2>/dev/null

hr "Открытые порты (LISTEN)"
ss -tlnp 2>/dev/null | awk 'NR==1 || /LISTEN/'

hr "UFW"
ufw status 2>/dev/null || echo "ufw не установлен"

hr "Внешняя проверка доменов (с самого сервера)"
for d in nlvomsk.ru rssbridge.nlvomsk.ru pkdoverije.nlvomsk.ru webdav.nlvomsk.ru; do
  code=$(curl -sS -o /dev/null -w '%{http_code}' -m 5 "https://$d/" 2>/dev/null || echo '---')
  printf '  %-35s HTTPS %s\n' "$d" "$code"
done
