USE EcoSortCommunityDB;
GO

/*
  Demo accounts for testing community permissions.
  These inserts are idempotent so the script can run whenever the Docker stack starts.
*/
IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE email = N'admin.community@ecosort.local')
BEGIN
    INSERT INTO dbo.users (firebase_uid, display_name, email, total_points)
    VALUES (N'demo-community-admin-uid', N'Demo Community Admin', N'admin.community@ecosort.local', 350);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE email = N'moderator.community@ecosort.local')
BEGIN
    INSERT INTO dbo.users (firebase_uid, display_name, email, total_points)
    VALUES (N'demo-community-moderator-uid', N'Demo Community Moderator', N'moderator.community@ecosort.local', 220);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE email = N'member.community@ecosort.local')
BEGIN
    INSERT INTO dbo.users (firebase_uid, display_name, email, total_points)
    VALUES (N'demo-community-member-uid', N'Demo Community Member', N'member.community@ecosort.local', 80);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE email = N'pending.community@ecosort.local')
BEGIN
    INSERT INTO dbo.users (firebase_uid, display_name, email, total_points)
    VALUES (N'demo-community-pending-uid', N'Demo Pending Request', N'pending.community@ecosort.local', 10);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE email = N'outsider.community@ecosort.local')
BEGIN
    INSERT INTO dbo.users (firebase_uid, display_name, email, total_points)
    VALUES (N'demo-community-outsider-uid', N'Demo Community Outsider', N'outsider.community@ecosort.local', 0);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.users WHERE email = N'banned.community@ecosort.local')
BEGIN
    INSERT INTO dbo.users (firebase_uid, display_name, email, total_points)
    VALUES (N'demo-community-banned-uid', N'Demo Banned Member', N'banned.community@ecosort.local', 5);
END
GO

DECLARE @community_id BIGINT = (
    SELECT TOP 1 id FROM dbo.communities WHERE name = N'ECOMeSort Green Crew'
);

IF @community_id IS NOT NULL
BEGIN
    DECLARE @admin_id BIGINT = (SELECT id FROM dbo.users WHERE email = N'admin.community@ecosort.local');
    DECLARE @moderator_id BIGINT = (SELECT id FROM dbo.users WHERE email = N'moderator.community@ecosort.local');
    DECLARE @member_id BIGINT = (SELECT id FROM dbo.users WHERE email = N'member.community@ecosort.local');
    DECLARE @pending_id BIGINT = (SELECT id FROM dbo.users WHERE email = N'pending.community@ecosort.local');
    DECLARE @banned_id BIGINT = (SELECT id FROM dbo.users WHERE email = N'banned.community@ecosort.local');

    IF NOT EXISTS (SELECT 1 FROM dbo.community_members WHERE community_id = @community_id AND user_id = @admin_id)
        INSERT INTO dbo.community_members (community_id, user_id, role, status)
        VALUES (@community_id, @admin_id, N'ADMIN', N'ACTIVE');

    IF NOT EXISTS (SELECT 1 FROM dbo.community_members WHERE community_id = @community_id AND user_id = @moderator_id)
        INSERT INTO dbo.community_members (community_id, user_id, role, status)
        VALUES (@community_id, @moderator_id, N'MODERATOR', N'ACTIVE');

    IF NOT EXISTS (SELECT 1 FROM dbo.community_members WHERE community_id = @community_id AND user_id = @member_id)
        INSERT INTO dbo.community_members (community_id, user_id, role, status)
        VALUES (@community_id, @member_id, N'MEMBER', N'ACTIVE');

    IF NOT EXISTS (SELECT 1 FROM dbo.community_members WHERE community_id = @community_id AND user_id = @pending_id)
        INSERT INTO dbo.community_members (community_id, user_id, role, status)
        VALUES (@community_id, @pending_id, N'MEMBER', N'PENDING');

    IF NOT EXISTS (SELECT 1 FROM dbo.community_members WHERE community_id = @community_id AND user_id = @banned_id)
        INSERT INTO dbo.community_members (community_id, user_id, role, status)
        VALUES (@community_id, @banned_id, N'MEMBER', N'BANNED');
END
GO

PRINT N'Community permission demo seed completed.';
GO
