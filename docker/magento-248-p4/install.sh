#!/usr/bin/env bash
# One-shot: Composer project + setup:install into /var/www/html (same flow as host bin/setup-install).
set -euo pipefail
cd /var/www/html

if [[ -f app/etc/env.php ]]; then
  echo "Magento already installed (app/etc/env.php exists). Nothing to do."
  exit 0
fi

export COMPOSER_HOME=/var/www/.composer
export COMPOSER_ALLOW_SUPERUSER="${COMPOSER_ALLOW_SUPERUSER:-1}"
export COMPOSER_MEMORY_LIMIT=-1
composer self-update --2.9.4 2>/dev/null || composer self-update --2.9.3 2>/dev/null || true

mkdir -p /var/www/.composer
if [[ ! -f /var/www/.composer/auth.json ]] && [[ -n "${COMPOSER_AUTH_B64:-}" ]]; then
  if ! printf '%s' "${COMPOSER_AUTH_B64}" | base64 -d > /var/www/.composer/auth.json 2>/dev/null; then
    echo "ERROR: COMPOSER_AUTH_B64 is set but base64 decode failed." >&2
    exit 1
  fi
fi

if [[ ! -f pub/index.php ]]; then
  if [[ ! -f /var/www/.composer/auth.json ]]; then
    echo "ERROR: Composer auth missing. Mount auth.json at /var/www/.composer/auth.json or set COMPOSER_AUTH_B64 (base64 of auth.json)." >&2
    exit 1
  fi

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

else
  echo ">> Magento codebase already present (pub/index.php). Skipping composer create-project."
fi

# Extensions: prefer repo composer.json (mounted as /scripts/project-composer.json) → single composer update.
if [[ -f /scripts/project-composer.json ]]; then
  echo ">> Applying project composer.json (Magento + all required Composer packages)..."
  cp -f /scripts/project-composer.json /var/www/html/composer.json
  echo ">> composer update (installs modules from composer.json; may take several minutes)..."
  composer update --no-interaction --no-progress --with-all-dependencies
elif [[ -x /scripts/install-third-party.sh ]]; then
  echo ">> Running third-party Composer install (fallback: no project-composer.json mount)..."
  bash /scripts/install-third-party.sh
elif [[ -f /scripts/install-third-party.sh ]]; then
  bash /scripts/install-third-party.sh
fi

# initappdata may leave a stub nginx.conf; Magento ships nginx.conf.sample. Always use sample for this stack.
if [[ -f /var/www/html/nginx.conf.sample ]]; then
  echo ">> Root nginx.conf from nginx.conf.sample (overwrites stub if present)..."
  cp -f /var/www/html/nginx.conf.sample /var/www/html/nginx.conf
fi

echo ">> Ownership for app user (uid 1000) ..."
chown -R 1000:1000 /var/www/html

BASE_URL="${MAGENTO_BASE_URL:?}"
BASE_URL_SECURE="${MAGENTO_BASE_URL_SECURE:?}"

echo ">> bin/magento setup:install ..."
# runuser/su often exit 126 in non-interactive Docker (PAM). Drop to uid/gid 1000 (app) without a login shell.
if ! command -v setpriv >/dev/null 2>&1; then
  echo "ERROR: setpriv not found; install util-linux or use an image that includes it." >&2
  exit 1
fi
setpriv --reuid=1000 --regid=1000 --init-groups \
  env HOME=/var/www \
  php bin/magento setup:install \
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

# Optional: apply module enable/disable matrix from repo (same host paths as compose mounts).
if [[ -f /scripts/store-config.php ]]; then
  echo ">> Applying app/etc/config.php from /scripts/store-config.php ..."
  cp -f /scripts/store-config.php /var/www/html/app/etc/config.php
  chown 1000:1000 /var/www/html/app/etc/config.php
  echo ">> bin/magento setup:upgrade (sync module states) ..."
  setpriv --reuid=1000 --regid=1000 --init-groups env HOME=/var/www php bin/magento setup:upgrade --no-interaction
fi

echo ">> Done."
