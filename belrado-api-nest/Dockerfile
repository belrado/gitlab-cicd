# Stage 1: Build Stage
FROM registry.gitlab.com/belrado/belrado-node:node22-alpine AS builder

# 작업 디렉토리 설정
WORKDIR /app

# 의존성 설치 (lockfile 기준으로 툴 분기 처리)
COPY package.json yarn.lock* package-lock.json* pnpm-lock.yaml* ./
RUN \
  if [ -f yarn.lock ]; then yarn install --frozen-lockfile; \
  elif [ -f package-lock.json ]; then npm ci; \
  elif [ -f pnpm-lock.yaml ]; then corepack enable pnpm && pnpm i --frozen-lockfile; \
  else echo "Lockfile not found." && exit 1; \
  fi

# 앱 소스 복사 및 빌드
COPY . .
RUN \
  if [ -f yarn.lock ]; then yarn build; \
  elif [ -f package-lock.json ]; then npm run build; \
  elif [ -f pnpm-lock.yaml ]; then corepack enable pnpm && pnpm run build; \
  else echo "Lockfile not found." && exit 1; \
  fi


# Stage 2: Production Runner Stage
FROM registry.gitlab.com/belrado/belrado-node:node22-alpine AS runner

# 작업 디렉토리 설정
WORKDIR /app

ENV NODE_ENV=production

# 필요한 파일만 복사 (경량화 목적)
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/package.json ./

# 포트 개방
EXPOSE 3000

# Node.js 유저 권한으로 실행 (권장)
USER node

# 애플리케이션 실행
CMD ["node", "dist/main"]
