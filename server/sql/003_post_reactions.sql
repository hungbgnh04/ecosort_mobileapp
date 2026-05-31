USE EcoSortCommunityDB;
GO

IF OBJECT_ID(N'dbo.post_reactions', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.post_reactions (
        id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        post_id BIGINT NOT NULL,
        user_id BIGINT NOT NULL,
        reaction_type NVARCHAR(30) NOT NULL CONSTRAINT df_post_reactions_type DEFAULT N'LIKE',
        created_at DATETIME2 NOT NULL CONSTRAINT df_post_reactions_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_post_reactions_updated_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT fk_post_reactions_post FOREIGN KEY (post_id) REFERENCES dbo.posts(id),
        CONSTRAINT fk_post_reactions_user FOREIGN KEY (user_id) REFERENCES dbo.users(id),
        CONSTRAINT uq_post_reactions_post_user UNIQUE (post_id, user_id),
        CONSTRAINT ck_post_reactions_type CHECK (reaction_type IN (N'LIKE', N'LOVE', N'CARE', N'CLAP', N'INSIGHTFUL'))
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_post_reactions_post' AND object_id = OBJECT_ID(N'dbo.post_reactions'))
    CREATE INDEX ix_post_reactions_post ON dbo.post_reactions(post_id);
GO
