#!/usr/bin/env bash
# Проверка фактического состояния nlvomsktest.ru (Witty Erinome, 88.218.168.211)
# против ожидаемого по плейбукам itinfra.
# Запуск: ssh root@nlvomsktest.ru 'bash -s' < check/nlvomsktest.sh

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

hr "MariaDB"
systemctl is-active mariadb 2>/dev/null
mysql --version 2>/dev/null
mysql -u xwiki -pxwiki -e "SHOW DATABASES;" 2>&1 | head -10

hr "Solr 9.10.0"
systemctl is-enabled solr 2>/dev/null; systemctl is-active solr 2>/dev/null
ls -d /opt/solr-* 2>/dev/null
curl -sS -o /dev/null -w 'Solr HTTP %{http_code}\n' http://localhost:8983/solr/ || echo "нет ответа"
echo "--- ядра в /var/solr/data ---"
ls /var/solr/data/ 2>/dev/null | grep -v '^$'

hr "Tomcat10 / XWiki"
systemctl is-enabled tomcat10 2>/dev/null; systemctl is-active tomcat10 2>/dev/null
dpkg -l 'xwiki-*' 2>/dev/null | grep '^ii' | awk '{print $2, $3}'
curl -sS -o /dev/null -w 'XWiki HTTP %{http_code}\n' http://localhost:8080/xwiki/ || echo "нет ответа"
[ -f /etc/xwiki/xwiki.properties ] && grep -E '^solr\.(type|remote\.baseURL|embedded\.indexing)' /etc/xwiki/xwiki.properties

hr "Java"
java -version 2>&1 | head -3

hr "pkdoverije (на тесте тоже по плейбуку)"
ls -la /var/www/pkdoverije 2>/dev/null | head -5

hr "Let's Encrypt сертификаты"
command -v certbot >/dev/null && certbot certificates 2>/dev/null | grep -E 'Certificate Name|Domains|Expiry'
ls /etc/letsencrypt/live/ 2>/dev/null

hr "Открытые порты (LISTEN)"
ss -tlnp 2>/dev/null | awk 'NR==1 || /LISTEN/'

hr "UFW"
ufw status 2>/dev/null || echo "ufw не установлен"

hr "Внешняя проверка доменов (с самого сервера)"
for d in nlvomsktest.ru xwiki.nlvomsktest.ru solr.nlvomsktest.ru pkdoverije.nlvomsktest.ru webdav.nlvomsktest.ru; do
  code=$(curl -sS -o /dev/null -w '%{http_code}' -m 5 "https://$d/" 2>/dev/null || echo '---')
  printf '  %-40s HTTPS %s\n' "$d" "$code"
done
