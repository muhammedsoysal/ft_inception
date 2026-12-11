FROM debian:bookworm

RUN apt-get update && apt-get install -y build-essential && rm -rf /var/lib/apt/lists/*

WORKDIR /usr/src/app
COPY a.c .
RUN cc -o a a.c

CMD ["./a"]