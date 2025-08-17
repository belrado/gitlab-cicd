## gitlab - CI CD 구축

### belrado-node 
> nodejs 도커 이미지 관리 (belardo-node/README.md 파일 확인)

### belrado-api-nest
> 디폴트 태그에서 이미지 관리 후 다른 태그에서 pull (belardo-api-nest/README.md 파일 확인)
> - nest.js api docker-compose 그린, 블루 전략 무중단배포 적용    
> - nginx 는 서버에 직접 설치 
> - deploy.sh 파일로 배고 - 이미지 pull 컨테이너실행 & nginx 포트 변경
