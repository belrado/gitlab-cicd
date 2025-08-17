FROM node:22-alpine

LABEL maintainer="belrado"
LABEL description="Node.js 22 LTS image for Belrado project - (api, web) server"

RUN apk add --no-cache \
  curl \
  git \
  openssl \
  libc6-compat \
  bash \
  docker-cli \
  docker-compose \
  openssh-client

#RUN corepack enable && corepack prepare yarn@stable --activate

WORKDIR /app
