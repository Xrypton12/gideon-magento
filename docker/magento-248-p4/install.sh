#!/usr/bin/env bash
# One-shot: Composer project + setup:install into /var/www/html (same flow as host bin/setup-install).
set -euo pipefail
cd /var/www/html

if [[ -f pub/index.php ]]; then
  echo "Magento already installed (pub/index.php exists). Nothing to do."
  exit 0
fi

if [[ ! -f /var/www/.composer/auth.json ]]; then
  echo "ERROR: repo.magento.com auth missing. Mount keys at ~/.composer/auth.json (container: /var/www/.composer/auth.json)." >&2
  exit 1
fi

export COMPOSER_ALLOW_SUPERUSER="${COMPOSER_ALLOW_SUPERUSER:-1}"
export COMPOSER_MEMORY_LIMIT=-1

composer self-update --2.9.4 2>/dev/null || composer self-update --2.9.3 2>/dev/null || true

TMP="$(mktemp -d /tmp/magentocreate.XXXXXX)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

echo ">> composer create-project magento/project-community-edition:2.4.8-p4 (this takes several minutes)..."
composer create-project \
  --repository=https://repo.magento.com/ \
  magento/project-community-edition:2.4.8-p4 \
  "$TMP"

echo ">> Merging into /var/www/html ..."
shopt -s dotglob
cp -a "${TMP}/." /var/www/html/
shopt -u dotglob

if [[ ! -f /var/www/html/nginx.conf ]] && [[ -f /var/www/html/nginx.conf.sample ]]; then
  cp /var/www/html/nginx.conf.sample /var/www/html/nginx.conf
fi

echo ">> Ownership for app user (uid 1000) ..."
chown -R 1000:1000 /var/www/html

BASE_URL="${MAGENTO_BASE_URL:?}"
BASE_URL_SECURE="${MAGENTO_BASE_URL_SECURE:?}"

echo ">> bin/magento setup:install ..."
runuser -u app -- php bin/magento setup:install \
  --db-host="${MYSQL_HOST}" \
  --db-name="${MYSQL_DATABASE}" \
  --db-user="${MYSQL_USER}" \
  --db-password="${MYSQL_PASSWORD}" \
  --base-url="${BASE_URL}" \
  --base-url-secure="${BASE_URL_SECURE}" \
  --backend-frontname="${MAGENTO_ADMIN_FRONTNAME}" \
  --admin-firstname="${MAGENTO_ADMIN_FIRST_NAME}" \
  --admin-lastname="${MAGENTO_ADMIN_LAST_NAME}" \
  --admin-email="${MAGENTO_ADMIN_EMAIL}" \
  --admin-user="${MAGENTO_ADMIN_USER}" \
  --admin-password="${MAGENTO_ADMIN_PASSWORD}" \
  --language="${MAGENTO_LOCALE}" \
  --currency="${MAGENTO_CURRENCY}" \
  --timezone="${MAGENTO_TIMEZONE}" \
  --amqp-host="${RABBITMQ_HOST}" \
  --amqp-port="${RABBITMQ_PORT}" \
  --amqp-user="${RABBITMQ_DEFAULT_USER}" \
  --amqp-password="${RABBITMQ_DEFAULT_PASS}" \
  --amqp-virtualhost="${RABBITMQ_DEFAULT_VHOST}" \
  --cache-backend=redis \
  --cache-backend-redis-server="${REDIS_CACHE_BACKEND_SERVER}" \
  --cache-backend-redis-db="${REDIS_CACHE_BACKEND_DB}" \
  --page-cache=redis \
  --page-cache-redis-server="${REDIS_PAGE_CACHE_SERVER}" \
  --page-cache-redis-db="${REDIS_PAGE_CACHE_DB}" \
  --session-save=redis \
  --session-save-redis-host="${REDIS_SESSION_SAVE_HOST}" \
  --session-save-redis-log-level=4 \
  --session-save-redis-db=2 \
  --elasticsearch-host="${ES_HOST}" \
  --elasticsearch-port="${ES_PORT}" \
  --opensearch-host="${OPENSEARCH_HOST}" \
  --opensearch-port="${OPENSEARCH_PORT}" \
  --search-engine=opensearch \
  --use-rewrites=1 \
  --consumers-wait-for-messages=0 \
  --cleanup-database \
  --no-interaction

echo ">> Done."
