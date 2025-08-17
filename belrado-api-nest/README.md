# Belrado API (NestJS) - Blue/Green CI/CD Deployment

Belrado API는 NestJS 기반의 백엔드 서버로, GitLab CI/CD + Docker 기반의 무중단 블루/그린 배포 환경을 구축하여 운영됩니다.

## 📦 기술 스택
- **Backend**: NestJS (TypeScript)
- **CI/CD**: GitLab CI, Shell Script
- **Docker**: 멀티 스테이지 빌드 + Blue/Green 구조
- **서버**: iwinv VPS (RockyLinux 기반)
- **Nginx**: 리버스 프록시 + 로드밸런싱
- **DB/Cache**: MySQL 8.0 / Redis (서버 직접 설치)

## 🔧 CI/CD 구조 요약
- GitLab push 시 CI 파이프라인 실행
- `belrado-node` 베이스 이미지 사용 (공통 런타임)
- `Dockerfile`은 멀티스테이지 빌드로 경량화
- Blue / Green 컨테이너를 번갈아가며 실행 → 무중단 배포
- Nginx 포트만 교체 후 reload로 트래픽 전환
- 이전 컨테이너 정리 + 이미지 정리

## 🐳 Docker 이미지 구조
- `belrado-node`: node:22-alpine 기반, 공통 베이스 이미지
    - 설치 항목: `curl`, `git`, `openssl`, `libc6-compat`, `bash`, `docker-cli`, `docker-compose`, `openssh-client` 포함
- `belrado-api-nest`: NestJS 기반 API 서버
    - 최종 이미지에 `dist`, `.env.production`, `package.json`, `node_modules`만 포함

## 🌀 Blue / Green 배포 방식
```bash
# 예시 포트
BLUE_PORTS=(3001 3002)
GREEN_PORTS=(3003 3004)

# 활성 환경 판단 후, 비활성 쪽에 최신 컨테이너 실행 → nginx 포트 변경 → 기존 종료
```

## 📁 주요 파일 구조
```
belrado-api-nest/
├── Dockerfile
├── deploy.sh                # 배포 자동화 스크립트
├── docker-compose.blue.yml
├── docker-compose.green.yml
├── .gitlab-ci.yml           # GitLab CI 정의
├── src/                     # NestJS 소스
└── .env.production          # 배포 환경 변수
```

## 🧼 불필요한 이미지 정리
`deploy.sh` 마지막에서 아래 명령어 수행:
```bash
docker image prune -f
```
추가로, 최근 4개만 남기고 나머지 삭제하는 로직은 추후 적용 가능

## 🧪 Health Check
- `/` 엔드포인트는 기본 http 200 코드로 응답 확인 
- 추후 `/health` 등으로 확장

## ✅ 배포 흐름 요약
1. Git push → GitLab Runner 실행
2. `Dockerfile` 기반 이미지 빌드 & push
3. `deploy.sh` 실행 → 무중단 blue/green 컨테이너 업데이트
4. nginx 포트 전환 → 기존 컨테이너 종료
5. 이미지 정리

---

## 🚀 향후 계획
- 로또 번호 크롤러 통합
- Redis 캐싱 적용
- DB 분산 (서버 분리)
- nginx 서버 역할 확장 (도메인/SSL 포함)
- GitHub용 README도 작성 후 퍼블릭 전환 예정
