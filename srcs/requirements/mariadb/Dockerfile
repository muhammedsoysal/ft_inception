FROM debian:bookworm

RUN apt-get update -y && \
    apt-get install -y mariadb-server && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

COPY conf/50-server.cnf /etc/mysql/mariadb.conf.d/50-server.cnf
COPY tools/auto_db.sh /auto_db.sh


RUN chmod +x /auto_db.sh

EXPOSE 3306

ENTRYPOINT ["/auto_db.sh"]
