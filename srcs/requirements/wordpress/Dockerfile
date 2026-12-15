FROM debian:bookworm

RUN apt-get update -y && \
    apt-get install -y php8.2-fpm php8.2-mysql php8.2-curl php8.2-gd php8.2-intl \
        php8.2-mbstring php8.2-xml php8.2-zip curl mariadb-client && \
    rm -rf /var/lib/apt/lists/*

RUN curl -O https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar && \
    chmod +x wp-cli.phar && \
    mv wp-cli.phar /usr/local/bin/wp

WORKDIR /var/www/html

COPY conf/www.conf /etc/php/8.2/fpm/pool.d/www.conf
COPY tools/auto_wp.sh /auto_wp.sh

RUN chmod +x /auto_wp.sh

# php-fpm portu build argümanından; NGINX aynı argümanla fastcgi_pass'i ayarlar
ARG WP_PORT=9000
RUN sed -i "s/^listen = .*/listen = ${WP_PORT}/" /etc/php/8.2/fpm/pool.d/www.conf

EXPOSE ${WP_PORT}

ENTRYPOINT ["/auto_wp.sh"]


