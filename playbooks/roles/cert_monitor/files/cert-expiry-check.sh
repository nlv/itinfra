#!/bin/bash
# Managed by ansible (role: cert_monitor). Do not edit manually.
#
# Проверка всех Let's Encrypt сертификатов на этом хосте.
# Если хоть один истекает раньше чем через WARN_DAYS дней — ОДНО сводное письмо.
# Если все в порядке — молча exit 0.
#
# Usage: cert-expiry-check.sh [WARN_DAYS] [RECIPIENT]
# Defaults: 14 дней, leon.v.nikitin@pravmail.ru

set -euo pipefail

WARN_DAYS="${1:-14}"
RECIPIENT="${2:-leon.v.nikitin@pravmail.ru}"

HOST="$(hostname -f 2>/dev/null || hostname)"
NOW_EPOCH="$(date +%s)"
WARN_EPOCH=$(( NOW_EPOCH + WARN_DAYS * 86400 ))

WARNINGS=()

shopt -s nullglob
for cert in /etc/letsencrypt/live/*/fullchain.pem; do
    END_DATE="$(openssl x509 -in "$cert" -enddate -noout | cut -d= -f2-)"
    END_EPOCH="$(date -d "$END_DATE" +%s)"
    DAYS_LEFT=$(( (END_EPOCH - NOW_EPOCH) / 86400 ))
    DOMAIN="$(basename "$(dirname "$cert")")"
    if [ "$END_EPOCH" -lt "$WARN_EPOCH" ]; then
        WARNINGS+=("$DOMAIN: осталось $DAYS_LEFT дн. (до $END_DATE)")
    fi
done
shopt -u nullglob

if [ "${#WARNINGS[@]}" -eq 0 ]; then
    exit 0
fi

SUBJECT_RAW="[$HOST] сертификаты скоро истекают: ${#WARNINGS[@]} шт."
# RFC 2047: non-ASCII в заголовках нужно кодировать в формате =?CHARSET?ENCODING?TEXT?=
# Яндекс (и большинство MTA/MUA) при виде сырого UTF-8 в Subject либо режут, либо игнорируют.
SUBJECT_ENCODED="=?UTF-8?B?$(printf '%s' "$SUBJECT_RAW" | base64 -w 0)?="

{
    echo "To: $RECIPIENT"
    echo "Subject: $SUBJECT_ENCODED"
    echo "MIME-Version: 1.0"
    echo "Content-Type: text/plain; charset=UTF-8"
    echo
    echo "Предупреждение о сроке действия SSL-сертификатов на $HOST"
    echo "(Критерий: меньше $WARN_DAYS дней до expiry.)"
    echo
    printf '  %s\n' "${WARNINGS[@]}"
    echo
    echo "Проверить все серты:    certbot certificates"
    echo "Продлить вручную:       certbot renew"
    echo "Принудительно продлить: certbot renew --force-renewal"
    echo
    echo "Autorenew должен делать это сам дважды в сутки (systemctl list-timers | grep certbot)."
    echo "Если срок вплотную — значит автотаймер либо падает, либо не запускается."
} | /usr/sbin/sendmail -t -f leon.v.nikitin@pravmail.ru
