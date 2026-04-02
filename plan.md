# Plan: Spring Boot Skeleton Backend with Observability & Vault

## TL;DR
Java 25 + Spring Boot 3.5.x 기반 REST API 스켈레톤 프로젝트를 생성한다.
MySQL, Redis, Kafka를 연동하고, HashiCorp Vault로 시크릿을 관리하며,
Micrometer + Prometheus + Grafana로 옵저버블리티를 구현한다.
전체 인프라는 Docker Compose로 로컬 실행 가능하도록 구성한다.

## Tech Stack

| 항목 | 기술 |
|------|------|
| Language | Java 25 |
| Framework | Spring Boot 3.5.x, Spring MVC (REST) |
| Build | Maven (`pom.xml`) |
| DB | MySQL 8.x (Spring Data JPA) |
| Cache | Redis 7.x (Spring Data Redis) |
| Messaging | Apache Kafka 3.x (Spring Kafka) — KRaft mode |
| Secrets | HashiCorp Vault (Dev mode, Docker) |
| Observability | Micrometer → Prometheus → Grafana |
| Container | Docker Compose |

---

## Phase 1: 프로젝트 초기화 및 구조

### Step 1. Maven 프로젝트 생성 — `pom.xml`
- Spring Boot 3.5.x parent
- Java 25 (compiler source/target)
- **`<dependencyManagement>`에 Spring Cloud BOM 추가** (`spring-cloud-dependencies`)
- Dependencies:
  - `spring-boot-starter-web`
  - `spring-boot-starter-data-jpa`
  - `spring-boot-starter-data-redis`
  - `spring-kafka`
  - `spring-cloud-starter-vault-config`
  - `spring-boot-starter-actuator`
  - `micrometer-registry-prometheus`
  - `mysql-connector-j`
  - `lombok`
  - `spring-boot-starter-test`
- Maven Wrapper (`mvnw` / `mvnw.cmd` / `.mvn/`) 포함

### Step 2. 프로젝트 디렉토리 구조 생성

```
src/main/java/com/example/pilot/
├── PilotApplication.java          # @SpringBootApplication
├── config/
│   ├── RedisConfig.java           # RedisTemplate 설정
│   ├── KafkaConfig.java           # Producer/Consumer 설정
│   └── VaultConfig.java           # Vault 시크릿 바인딩
├── controller/
│   └── HealthController.java      # 샘플 REST 엔드포인트
├── exception/
│   └── GlobalExceptionHandler.java # @ControllerAdvice 전역 예외 처리
├── service/
│   └── SampleService.java         # 비즈니스 로직 스켈레톤
├── repository/
│   └── SampleRepository.java      # JPA Repository
├── model/
│   └── SampleEntity.java          # JPA Entity
├── dto/
│   └── SampleDto.java             # Request/Response DTO
└── kafka/
    └── SampleEventConsumer.java   # Kafka Consumer

src/main/resources/
├── application.yml                # 메인 설정 (Vault 포함)
└── application-local.yml          # 로컬/Docker 설정
```

---

## Phase 2: 설정 파일 구성

### Step 3. `application.yml` 작성
- Server port: 8080
- Spring profiles: local
- JPA/Hibernate (ddl-auto: update, show-sql: true)
- Redis 연결 설정
- Kafka bootstrap-servers, consumer group
- Actuator endpoints 노출 (health, info, prometheus, metrics)
  - ⚠️ 로컬 전용: `include=*` 사용. 프로덕션에서는 `health,info,prometheus`만 노출할 것
- Prometheus 메트릭 활성화
- **Vault 연동 (`spring.config.import` 방식, Spring Boot 3.x 권장)**
  - `spring.config.import=vault://`
  - Vault URI: `http://vault:8200`
  - Token: dev root token
  - **KV v2** backend: `spring.cloud.vault.kv.backend=secret`, `spring.cloud.vault.kv.default-context=pilot`
  - 시크릿 경로: `secret/pilot` → DB username/password, Redis password 등

> ❌ ~~`bootstrap.yml` 방식~~ — Spring Boot 3.x에서 bootstrap context 기본 비활성화됨.
> `spring.config.import=vault://` 방식으로 `application.yml`에 통합.

---

## Phase 3: 인프라 (Docker Compose)

### Step 5. `docker-compose.yml` — 인프라 서비스

| 서비스 | 이미지 | 포트 | 비고 |
|--------|--------|------|------|
| mysql | mysql:8.0 | 3306 | 초기 DB/유저 생성 |
| redis | redis:7-alpine | 6379 | |
| kafka | apache/kafka:latest | 9092 | KRaft 모드 (Zookeeper 불필요) |
| vault | hashicorp/vault:latest | 8200 | Dev mode, root token 고정 |
| prometheus | prom/prometheus:latest | 9090 | Spring Boot scrape config |
| grafana | grafana/grafana:latest | 3000 | Prometheus datasource 자동 설정 |

### Step 6. Vault 초기화 스크립트
- `vault/init.sh` — Dev mode에서 KV secrets 엔진에 시크릿 등록
  - `secret/pilot` 경로에 DB 접속정보, Redis 비밀번호 등 저장

### Step 7. Prometheus 설정
- `prometheus/prometheus.yml` — Spring Boot Actuator 스크래핑 설정
  - `scrape_configs` → `app:8080/actuator/prometheus`

### Step 8. Grafana 프로비저닝
- `grafana/provisioning/datasources/prometheus.yml` — 자동 datasource 등록
- Spring Boot 기본 대시보드 JSON 포함 (JVM, HTTP 메트릭 즉시 확인)

### Step 9. MySQL 초기화
- `mysql/init.sql` — 데이터베이스, 유저 생성 스크립트

---

## Phase 4: 애플리케이션 코드

### Step 10. Spring Boot 메인 클래스
- `PilotApplication.java`

### Step 11. Config 클래스 구현
- `RedisConfig.java` — RedisTemplate<String, Object> Bean
- `KafkaConfig.java` — ProducerFactory, ConsumerFactory, KafkaTemplate, NewTopic Bean
- `VaultConfig.java` — @ConfigurationProperties로 Vault 시크릿 바인딩

### Step 12. 샘플 도메인 코드
- `SampleEntity.java` — id, name, createdAt
- `SampleRepository.java` — JpaRepository<SampleEntity, Long>
- `SampleService.java` — CRUD + Redis 캐싱 + Kafka 이벤트 발행
- `SampleDto.java` — 요청/응답 DTO
- `HealthController.java` — GET /api/health, GET/POST /api/samples

### Step 13. Kafka Consumer 구현
- `SampleEventConsumer.java` — @KafkaListener로 이벤트 수신 처리

---

## Phase 5: Dockerfile & 빌드

### Step 14. `Dockerfile` (Multi-stage)
- Stage 1: Maven 빌드 (`eclipse-temurin:25-jdk`)
- Stage 2: Runtime (`eclipse-temurin:25-jre-noble`) — alpine 미지원 가능성 대비 Ubuntu 기반
- Spring profile: local 활성화

### Step 15. `docker-compose.yml`에 app 서비스 추가
- depends_on: mysql, redis, kafka, vault
- healthcheck 설정
- Vault/MySQL 준비 대기

### Step 16. `.dockerignore` 작성

---

## 생성 대상 파일 목록

| 파일 경로 | 설명 |
|-----------|------|
| `pom.xml` | Maven 프로젝트 설정, 의존성 |
| `src/.../PilotApplication.java` | 메인 클래스 |
| `src/.../config/RedisConfig.java` | Redis 설정 |
| `src/.../config/KafkaConfig.java` | Kafka 설정 |
| `src/.../config/VaultConfig.java` | Vault 시크릿 바인딩 |
| `src/.../controller/HealthController.java` | REST 컨트롤러 |
| `src/.../exception/GlobalExceptionHandler.java` | 전역 예외 처리 |
| `src/.../service/SampleService.java` | 비즈니스 로직 |
| `src/.../repository/SampleRepository.java` | JPA 리포지토리 |
| `src/.../model/SampleEntity.java` | JPA 엔티티 |
| `src/.../dto/SampleDto.java` | DTO |
| `src/.../kafka/SampleEventConsumer.java` | Kafka 컨슈머 |
| `src/main/resources/application.yml` | 메인 설정 (Vault 포함) |
| `src/main/resources/application-local.yml` | 로컬 설정 |
| `Dockerfile` | 멀티스테이지 빌드 |
| `docker-compose.yml` | 전체 인프라 + 앱 |
| `.dockerignore` | Docker 빌드 제외 |
| `.gitignore` | Git 추적 제외 (target/, .idea/ 등) |
| `.mvn/` + `mvnw` / `mvnw.cmd` | Maven Wrapper |
| `vault/init.sh` | Vault 시크릿 초기화 |
| `prometheus/prometheus.yml` | Prometheus 스크래핑 설정 |
| `grafana/provisioning/datasources/prometheus.yml` | Grafana DS 프로비저닝 |
| `mysql/init.sql` | DB 초기화 SQL |

---

## Verification

1. `docker-compose up -d` 실행 → 모든 컨테이너 정상 기동 확인
2. `curl http://localhost:8080/actuator/health` → `{"status":"UP"}` 확인
3. `curl http://localhost:8080/actuator/prometheus` → Prometheus 메트릭 출력 확인
4. `curl http://localhost:8080/api/samples` → REST API 응답 확인
5. http://localhost:9090 → Prometheus targets에서 Spring Boot scrape 상태 확인
6. http://localhost:3000 → Grafana에서 Prometheus datasource 연결 확인
7. http://localhost:8200 → Vault UI 접속, `secret/pilot` 시크릿 확인
8. MySQL 접속하여 테이블 생성 확인
9. Kafka 토픽 생성 및 메시지 발행/수신 로그 확인

---

## Decisions

- **Kafka**: KRaft 모드 사용 (Zookeeper 제거로 구성 단순화)
- **Vault**: Dev mode (root token 고정, 메모리 스토리지) — 로컬 개발 전용
- **Vault 연동**: `spring.config.import=vault://` 방식 (Spring Boot 3.x 권장). ~~bootstrap.yml 폐기~~
- **Vault KV v2**: Dev mode 기본. 설정에 version 명시 필수
- **Observability**: Micrometer + Prometheus + Grafana (OTel 미사용, 심플하게)
- **Domain**: 스켈레톤 — SampleEntity 기반 CRUD로 각 인프라 연동 검증
- **Spring Cloud BOM**: `spring-cloud-dependencies` BOM을 `<dependencyManagement>`에 선언
- **Java 25**: 비LTS이나 사용자 요청에 따름, Temurin 25 이미지 사용
- **Docker 이미지**: `eclipse-temurin:25-jre-noble` (Ubuntu 기반, alpine 미지원 대비)

## Further Considerations

1. **Grafana 대시보드**: Spring Boot 기본 대시보드 JSON을 프로비저닝에 포함 → JVM/HTTP 메트릭 즉시 확인 가능 (권장)
2. **Kafka 토픽 자동 생성**: `NewTopic` Bean 등록 방식 권장
3. **프로덕션 전환 시**: Vault production mode, Kafka 클러스터화, MySQL replication 등 별도 계획 필요
