#!/bin/sh
set -e

MYSQL_PASSWORD=$(cat /run/secrets/db_password)

WP_ADMIN_PASSWORD=$(grep '^WP_ADMIN_PASSWORD=' /run/secrets/credentials | cut -d '=' -f 2-)
WP_USER_PASSWORD=$(grep '^WP_USER_PASSWORD=' /run/secrets/credentials | cut -d '=' -f 2-)
WP_ADMIN_EMAIL=$(grep '^WP_ADMIN_EMAIL=' /run/secrets/credentials | cut -d '=' -f 2-)
WP_USER_EMAIL=$(grep '^WP_USER_EMAIL=' /run/secrets/credentials | cut -d '=' -f 2-)

echo "[wordpress] waiting for mariadb"
i=0
until mariadb-admin ping -h mariadb -P "${MYSQL_PORT:-3306}" --silent; do
    i=$((i + 1))
    if [ "${i}" -ge 30 ]; then
        echo "[wordpress] mariadb is not answering exiting!"
        exit 1
    fi
    sleep 2
done
echo "[wordpress] connected to mariadb"

mkdir -p /var/www/html
cd /var/www/html

if [ ! -f wp-settings.php ]; then
    wp core download --allow-root
fi

if [ ! -f wp-config.php ]; then
    wp config create \
        --dbname="${MYSQL_DATABASE}" \
        --dbuser="${MYSQL_USER}" \
        --dbpass="${MYSQL_PASSWORD}" \
        --dbhost="mariadb:${MYSQL_PORT:-3306}" \
        --allow-root
fi

if ! wp core is-installed --allow-root; then
    wp core install \
        --url="https://${DOMAIN_NAME}" \
        --title="Inception" \
        --admin_user="${WP_ADMIN_USER}" \
        --admin_password="${WP_ADMIN_PASSWORD}" \
        --admin_email="${WP_ADMIN_EMAIL}" \
        --skip-email \
        --allow-root

    wp user create "${WP_USER}" "${WP_USER_EMAIL}" \
        --user_pass="${WP_USER_PASSWORD}" \
        --role=author \
        --allow-root

    chown -R www-data:www-data /var/www/html
    echo "[wordpress] installation complete"
fi

wp config set DB_HOST "mariadb:${MYSQL_PORT:-3306}" --path=/var/www/html --allow-root

SITE_URL="https://${DOMAIN_NAME}"
if [ "${NGINX_PORT:-443}" != "443" ]; then
    SITE_URL="${SITE_URL}:${NGINX_PORT}"
fi
wp option update home "${SITE_URL}" --path=/var/www/html --allow-root
wp option update siteurl "${SITE_URL}" --path=/var/www/html --allow-root

mkdir -p /run/php

echo "[wordpress] starting php-fpm"
exec php-fpm8.2 -F
musoysal@docker:~/Desk