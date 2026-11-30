/*
  EcoSort Community Database - SQL Server
  Purpose: Backend database for Flutter + Spring Boot community/group module.
  Recommended DBMS: SQL Server 2019+ / SQL Server Express / Azure SQL

  Run in SQL Server Management Studio (SSMS):
  1. Open this file
  2. Execute all
*/

IF DB_ID(N'EcoSortCommunityDB') IS NULL
BEGIN
    CREATE DATABASE EcoSortCommunityDB;
END
GO

USE EcoSortCommunityDB;
GO

/* =========================================================
   DROP TABLES - safe reset section
   Uncomment this block only when you want to recreate all tables.
========================================================= */
/*
DROP TABLE IF EXISTS dbo.notifications;
DROP TABLE IF EXISTS dbo.reports;
DROP TABLE IF EXISTS dbo.point_transactions;
DROP TABLE IF EXISTS dbo.event_participants;
DROP TABLE IF EXISTS dbo.community_events;
DROP TABLE IF EXISTS dbo.comments;
DROP TABLE IF EXISTS dbo.posts;
DROP TABLE IF EXISTS dbo.community_members;
DROP TABLE IF EXISTS dbo.communities;
DROP TABLE IF EXISTS dbo.organizations;
DROP TABLE IF EXISTS dbo.users;
GO
*/

/* =========================================================
   USERS
========================================================= */
IF OBJECT_ID(N'dbo.users', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.users (
        id BIGINT IDENTITY(1,1) NOT NULL,
        firebase_uid NVARCHAR(128) NOT NULL,
        display_name NVARCHAR(255) NOT NULL,
        email NVARCHAR(255) NOT NULL,
        photo_url NVARCHAR(1000) NULL,
        total_points INT NOT NULL CONSTRAINT df_users_total_points DEFAULT 0,
        status NVARCHAR(50) NOT NULL CONSTRAINT df_users_status DEFAULT N'ACTIVE',
        created_at DATETIME2 NOT NULL CONSTRAINT df_users_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_users_updated_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_users PRIMARY KEY (id),
        CONSTRAINT uq_users_firebase_uid UNIQUE (firebase_uid),
        CONSTRAINT uq_users_email UNIQUE (email),
        CONSTRAINT ck_users_total_points CHECK (total_points >= 0),
        CONSTRAINT ck_users_status CHECK (status IN (N'ACTIVE', N'BANNED', N'DELETED'))
    );
END
GO

/* =========================================================
   ORGANIZATIONS
========================================================= */
IF OBJECT_ID(N'dbo.organizations', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.organizations (
        id BIGINT IDENTITY(1,1) NOT NULL,
        name NVARCHAR(255) NOT NULL,
        description NVARCHAR(1000) NULL,
        avatar_url NVARCHAR(1000) NULL,
        owner_id BIGINT NOT NULL,
        verification_status NVARCHAR(50) NOT NULL CONSTRAINT df_organizations_verification_status DEFAULT N'UNVERIFIED',
        created_at DATETIME2 NOT NULL CONSTRAINT df_organizations_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_organizations_updated_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_organizations PRIMARY KEY (id),
        CONSTRAINT fk_organizations_owner FOREIGN KEY (owner_id) REFERENCES dbo.users(id),
        CONSTRAINT ck_organizations_verification_status CHECK (
            verification_status IN (N'UNVERIFIED', N'PENDING', N'VERIFIED', N'REJECTED', N'LOCKED')
        )
    );
END
GO

/* =========================================================
   COMMUNITIES / GROUPS
========================================================= */
IF OBJECT_ID(N'dbo.communities', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.communities (
        id BIGINT IDENTITY(1,1) NOT NULL,
        organization_id BIGINT NULL,
        name NVARCHAR(255) NOT NULL,
        description NVARCHAR(1000) NULL,
        category NVARCHAR(100) NULL,
        avatar_url NVARCHAR(1000) NULL,
        visibility NVARCHAR(50) NOT NULL CONSTRAINT df_communities_visibility DEFAULT N'PUBLIC',
        created_by BIGINT NOT NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT df_communities_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_communities_updated_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_communities PRIMARY KEY (id),
        CONSTRAINT fk_communities_organization FOREIGN KEY (organization_id) REFERENCES dbo.organizations(id),
        CONSTRAINT fk_communities_created_by FOREIGN KEY (created_by) REFERENCES dbo.users(id),
        CONSTRAINT ck_communities_visibility CHECK (visibility IN (N'PUBLIC', N'PRIVATE', N'INVITE_ONLY'))
    );
END
GO

/* =========================================================
   COMMUNITY MEMBERS
========================================================= */
IF OBJECT_ID(N'dbo.community_members', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.community_members (
        id BIGINT IDENTITY(1,1) NOT NULL,
        community_id BIGINT NOT NULL,
        user_id BIGINT NOT NULL,
        role NVARCHAR(50) NOT NULL CONSTRAINT df_community_members_role DEFAULT N'MEMBER',
        status NVARCHAR(50) NOT NULL CONSTRAINT df_community_members_status DEFAULT N'ACTIVE',
        joined_at DATETIME2 NOT NULL CONSTRAINT df_community_members_joined_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_community_members PRIMARY KEY (id),
        CONSTRAINT fk_community_members_community FOREIGN KEY (community_id) REFERENCES dbo.communities(id),
        CONSTRAINT fk_community_members_user FOREIGN KEY (user_id) REFERENCES dbo.users(id),
        CONSTRAINT uq_community_members_community_user UNIQUE (community_id, user_id),
        CONSTRAINT ck_community_members_role CHECK (role IN (N'OWNER', N'ADMIN', N'MODERATOR', N'MEMBER')),
        CONSTRAINT ck_community_members_status CHECK (status IN (N'ACTIVE', N'PENDING', N'BANNED', N'LEFT'))
    );
END
GO

/* =========================================================
   POSTS
========================================================= */
IF OBJECT_ID(N'dbo.posts', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.posts (
        id BIGINT IDENTITY(1,1) NOT NULL,
        community_id BIGINT NOT NULL,
        author_id BIGINT NOT NULL,
        type NVARCHAR(50) NOT NULL,
        title NVARCHAR(255) NOT NULL,
        content NVARCHAR(MAX) NOT NULL,
        tags NVARCHAR(500) NULL,
        status NVARCHAR(50) NOT NULL CONSTRAINT df_posts_status DEFAULT N'PENDING',
        approved_by BIGINT NULL,
        approved_at DATETIME2 NULL,
        rejection_reason NVARCHAR(500) NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT df_posts_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_posts_updated_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_posts PRIMARY KEY (id),
        CONSTRAINT fk_posts_community FOREIGN KEY (community_id) REFERENCES dbo.communities(id),
        CONSTRAINT fk_posts_author FOREIGN KEY (author_id) REFERENCES dbo.users(id),
        CONSTRAINT fk_posts_approved_by FOREIGN KEY (approved_by) REFERENCES dbo.users(id),
        CONSTRAINT ck_posts_type CHECK (
            type IN (
                N'ANNOUNCEMENT',
                N'SHARE',
                N'QUESTION',
                N'EXPERIENCE',
                N'HELP_REQUEST',
                N'CALL_TO_ACTION',
                N'EVENT_RECAP',
                N'FEEDBACK'
            )
        ),
        CONSTRAINT ck_posts_status CHECK (status IN (N'PENDING', N'APPROVED', N'REJECTED', N'HIDDEN', N'DELETED'))
    );
END
GO

IF COL_LENGTH('dbo.posts', 'tags') IS NULL
BEGIN
    ALTER TABLE dbo.posts ADD tags NVARCHAR(500) NULL;
END
GO

IF OBJECT_ID(N'ck_posts_type', N'C') IS NOT NULL
BEGIN
    ALTER TABLE dbo.posts DROP CONSTRAINT ck_posts_type;
END
GO

ALTER TABLE dbo.posts ADD CONSTRAINT ck_posts_type CHECK (
    type IN (
        N'ANNOUNCEMENT',
        N'SHARE',
        N'QUESTION',
        N'EXPERIENCE',
        N'HELP_REQUEST',
        N'CALL_TO_ACTION',
        N'EVENT_RECAP',
        N'FEEDBACK'
    )
);
GO

/* =========================================================
   COMMENTS
========================================================= */
IF OBJECT_ID(N'dbo.comments', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.comments (
        id BIGINT IDENTITY(1,1) NOT NULL,
        post_id BIGINT NOT NULL,
        author_id BIGINT NOT NULL,
        content NVARCHAR(MAX) NOT NULL,
        status NVARCHAR(50) NOT NULL CONSTRAINT df_comments_status DEFAULT N'VISIBLE',
        created_at DATETIME2 NOT NULL CONSTRAINT df_comments_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_comments_updated_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_comments PRIMARY KEY (id),
        CONSTRAINT fk_comments_post FOREIGN KEY (post_id) REFERENCES dbo.posts(id),
        CONSTRAINT fk_comments_author FOREIGN KEY (author_id) REFERENCES dbo.users(id),
        CONSTRAINT ck_comments_status CHECK (status IN (N'VISIBLE', N'HIDDEN', N'DELETED'))
    );
END
GO

/* =========================================================
   COMMUNITY EVENTS
========================================================= */
IF OBJECT_ID(N'dbo.community_events', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.community_events (
        id BIGINT IDENTITY(1,1) NOT NULL,
        community_id BIGINT NOT NULL,
        title NVARCHAR(255) NOT NULL,
        description NVARCHAR(1000) NULL,
        location NVARCHAR(255) NULL,
        start_time DATETIME2 NOT NULL,
        end_time DATETIME2 NULL,
        max_participants INT NULL,
        reward_points INT NOT NULL CONSTRAINT df_community_events_reward_points DEFAULT 0,
        status NVARCHAR(50) NOT NULL CONSTRAINT df_community_events_status DEFAULT N'OPEN',
        created_by BIGINT NOT NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT df_community_events_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_community_events_updated_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_community_events PRIMARY KEY (id),
        CONSTRAINT fk_community_events_community FOREIGN KEY (community_id) REFERENCES dbo.communities(id),
        CONSTRAINT fk_community_events_created_by FOREIGN KEY (created_by) REFERENCES dbo.users(id),
        CONSTRAINT ck_community_events_status CHECK (status IN (N'DRAFT', N'OPEN', N'CLOSED', N'CANCELLED', N'FINISHED')),
        CONSTRAINT ck_community_events_max_participants CHECK (max_participants IS NULL OR max_participants > 0),
        CONSTRAINT ck_community_events_reward_points CHECK (reward_points >= 0)
    );
END
GO

/* =========================================================
   EVENT PARTICIPANTS
========================================================= */
IF OBJECT_ID(N'dbo.event_participants', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.event_participants (
        id BIGINT IDENTITY(1,1) NOT NULL,
        event_id BIGINT NOT NULL,
        user_id BIGINT NOT NULL,
        status NVARCHAR(50) NOT NULL CONSTRAINT df_event_participants_status DEFAULT N'REGISTERED',
        registered_at DATETIME2 NOT NULL CONSTRAINT df_event_participants_registered_at DEFAULT SYSUTCDATETIME(),
        checked_in_at DATETIME2 NULL,
        confirmed_by BIGINT NULL,

        CONSTRAINT pk_event_participants PRIMARY KEY (id),
        CONSTRAINT fk_event_participants_event FOREIGN KEY (event_id) REFERENCES dbo.community_events(id),
        CONSTRAINT fk_event_participants_user FOREIGN KEY (user_id) REFERENCES dbo.users(id),
        CONSTRAINT fk_event_participants_confirmed_by FOREIGN KEY (confirmed_by) REFERENCES dbo.users(id),
        CONSTRAINT uq_event_participants_event_user UNIQUE (event_id, user_id),
        CONSTRAINT ck_event_participants_status CHECK (status IN (N'REGISTERED', N'ATTENDED', N'CANCELLED', N'ABSENT'))
    );
END
GO

/* =========================================================
   POINT TRANSACTIONS
========================================================= */
IF OBJECT_ID(N'dbo.point_transactions', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.point_transactions (
        id BIGINT IDENTITY(1,1) NOT NULL,
        user_id BIGINT NOT NULL,
        source_type NVARCHAR(50) NOT NULL,
        source_id BIGINT NULL,
        points INT NOT NULL,
        description NVARCHAR(500) NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT df_point_transactions_created_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_point_transactions PRIMARY KEY (id),
        CONSTRAINT fk_point_transactions_user FOREIGN KEY (user_id) REFERENCES dbo.users(id),
        CONSTRAINT ck_point_transactions_source_type CHECK (
            source_type IN (
                N'POST_APPROVED',
                N'EVENT_ATTENDED',
                N'MISSION_COMPLETED',
                N'SCAN_COMPLETED',
                N'GUIDE_COMPLETED',
                N'REWARD_REDEEMED',
                N'ADMIN_ADJUSTMENT'
            )
        )
    );
END
GO

/* =========================================================
   REPORTS
========================================================= */
IF OBJECT_ID(N'dbo.reports', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.reports (
        id BIGINT IDENTITY(1,1) NOT NULL,
        reporter_id BIGINT NOT NULL,
        target_type NVARCHAR(50) NOT NULL,
        target_id BIGINT NOT NULL,
        reason NVARCHAR(100) NOT NULL,
        detail NVARCHAR(1000) NULL,
        status NVARCHAR(50) NOT NULL CONSTRAINT df_reports_status DEFAULT N'PENDING',
        handled_by BIGINT NULL,
        handled_at DATETIME2 NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT df_reports_created_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_reports PRIMARY KEY (id),
        CONSTRAINT fk_reports_reporter FOREIGN KEY (reporter_id) REFERENCES dbo.users(id),
        CONSTRAINT fk_reports_handled_by FOREIGN KEY (handled_by) REFERENCES dbo.users(id),
        CONSTRAINT ck_reports_target_type CHECK (target_type IN (N'POST', N'COMMENT', N'USER', N'COMMUNITY')),
        CONSTRAINT ck_reports_status CHECK (status IN (N'PENDING', N'REVIEWING', N'RESOLVED', N'REJECTED'))
    );
END
GO

/* =========================================================
   NOTIFICATIONS
========================================================= */
IF OBJECT_ID(N'dbo.notifications', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.notifications (
        id BIGINT IDENTITY(1,1) NOT NULL,
        user_id BIGINT NOT NULL,
        title NVARCHAR(255) NOT NULL,
        content NVARCHAR(1000) NULL,
        type NVARCHAR(50) NOT NULL,
        is_read BIT NOT NULL CONSTRAINT df_notifications_is_read DEFAULT 0,
        created_at DATETIME2 NOT NULL CONSTRAINT df_notifications_created_at DEFAULT SYSUTCDATETIME(),

        CONSTRAINT pk_notifications PRIMARY KEY (id),
        CONSTRAINT fk_notifications_user FOREIGN KEY (user_id) REFERENCES dbo.users(id),
        CONSTRAINT ck_notifications_type CHECK (
            type IN (
                N'POST_APPROVED',
                N'POST_REJECTED',
                N'NEW_COMMENT',
                N'NEW_EVENT',
                N'EVENT_CONFIRMED',
                N'POINT_RECEIVED',
                N'SYSTEM'
            )
        )
    );
END
GO

/* =========================================================
   INDEXES
========================================================= */
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_communities_category' AND object_id = OBJECT_ID(N'dbo.communities'))
    CREATE INDEX ix_communities_category ON dbo.communities(category);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_community_members_user' AND object_id = OBJECT_ID(N'dbo.community_members'))
    CREATE INDEX ix_community_members_user ON dbo.community_members(user_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_posts_community_status_created' AND object_id = OBJECT_ID(N'dbo.posts'))
    CREATE INDEX ix_posts_community_status_created ON dbo.posts(community_id, status, created_at DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_comments_post_created' AND object_id = OBJECT_ID(N'dbo.comments'))
    CREATE INDEX ix_comments_post_created ON dbo.comments(post_id, created_at DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_events_community_start' AND object_id = OBJECT_ID(N'dbo.community_events'))
    CREATE INDEX ix_events_community_start ON dbo.community_events(community_id, start_time);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_point_transactions_user_created' AND object_id = OBJECT_ID(N'dbo.point_transactions'))
    CREATE INDEX ix_point_transactions_user_created ON dbo.point_transactions(user_id, created_at DESC);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_notifications_user_read_created' AND object_id = OBJECT_ID(N'dbo.notifications'))
    CREATE INDEX ix_notifications_user_read_created ON dbo.notifications(user_id, is_read, created_at DESC);
GO

/* =========================================================
   SEED DATA - optional demo data
========================================================= */
IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE email = N'admin@ecosort.local')
BEGIN
    INSERT INTO dbo.users (firebase_uid, display_name, email, photo_url, total_points)
    VALUES
        (N'demo-admin-firebase-uid', N'ECOMeSort Admin', N'admin@ecosort.local', NULL, 100),
        (N'demo-user-firebase-uid', N'Người dùng Demo', N'user@ecosort.local', NULL, 25);
END
GO

DECLARE @admin_id BIGINT = (SELECT id FROM dbo.users WHERE email = N'admin@ecosort.local');
DECLARE @user_id BIGINT = (SELECT id FROM dbo.users WHERE email = N'user@ecosort.local');

IF @admin_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.organizations WHERE name = N'ECOMeSort Club')
BEGIN
    INSERT INTO dbo.organizations (name, description, owner_id, verification_status)
    VALUES (N'ECOMeSort Club', N'Tổ chức cộng đồng xanh của ECOMeSort.', @admin_id, N'VERIFIED');
END
GO

DECLARE @admin_id2 BIGINT = (SELECT id FROM dbo.users WHERE email = N'admin@ecosort.local');
DECLARE @user_id2 BIGINT = (SELECT id FROM dbo.users WHERE email = N'user@ecosort.local');
DECLARE @org_id BIGINT = (SELECT id FROM dbo.organizations WHERE name = N'ECOMeSort Club');

IF @admin_id2 IS NOT NULL AND @org_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.communities WHERE name = N'ECOMeSort Green Crew')
BEGIN
    INSERT INTO dbo.communities (organization_id, name, description, category, visibility, created_by)
    VALUES (
        @org_id,
        N'ECOMeSort Green Crew',
        N'Hội nhóm chia sẻ bài viết, duyệt nội dung và tổ chức hoạt động xanh.',
        N'Môi trường',
        N'PUBLIC',
        @admin_id2
    );
END
GO

DECLARE @admin_id3 BIGINT = (SELECT id FROM dbo.users WHERE email = N'admin@ecosort.local');
DECLARE @user_id3 BIGINT = (SELECT id FROM dbo.users WHERE email = N'user@ecosort.local');
DECLARE @community_id BIGINT = (SELECT id FROM dbo.communities WHERE name = N'ECOMeSort Green Crew');

IF @community_id IS NOT NULL AND @admin_id3 IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.community_members WHERE community_id = @community_id AND user_id = @admin_id3)
    BEGIN
        INSERT INTO dbo.community_members (community_id, user_id, role, status)
        VALUES (@community_id, @admin_id3, N'OWNER', N'ACTIVE');
    END

    IF @user_id3 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.community_members WHERE community_id = @community_id AND user_id = @user_id3)
    BEGIN
        INSERT INTO dbo.community_members (community_id, user_id, role, status)
        VALUES (@community_id, @user_id3, N'MEMBER', N'ACTIVE');
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.posts WHERE community_id = @community_id AND title = N'Lịch hoạt động xanh tuần này')
    BEGIN
        INSERT INTO dbo.posts (community_id, author_id, type, title, content, status, approved_by, approved_at)
        VALUES (
            @community_id,
            @admin_id3,
            N'ANNOUNCEMENT',
            N'Lịch hoạt động xanh tuần này',
            N'Nhóm sẽ có hoạt động dọn rác công viên và đặt hộp thu pin. Thành viên đăng ký trong mục sự kiện.',
            N'APPROVED',
            @admin_id3,
            SYSUTCDATETIME()
        );
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.community_events WHERE community_id = @community_id AND title = N'Dọn rác công viên cuối tuần')
    BEGIN
        INSERT INTO dbo.community_events (
            community_id,
            title,
            description,
            location,
            start_time,
            max_participants,
            reward_points,
            status,
            created_by
        )
        VALUES (
            @community_id,
            N'Dọn rác công viên cuối tuần',
            N'Tập trung phân loại nhựa, giấy và rác nguy hại sau buổi dọn vệ sinh.',
            N'Công viên trung tâm',
            DATEADD(DAY, 7, SYSUTCDATETIME()),
            30,
            10,
            N'OPEN',
            @admin_id3
        );
    END
END
GO

PRINT N'EcoSortCommunityDB created successfully.';
GO
