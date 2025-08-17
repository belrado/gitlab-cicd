#!/bin/bash

# 도커 환경임
# 환경 변수 로드
if [ -z "$ENV_PATH" ]; then
  echo "ENV_PATH is not set. Aborting."
  exit 1
fi
# shellcheck disable=SC2046
export $(grep -v '^#' "$ENV_PATH" | xargs)

# 환경 변수
BLUE_PORTS=("$BLUE_PORT1" "$BLUE_PORT2")
GREEN_PORTS=("$GREEN_PORT1" "$GREEN_PORT2")
ACTIVE_ENV_FILE=".env.production"
COMPOSE_FILE_BLUE="docker-compose.blue.run.yml"
COMPOSE_FILE_GREEN="docker-compose.green.run.yml"
NGINX_CONF="$CI_API_NGINX_CONF_NAME"

#NETWORK_BLUE="network_api_blue"
#NETWORK_GREEN="network_api_green"

# 현재 활성화된 환경 판단 (blue가 살아있으면 현재는 blue)
CURRENT_RUNNING=$(docker ps -q -f name="belrado-api-blue")
if [ -n "$CURRENT_RUNNING" ]; then
    CURRENT="blue"
    INACTIVE="green"
    ACTIVE_COMPOSE_FILE=$COMPOSE_FILE_BLUE
    INACTIVE_COMPOSE_FILE=$COMPOSE_FILE_GREEN
    ACTIVE_PORTS=("${BLUE_PORTS[@]}")
    INACTIVE_PORTS=("${GREEN_PORTS[@]}")
    #ACTIVE_NETWORK=$NETWORK_BLUE
    #INACTIVE_NETWORK=$NETWORK_GREEN
else
    CURRENT="green"
    INACTIVE="blue"
    ACTIVE_COMPOSE_FILE=$COMPOSE_FILE_GREEN
    INACTIVE_COMPOSE_FILE=$COMPOSE_FILE_BLUE
    ACTIVE_PORTS=("${GREEN_PORTS[@]}")
    INACTIVE_PORTS=("${BLUE_PORTS[@]}")
    #ACTIVE_NETWORK=$NETWORK_GREEN
    #INACTIVE_NETWORK=$NETWORK_BLUE
fi

echo "🔵 현재 활성화된 환경: $CURRENT"
echo "🟢 새로운 환경에 배포: $INACTIVE"

# 1. 비활성화된 환경에 최신 이미지 pull & 컨테이너 실행
echo "$CI_REGISTRY_PASSWORD" | docker login -u "$CI_REGISTRY_USER" --password-stdin $CI_REGISTRY

docker-compose -p "belrado-api-${INACTIVE}" -f $INACTIVE_COMPOSE_FILE --env-file $ACTIVE_ENV_FILE pull
docker-compose -p "belrado-api-${INACTIVE}" -f $INACTIVE_COMPOSE_FILE --env-file $ACTIVE_ENV_FILE up -d

# 2. 새 컨테이너 정상 동작 확인
NEW_ACTIVE_RUNNING=$(docker ps -q -f name=belrado-api-$INACTIVE-1)
if [ -z "$NEW_ACTIVE_RUNNING" ]; then
    echo "오류: 새로운 $INACTIVE 환경 실행 실패!"
    exit 1
fi

# 3. 준비 시간 (필요 시 조정)
echo "$INACTIVE 컨테이너 health 확인 대기 중..."
#sleep 10
for i in {1..6}; do
    STATUS=$(docker exec belrado-api-${INACTIVE}-1 curl -s -o /dev/null -w "%{http_code}" http://localhost:3000)
    echo "응답 코드: $STATUS"
    if [ "$STATUS" == "200" ]; then
        echo "Health check passed."
        break
    fi
    echo "Health check 실패. 5초 후 재시도... ($i/6)"
    sleep 5
    if [ $i -eq 6 ]; then
        echo "Health check 실패. 배포 중단."
         # 새로 띄운 컨테이너 종료
        docker-compose -p "belrado-api-${INACTIVE}" -f $INACTIVE_COMPOSE_FILE --env-file $ACTIVE_ENV_FILE down
        # 네트워크 정리 (혹시 남아있을 경우)
        #docker network disconnect -f $INACTIVE_NETWORK $(docker ps -q --filter "name=belrado-api-${INACTIVE}") || true
        #docker network rm $INACTIVE_NETWORK || true
        exit 1
    fi
done

# 4. nginx 설정 포트 전환
echo "Nginx 설정 포트 $INACTIVE 포트로 전환 중..."
for i in "${!ACTIVE_PORTS[@]}"; do
    sed -i "s/:${ACTIVE_PORTS[$i]}/:${INACTIVE_PORTS[$i]}/g" $NGINX_CONF
done

# nginx reload
echo "Nginx 재시작"
ssh -i ~/.ssh/id_rsa -o StrictHostKeyChecking=no -p "$CI_HOST_SSH_PORT" "$CI_HOST_SSH_ACCOUNT@$CI_HOST_SSH_HOST" "sudo systemctl reload nginx"

if [ $? -ne 0 ]; then
    echo "오류: Nginx 설정 재적용 실패! 롤백 진행 중..."
    # conf 되돌리기
    echo "Nginx conf 파일 원복..."
    for i in "${!ACTIVE_PORTS[@]}"; do
        sed -i "s/:${INACTIVE_PORTS[$i]}/:${ACTIVE_PORTS[$i]}/g" $NGINX_CONF
    done
    # 새로 띄운 컨테이너 종료
    echo "새 컨테이너 다운: belrado-api-${INACTIVE}"
    docker-compose -p "belrado-api-${INACTIVE}" -f $INACTIVE_COMPOSE_FILE --env-file $ACTIVE_ENV_FILE down
    echo "배포 중단: nginx reload 실패로 롤백 완료"
    exit 1
fi
echo "Nginx 포트 전환 완료 : $INACTIVE"

# 5. 기존 컨테이너 정리
echo "기존 환경($CURRENT) 컨테이너 정리"
docker-compose -p "belrado-api-${CURRENT}" -f $ACTIVE_COMPOSE_FILE --env-file $ACTIVE_ENV_FILE down
if [ $? -ne 0 ]; then
    echo "오류 발생: 기존 컨테이너 정리 실패! 5초 후 다시 시도합니다..."
    sleep 5
    docker-compose -p "belrado-api-${CURRENT}" -f $ACTIVE_COMPOSE_FILE --env-file $ACTIVE_ENV_FILE down
    if [ $? -ne 0 ]; then
        echo "오류 발생: 기존 컨테이너 정리 실패! 하지만 배포를 계속 진행합니다."
    fi
fi

# 6. 네트워크 강제 제거 (혹시 남아있으면)
#docker network disconnect -f $ACTIVE_NETWORK $(docker ps -q --filter "name=belrado-api-${CURRENT}") || true
#docker network rm $ACTIVE_NETWORK || true

# 7. 사용하지 않는 이미지 정리 (옵션)
echo "안쓰는 Docker 이미지 정리"
docker image prune -f || true
if [ $? -ne 0 ]; then
    echo "오류 발생: 사용되지 않는 이미지 삭제 실패!"
fi

# 8. 태그가 build-로 시작하는 오래된 이미지 정리 (최신 2개만 보존)
echo "오래된 build- 이미지 정리 중..."
REPO="registry.gitlab.com/belrado/belrado-api-nest"

IMAGES=$(docker images --format '{{.Repository}}:{{.Tag}} {{.CreatedAt}}' \
  | grep "$REPO:build-" \
  | sort -rk2 \
  | awk '{print $1}')

KEEP=$(echo "$IMAGES" | head -n 2)
REMOVE=$(echo "$IMAGES" | tail -n +3)

echo "보존할 이미지:"
echo "$KEEP"

echo "삭제할 이미지:"
echo "$REMOVE"

echo "$REMOVE" | xargs -r docker rmi || true

echo "블루/그린 배포 완료: 현재 활성 환경은 $INACTIVE"






