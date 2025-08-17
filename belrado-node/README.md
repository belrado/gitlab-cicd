# belrado-node

> Node.js 22 LTS 기반의 공용 Docker 이미지 레포지토리  
> API(`belrado-api`), WEB(`belrado-web`) 서비스에서 런타임 환경으로 사용됨

---

## 개요

이 프로젝트는 **`Node.js 22 LTS`를 기반으로 한 Docker 이미지**를 빌드하고  
**GitLab Registry에 푸시**하기 위한 레포지토리입니다.

생성된 이미지는 다음 서비스들이 기반 런타임 이미지로 사용합니다:

- `belrado-api` : NestJS 기반 API 서버
- `belrado-web` : Next.js 기반 프론트엔드

---

## 📁 구성 요소

### Dockerfile

```Dockerfile
FROM node:22-alpine

LABEL maintainer="belrado"
LABEL description="Node.js 22 LTS image for Belrado project - (api, web) server"

RUN apk add --no-cache \
  curl \
  git \
  openssl \
  libc6-compat \
  bash

RUN corepack enable && corepack prepare yarn@stable --activate

WORKDIR /app
