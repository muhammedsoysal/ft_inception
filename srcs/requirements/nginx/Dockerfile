FROM debian:bookworm

RUN apt-get update -y && \
    apt-get install -y nginx openssl procps && \
    rm -rf /var/lib/apt/lists/*

RUN openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout /etc/ssl/private/inception.key \
    -out /etc/ssl/certs/inception.crt \
    -subj "/CN=musoysal.42.fr"

RUN rm -f /var/www/html/index.nginx-debian.html

COPY conf/nginx.conf /etc/nginx/conf.d/default.conf

ARG WP_PORT=9000
RUN sed -i "s/wordpress:[0-9]*;/wordpress:${WP_PORT};/" /etc/nginx/conf.d/default.conf

EXPOSE 443

ENTRYPOINT ["nginx", "-g", "daemon off;"]