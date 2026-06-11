# ECOMeSort Spring Boot Server

Backend API cho module Hội nhóm của Flutter app.

## Stack

- Java 17
- Spring Boot 3.3.5
- Spring Web
- Spring Data JPA
- SQL Server
- Docker / Docker Compose

## Chạy nhanh bằng Docker Compose

Từ root của repository:

```bash
cp .env.example .env
```

Sau đó chạy:

```bash
docker compose up --build
```

Compose sẽ tự chạy 3 service:

```text
sqlserver        SQL Server 2022
sqlserver-init   Tạo database, bảng và seed data
server           Spring Boot API
```

Server chạy tại:

```text
http://localhost:8080
```

Database mặc định:

```text
EcoSortCommunityDB
```

Tài khoản SQL Server mặc định:

```text
username: sa
password: YourStrongPassword123
```

Có thể đổi password trong `.env`:

```bash
MSSQL_SA_PASSWORD=YourStrongPassword123
```

SQL Server yêu cầu mật khẩu mạnh: ít nhất 8 ký tự, có chữ hoa, chữ thường và số/ký tự đặc biệt.

## Chạy server không dùng Docker

Cần có SQL Server đang chạy và đã tạo database bằng script SQL.

```bash
cd server
mvn spring-boot:run
```

Biến môi trường mặc định:

```bash
DB_URL=jdbc:sqlserver://localhost:1433;databaseName=EcoSortCommunityDB;encrypt=true;trustServerCertificate=true
DB_USERNAME=sa
DB_PASSWORD=YourStrongPassword123
```

Hoặc sửa trực tiếp trong:

```text
server/src/main/resources/application.yml
```

## Auth MVP hiện tại

Backend hiện có endpoint đồng bộ user:

```http
POST /api/auth/sync
```

Flutter gọi endpoint này trước khi tải hội nhóm để tự tạo user trong SQL Server nếu email Google chưa tồn tại.

Các API còn lại tạm dùng demo auth bằng header:

```http
X-Demo-User-Email: admin@ecosort.local
```

Sau này thay bằng Firebase Admin SDK:

```http
Authorization: Bearer <Firebase ID Token>
```

## Endpoint chính

```http
POST /api/auth/sync
GET  /api/me

GET  /api/communities
POST /api/communities/{communityId}/join
POST /api/communities/{communityId}/leave

GET  /api/communities/{communityId}/posts
GET  /api/communities/{communityId}/posts/pending
POST /api/communities/{communityId}/posts
POST /api/posts/{postId}/approve
POST /api/posts/{postId}/reject

GET  /api/posts/{postId}/comments
POST /api/posts/{postId}/comments
DELETE /api/comments/{commentId}

GET  /api/communities/{communityId}/events
POST /api/events/{eventId}/register
POST /api/events/{eventId}/confirm-attendance
```

## Test nhanh bằng curl

```bash
curl -H "X-Demo-User-Email: admin@ecosort.local" http://localhost:8080/api/communities
```

Sync user mới:

```bash
curl -X POST http://localhost:8080/api/auth/sync \
  -H "Content-Type: application/json" \
  -d '{"displayName":"Demo User","email":"demo@ecosort.local","firebaseUid":"demo@ecosort.local"}'
```

Join community:

```bash
curl -X POST \
  -H "X-Demo-User-Email: demo@ecosort.local" \
  http://localhost:8080/api/communities/1/join
```

## Flutter API base URL

Flutter client dùng:

```dart
const String.fromEnvironment(
  'ECOSORT_API_BASE_URL',
  defaultValue: 'http://10.16.190.58:8080/api',
)
```

Chạy Flutter với Android emulator:

```bash
flutter run --dart-define=ECOSORT_API_BASE_URL=http://10.0.2.2:8080/api
```

Nếu dùng máy thật, đổi `10.0.2.2` thành IP LAN của máy chạy server:

```bash
flutter run --dart-define=ECOSORT_API_BASE_URL=http://10.16.190.58:8080/api
```

## Clean / reset dữ liệu Docker

Dừng container:

```bash
docker compose down
```

Xóa cả volume SQL Server để reset database:

```bash
docker compose down -v
```

Chạy lại từ đầu:

```bash
docker compose up --build
```

## Việc nên làm tiếp

- Thay demo auth bằng Firebase Admin SDK verify ID token.
- Thêm API tạo cộng đồng/sự kiện từ app.
- Thêm report/notification đầy đủ.
- Thêm Flyway hoặc Liquibase để quản lý migration SQL thay vì init script thủ công.
