# ECOMeSort Spring Boot Server

Backend API cho module Hội nhóm của Flutter app.

## Stack

- Java 17
- Spring Boot 3.3.5
- Spring Web
- Spring Data JPA
- SQL Server

## Chuẩn bị database

Chạy file SQL Server đã tạo trước đó để có database:

```sql
EcoSortCommunityDB
```

Script có seed sẵn 2 user demo:

```text
admin@ecosort.local
user@ecosort.local
```

## Cấu hình kết nối SQL Server

Mặc định app đọc biến môi trường:

```bash
DB_URL=jdbc:sqlserver://localhost:1433;databaseName=EcoSortCommunityDB;encrypt=true;trustServerCertificate=true
DB_USERNAME=sa
DB_PASSWORD=YourStrongPassword123
```

Hoặc sửa trực tiếp trong:

```text
server/src/main/resources/application.yml
```

## Chạy server

```bash
cd server
mvn spring-boot:run
```

Server chạy tại:

```text
http://localhost:8080
```

## Auth MVP hiện tại

Hiện tại backend dùng demo auth bằng header:

```http
X-Demo-User-Email: admin@ecosort.local
```

Lý do: để test nhanh server-client sau khi tách hệ thống.

Sau này thay bằng Firebase Admin SDK:

```http
Authorization: Bearer <Firebase ID Token>
```

## Endpoint chính

```http
GET  /api/me
GET  /api/communities
POST /api/communities/{communityId}/join
POST /api/communities/{communityId}/leave
GET  /api/communities/{communityId}/posts
GET  /api/communities/{communityId}/posts/pending
POST /api/communities/{communityId}/posts
POST /api/posts/{postId}/approve
POST /api/posts/{postId}/reject
GET  /api/communities/{communityId}/events
POST /api/events/{eventId}/register
POST /api/events/{eventId}/confirm-attendance
```

## Test nhanh bằng curl

```bash
curl -H "X-Demo-User-Email: admin@ecosort.local" http://localhost:8080/api/communities
```

```bash
curl -X POST -H "X-Demo-User-Email: user@ecosort.local" http://localhost:8080/api/communities/1/join
```

## Flutter API base URL

Flutter client dùng:

```dart
const String.fromEnvironment(
  'ECOSORT_API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8080/api',
)
```

Chạy Flutter với server local:

```bash
flutter run --dart-define=ECOSORT_API_BASE_URL=http://10.0.2.2:8080/api
```

Nếu dùng máy thật, đổi `10.0.2.2` thành IP LAN của máy chạy server.

## Việc cần làm tiếp

- Thay demo auth bằng Firebase Admin SDK verify ID token.
- Refactor `CommunityScreen` để lấy dữ liệu thật từ `CommunityApiService` thay vì local mock.
- Thêm endpoint comment/report/notification.
- Thêm Flyway hoặc Liquibase để quản lý migration SQL.
