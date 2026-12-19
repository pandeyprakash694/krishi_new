# Enterprise System Architecture & Engineering Specification

**Distributed Full-Stack Platform: Django Core & Admin, FastAPI High-Throughput Engine, PostgreSQL Database, and Flutter Mobile Applications (Android & iOS)**

---

## 1. Executive Summary & Vision

This specification defines the complete end-to-end architecture for a modern, production-grade platform consisting of:
1. **Backend & Core Web App**: Built with **Django** (ORM, Migrations, Admin Portal, Auth & RBAC) and **FastAPI** (High-throughput Async REST API & WebSockets).
2. **Database**: **PostgreSQL 16** with connection pooling (PgBouncer), index optimizations, and ACID compliance.
3. **Mobile Clients (Android & iOS)**: Unified cross-platform application built using **Flutter**, adhering to Clean Architecture principles with offline-first synchronization.
4. **Caching & Asynchronous Processing**: **Redis** for in-memory caching/session store, and **Celery** for background task processing (notifications, file processing, scheduled jobs).

```
   ┌──────────────────────────────────────────────────────────────┐
   │                       CLIENT LAYER                           │
   │                                                              │
   │     ┌────────────────────────┐    ┌────────────────────┐     │
   │     │  Flutter Mobile App    │    │  Web App / Admin   │     │
   │     │   (Android & iOS)      │    │  (Django Templates │     │
   │     │  Clean Architecture    │    │   or React Portal) │     │
   │     └───────────┬────────────┘    └─────────┬──────────┘     │
   └─────────────────┼───────────────────────────┼────────────────┘
                     │ HTTPS / WSS               │ HTTPS
                     ▼                           ▼
   ┌──────────────────────────────────────────────────────────────┐
   │             GATEWAY & REVERSE PROXY (Nginx)                  │
   │          SSL / Rate Limiting / Gzip & Brotli / CORS          │
   └───────────────┬─────────────────────────────┬────────────────┘
                   │ /api/*                      │ /admin/*, /portal/*
                   ▼                             ▼
   ┌──────────────────────────────┐  ┌────────────────────────────┐
   │       FastAPI Engine         │  │     Django Application     │
   │  - Async REST endpoints      │  │  - Database migrations     │
   │  - High TPS mobile endpoints │  │  - Admin Dashboard & RBAC  │
   │  - Pydantic v2 validation    │  │  - Back-office workflows   │
   │  - OpenAPI / Swagger Docs    │  │  - ORM Schema definition   │
   └───────────────┬──────────────┘  └───────────┬────────────────┘
                   │                             │
                   └──────────────┬──────────────┘
                                  │
                   ┌──────────────┴──────────────┐
                   │                             │
                   ▼                             ▼
   ┌──────────────────────────────┐  ┌────────────────────────────┐
   │     PostgreSQL Database      │  │    Redis Cache & Broker    │
   │  - PgBouncer / Connection    │  │  - JWT blacklist / cache   │
   │    Pooling                   │  │  - Celery task broker      │
   │  - Master-Read Replica ready │  │  - WebSocket pub/sub       │
   └──────────────────────────────┘  └────────────────────────────┘
```

---

## 2. Backend Architecture: Django + FastAPI Synergy

### 2.1 The Two-Engine Pattern Explained
* **Why not Django alone?** Django REST Framework (DRF) is synchronous by design (WSGI heritage). High-frequency mobile requests, real-time push/WebSockets, and massive concurrent I/O can bottleneck traditional workers.
* **Why not FastAPI alone?** FastAPI does not provide built-in schema migration engines as mature as Django Migrations, nor does it provide an out-of-the-box, battle-tested administrative dashboard.
* **The Synergy Solution**:
  1. **Django** acts as the **Data Authority & Back-Office Engine**:
     - Defines models and executes database schema migrations (`manage.py makemigrations` / `migrate`).
     - Provides the administrative management back-office (`/admin`).
     - Manages complex data aggregations, audit logs, and internal staff workflows.
  2. **FastAPI** acts as the **High-Performance Mobile API Engine**:
     - Serves all public and authenticated mobile endpoints (`/api/v1/*`).
     - Uses **Pydantic v2** for strict JSON serialization/deserialization.
     - Runs on an **ASGI** event loop (Uvicorn) with native `async/await` handling thousands of requests per second.
     - Provides interactive documentation at `/api/docs` (Swagger UI).

### 2.2 Integration Architectures

#### Option A: Unified ASGI Mounting (Recommended for Single-Service Simplicity)
FastAPI and Django live in the same repository and run under a single ASGI pipeline:
```python
# backend/core/asgi.py
import os
from django.core.asgi import get_asgi_application
from fastapi import FastAPI
from fastapi.middleware.wsgi import WSGIMiddleware
from api.v1.routers import auth_router, appointment_router

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "core.settings.production")
django_app = get_asgi_application()

fastapi_app = FastAPI(title="Krishi Kranti API", version="1.0.0", docs_url="/api/docs")

# Mount mobile routers
fastapi_app.include_router(auth_router.router, prefix="/api/v1")
fastapi_app.include_router(appointment_router.router, prefix="/api/v1")

# Mount Django app under /admin
fastapi_app.mount("/admin", WSGIMiddleware(django_app))
```

#### Option B: Micro-Service / Decoupled Containers (Recommended for High Scale)
* Container 1: **Django Service** (Port 8000) — Dedicated to Staff Dashboard, Celery Workers, Database Migrations.
* Container 2: **FastAPI Service** (Port 8001) — Dedicated to Mobile APIs, connecting directly to the same PostgreSQL database via SQLAlchemy 2.0 Async / asyncpg.
* **Nginx** handles path routing:
  - `location /api/ { proxy_pass http://fastapi_service:8001; }`
  - `location /admin/ { proxy_pass http://django_service:8000; }`

---

## 3. Database Layer: PostgreSQL Standards

### 3.1 Connection Architecture
* **Connection Pooling**: Employ **PgBouncer** in transaction pooling mode between FastAPI/Django and PostgreSQL.
* **Database Driver**:
  - Django: `psycopg` (Version 3) for robust connection management.
  - FastAPI: `asyncpg` with SQLAlchemy 2.0 Async Engine for zero-overhead asynchronous queries.

### 3.2 Database Schema Guidelines
1. **Primary Keys**: Use `UUIDv7` or `BigAutoField` (64-bit integers) for scalability.
2. **Audit Logging**: Every core table inherits a standard base schema:
   ```sql
   id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
   created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
   updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
   is_active   BOOLEAN NOT NULL DEFAULT TRUE,
   is_deleted  BOOLEAN NOT NULL DEFAULT FALSE -- Soft Delete pattern
   ```
3. **Indexing Strategy**:
   - B-tree indexes on foreign keys, email, phone numbers, and query filter columns.
   - Partial indexes for soft-deleted records: `CREATE INDEX idx_user_active ON users(id) WHERE is_deleted = FALSE;`
   - GIN / GiST indexes for JSONB payloads and full-text search.

---

## 4. Security & Authentication Architecture

### 4.1 Token-Based Dual JWT Flow
Mobile applications require seamless session preservation without storing permanent passwords:
* **Access Token**: Short-lived (15 minutes), signed with asymmetric RSA-256 (RS256) or HMAC-SHA256. Sent in `Authorization: Bearer <token>` headers.
* **Refresh Token**: Long-lived (30 days), cryptographically random string stored hashed in Redis. Rotated upon every refresh.
* **Replay Detection**: If an already-used refresh token is presented, the entire token family is immediately invalidated, securing the user against token hijacking.

> **Security Rule**: Store JWTs using `flutter_secure_storage` (Android Keystore and iOS Keychain Services). Never use `SharedPreferences` for sensitive credentials or security tokens.

---

## 5. Mobile Client Architecture: Flutter (Android & iOS)

### 5.1 Clean Architecture Layering
```
lib/
├── core/
│   ├── constants/         # API endpoints, asset keys, color tokens
│   ├── errors/            # Exceptions, Failures, Error Handlers
│   ├── network/           # Dio HTTP client, Interceptors, SSL Pinning
│   ├── theme/             # Light & Dark theme definitions
│   └── utils/             # Formatters, validators, loggers
│
├── features/              # Feature-driven modular structure
│   └── feature_name/      # e.g., auth, appointments, consultation
│       ├── data/
│       │   ├── datasources/   # Remote (Dio/API) & Local (Hive/Isar)
│       │   ├── models/        # JSON serialization (freezed / json_serializable)
│       │   └── repositories/  # Implementation of domain repositories
│       ├── domain/
│       │   ├── entities/      # Pure Dart business objects (no JSON logic)
│       │   ├── repositories/  # Repository interfaces (contracts)
│       │   └── usecases/      # Single-responsibility business logic
│       └── presentation/
│           ├── bloc/          # State management (Bloc/Cubit or Notifier)
│           ├── pages/         # Screens and views
│           └── widgets/       # Feature-specific reusable UI components
│
└── main.dart              # Entry point, dependency injection, app config
```

### 5.2 Resilient Network Client (Dio) with Auto-Refresh
```dart
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  late final Dio dio;
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  ApiClient({required String baseUrl}) {
    dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Accept': 'application/json'},
    ));

    dio.interceptors.add(
      QueuedInterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await secureStorage.read(key: 'jwt_access');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          if (error.response?.statusCode == 401) {
            final refreshed = await _performTokenRefresh();
            if (refreshed) {
              final retryResponse = await dio.fetch(error.requestOptions);
              return handler.resolve(retryResponse);
            }
          }
          return handler.next(error);
        },
      ),
    );
  }

  Future<bool> _performTokenRefresh() async {
    final refresh = await secureStorage.read(key: 'jwt_refresh');
    if (refresh == null) return false;
    try {
      final res = await Dio().post(
        '${dio.options.baseUrl}/auth/refresh',
        data: {'refresh_token': refresh},
      );
      if (res.statusCode == 200) {
        await secureStorage.write(key: 'jwt_access', value: res.data['access_token']);
        await secureStorage.write(key: 'jwt_refresh', value: res.data['refresh_token']);
        return true;
      }
    } catch (_) {
      await secureStorage.deleteAll();
    }
    return false;
  }
}
```

---

## 6. Docker Deployment Topology
```yaml
version: '3.9'

services:
  postgres:
    image: postgres:16-alpine
    restart: always
    environment:
      POSTGRES_DB: krishi_prod
      POSTGRES_USER: krishi_admin
      POSTGRES_PASSWORD_FILE: /run/secrets/pg_password
    volumes:
      - postgres_data:/var/lib/postgresql/data
    networks:
      - internal_mesh

  redis:
    image: redis:7-alpine
    restart: always
    command: ["redis-server", "--appendonly", "yes"]
    volumes:
      - redis_data:/data
    networks:
      - internal_mesh

  backend:
    build:
      context: ./backend
      dockerfile: Dockerfile
    restart: always
    command: uvicorn core.asgi:app --host 0.0.0.0 --port 8000 --workers 4
    environment:
      - DATABASE_URL=postgresql://krishi_admin:...@postgres:5432/krishi_prod
      - REDIS_URL=redis://redis:6379/0
    depends_on:
      - postgres
      - redis
    networks:
      - internal_mesh

  nginx:
    image: nginx:alpine
    restart: always
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/conf.d:/etc/nginx/conf.d
      - /etc/letsencrypt:/etc/letsencrypt:ro
    depends_on:
      - backend
    networks:
      - internal_mesh

networks:
  internal_mesh:
    driver: bridge

volumes:
  postgres_data:
  redis_data:
```
