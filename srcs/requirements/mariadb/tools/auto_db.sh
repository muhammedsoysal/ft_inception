#!/bin/sh
set -e

MYSQL_ROOT_PASSWORD=$(cat /run/secrets/db_root_password)
MYSQL_PASSWORD=$(cat /run/secrets/db_password)

mkdir -p /run/mysqld
chown -R mysql:mysql /run/mysqld /var/lib/mariadb

if [ ! -d "/var/lib/mariadb/${MYSQL_DATABASE}" ]; then
    echo "[mariadb] first run: installing database"
    mariadb-install-db --user=mysql > /dev/null

    # --bootstrap: sunucu açılmadan SQL'i stdin'den çalıştırıp kapanır; arka plan süreci ve bekleme döngüsü gerekmez.
    # Baştaki FLUSH PRIVILEGES şart: bootstrap kipinde yetki tabloları yüklü gelmez, yoksa CREATE USER hata verir.
    # Anonim kullanıcılar silinir: ''@localhost kaydı, container içinden kullanıcı girişini reddettirir.
    mariadbd --user=mysql --bootstrap <<EOF
FLUSH PRIVILEGES;
DELETE FROM mysql.global_priv WHERE User='';
CREATE DATABASE IF NOT EXISTS \`${MYSQL_DATABASE}\`;
CREATE USER IF NOT EXISTS '${MYSQL_USER}'@'%' IDENTIFIED BY '${MYSQL_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${MYSQL_DATABASE}\`.* TO '${MYSQL_USER}'@'%';
ALTER USER 'root'@'localhost' IDENTIFIED BY '${MYSQL_ROOT_PASSWORD}';
FLUSH PRIVILEGES;
EOF
    echo "[mariadb] setup complete"
else 
    echo "[mariadb] database already installed"
fi

echo "[mariadb] starting server"
exec mariadbd --user=mysql --port="${MYSQL_PORT:-3306}"
