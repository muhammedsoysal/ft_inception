FROM ubuntu:22.04

RUN apt-get update && apt-get install -y curl ca-certificates

RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash -

RUN apt-get install -y nodejs

COPY . /opt/node-app
ENV channelEnv=soysallllllllllll

CMD ["node", "/opt/node-app/index.js"]