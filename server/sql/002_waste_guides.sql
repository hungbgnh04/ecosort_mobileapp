USE EcoSortCommunityDB;
GO

IF OBJECT_ID(N'dbo.waste_guide_steps', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.waste_guide_steps (
        id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        guide_id BIGINT NOT NULL,
        step_order INT NOT NULL,
        title NVARCHAR(255) NOT NULL,
        body NVARCHAR(MAX) NOT NULL,
        points INT NOT NULL CONSTRAINT df_waste_guide_steps_points DEFAULT 1,
        icon_name NVARCHAR(100) NULL,
        image_asset NVARCHAR(1000) NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT df_waste_guide_steps_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT fk_waste_guide_steps_guide FOREIGN KEY (guide_id) REFERENCES dbo.waste_guides(id),
        CONSTRAINT ck_waste_guide_steps_points CHECK (points >= 0)
    );
END
GO

IF OBJECT_ID(N'dbo.waste_guides', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.waste_guides (
        id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        category_id BIGINT NOT NULL,
        title NVARCHAR(255) NOT NULL,
        summary NVARCHAR(1000) NULL,
        recommended_bin NVARCHAR(255) NULL,
        active BIT NOT NULL CONSTRAINT df_waste_guides_active DEFAULT 1,
        created_at DATETIME2 NOT NULL CONSTRAINT df_waste_guides_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_waste_guides_updated_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT fk_waste_guides_category FOREIGN KEY (category_id) REFERENCES dbo.waste_categories(id)
    );
END
GO

IF OBJECT_ID(N'dbo.waste_categories', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.waste_categories (
        id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        category_key NVARCHAR(100) NOT NULL UNIQUE,
        label NVARCHAR(255) NOT NULL,
        description NVARCHAR(1000) NULL,
        bin_label NVARCHAR(255) NULL,
        recyclable BIT NOT NULL CONSTRAINT df_waste_categories_recyclable DEFAULT 0,
        created_at DATETIME2 NOT NULL CONSTRAINT df_waste_categories_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL CONSTRAINT df_waste_categories_updated_at DEFAULT SYSUTCDATETIME()
    );
END
GO

-- In case tables were created out of order in a fresh DB, rerun missing FK setup is intentionally omitted.
-- The Docker init.sql creates core tables first; this script is idempotent for seed data.

IF NOT EXISTS (SELECT 1 FROM dbo.waste_categories WHERE category_key = N'plastic')
BEGIN
    INSERT INTO dbo.waste_categories (category_key, label, description, bin_label, recyclable)
    VALUES
    (N'plastic', N'Nhựa', N'Chai, ly, hộp nhựa và vật dụng nhựa thông thường.', N'Thùng tái chế nhựa', 1),
    (N'paper_carton', N'Giấy / carton', N'Giấy, bìa carton, thùng giấy sạch và khô.', N'Thùng giấy tái chế', 1),
    (N'organic', N'Hữu cơ', N'Thức ăn thừa, vỏ trái cây, lá cây và rác phân hủy sinh học.', N'Thùng rác hữu cơ', 0),
    (N'metal', N'Kim loại', N'Lon, hộp kim loại, chi tiết kim loại không dính hóa chất.', N'Thùng kim loại / phế liệu', 1),
    (N'hazardous', N'Nguy hại', N'Pin, bóng đèn, hóa chất, vật sắc nhọn hoặc đồ có nguy cơ rò rỉ.', N'Điểm tiếp nhận rác nguy hại', 0),
    (N'rubber_tire', N'Cao su / lốp xe', N'Lốp, săm, ống cao su và vật liệu cao su kỹ thuật.', N'Điểm thu hồi lốp/cao su', 0);
END
GO

DECLARE @plastic BIGINT = (SELECT id FROM dbo.waste_categories WHERE category_key = N'plastic');
DECLARE @paper BIGINT = (SELECT id FROM dbo.waste_categories WHERE category_key = N'paper_carton');
DECLARE @organic BIGINT = (SELECT id FROM dbo.waste_categories WHERE category_key = N'organic');
DECLARE @metal BIGINT = (SELECT id FROM dbo.waste_categories WHERE category_key = N'metal');
DECLARE @hazardous BIGINT = (SELECT id FROM dbo.waste_categories WHERE category_key = N'hazardous');
DECLARE @rubber BIGINT = (SELECT id FROM dbo.waste_categories WHERE category_key = N'rubber_tire');

IF @plastic IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guides WHERE category_id = @plastic)
BEGIN
    INSERT INTO dbo.waste_guides (category_id, title, summary, recommended_bin, active)
    VALUES (@plastic, N'Checklist xử lý rác nhựa', N'Kiểm tra độ sạch, làm ráo và ép gọn trước khi đưa vào tái chế.', N'Thùng tái chế nhựa', 1);
END
GO

IF @paper IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guides WHERE category_id = @paper)
BEGIN
    INSERT INTO dbo.waste_guides (category_id, title, summary, recommended_bin, active)
    VALUES (@paper, N'Checklist xử lý giấy/carton', N'Giấy chỉ nên tái chế khi còn khô, sạch và không dính dầu/hóa chất.', N'Thùng giấy tái chế', 1);
END
GO

IF @organic IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guides WHERE category_id = @organic)
BEGIN
    INSERT INTO dbo.waste_guides (category_id, title, summary, recommended_bin, active)
    VALUES (@organic, N'Checklist xử lý rác hữu cơ', N'Tách bao bì, giảm nước rỉ và đưa vào thùng hữu cơ hoặc ủ compost.', N'Thùng rác hữu cơ', 1);
END
GO

IF @metal IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guides WHERE category_id = @metal)
BEGIN
    INSERT INTO dbo.waste_guides (category_id, title, summary, recommended_bin, active)
    VALUES (@metal, N'Checklist xử lý kim loại', N'Làm sạch tương đối, tránh cạnh sắc và gom riêng phế liệu kim loại.', N'Thùng kim loại / phế liệu', 1);
END
GO

IF @hazardous IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guides WHERE category_id = @hazardous)
BEGIN
    INSERT INTO dbo.waste_guides (category_id, title, summary, recommended_bin, active)
    VALUES (@hazardous, N'Checklist xử lý rác nguy hại', N'Không bỏ chung rác thường; cần đóng gói an toàn và đưa đến điểm tiếp nhận.', N'Điểm tiếp nhận rác nguy hại', 1);
END
GO

IF @rubber IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guides WHERE category_id = @rubber)
BEGIN
    INSERT INTO dbo.waste_guides (category_id, title, summary, recommended_bin, active)
    VALUES (@rubber, N'Checklist xử lý lốp/cao su', N'Lốp và cao su kỹ thuật cần đưa về điểm thu hồi hoặc cơ sở tái chế phù hợp.', N'Điểm thu hồi lốp/cao su', 1);
END
GO

DECLARE @guide_plastic BIGINT = (SELECT g.id FROM dbo.waste_guides g JOIN dbo.waste_categories c ON c.id = g.category_id WHERE c.category_key = N'plastic');
DECLARE @guide_paper BIGINT = (SELECT g.id FROM dbo.waste_guides g JOIN dbo.waste_categories c ON c.id = g.category_id WHERE c.category_key = N'paper_carton');
DECLARE @guide_organic BIGINT = (SELECT g.id FROM dbo.waste_guides g JOIN dbo.waste_categories c ON c.id = g.category_id WHERE c.category_key = N'organic');
DECLARE @guide_metal BIGINT = (SELECT g.id FROM dbo.waste_guides g JOIN dbo.waste_categories c ON c.id = g.category_id WHERE c.category_key = N'metal');
DECLARE @guide_hazardous BIGINT = (SELECT g.id FROM dbo.waste_guides g JOIN dbo.waste_categories c ON c.id = g.category_id WHERE c.category_key = N'hazardous');
DECLARE @guide_rubber BIGINT = (SELECT g.id FROM dbo.waste_guides g JOIN dbo.waste_categories c ON c.id = g.category_id WHERE c.category_key = N'rubber_tire');

IF @guide_plastic IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guide_steps WHERE guide_id = @guide_plastic)
BEGIN
    INSERT INTO dbo.waste_guide_steps (guide_id, step_order, title, body, points, icon_name) VALUES
    (@guide_plastic, 1, N'Kiểm tra độ bẩn', N'Nếu chai/hộp nhựa dính dầu nhớt hoặc hóa chất, không bỏ vào thùng tái chế thường.', 1, N'search'),
    (@guide_plastic, 2, N'Làm rỗng và tráng sơ', N'Đổ hết nước, bỏ thức ăn thừa và tráng sơ nếu có thể để tránh làm bẩn các vật liệu khác.', 1, N'water_drop'),
    (@guide_plastic, 3, N'Ép gọn', N'Ép dẹp chai hoặc xếp gọn ly/hộp nhựa để giảm thể tích trước khi bỏ vào thùng.', 2, N'compress'),
    (@guide_plastic, 4, N'Bỏ đúng thùng', N'Đưa vào thùng tái chế nhựa hoặc điểm thu gom nhựa sạch.', 1, N'recycling');
END
GO

IF @guide_paper IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guide_steps WHERE guide_id = @guide_paper)
BEGIN
    INSERT INTO dbo.waste_guide_steps (guide_id, step_order, title, body, points, icon_name) VALUES
    (@guide_paper, 1, N'Kiểm tra khô sạch', N'Giấy ướt, dính dầu mỡ hoặc hóa chất không nên gom chung với giấy tái chế.', 1, N'check_circle'),
    (@guide_paper, 2, N'Tách vật lạ', N'Bỏ nilon, xốp, băng keo lớn, ghim kim loại hoặc phần nhựa kèm theo.', 1, N'content_cut'),
    (@guide_paper, 3, N'Gấp phẳng', N'Gấp hoặc ép phẳng thùng carton để tiết kiệm không gian.', 2, N'inventory_2'),
    (@guide_paper, 4, N'Bỏ đúng nơi', N'Đưa vào thùng giấy tái chế hoặc điểm thu gom giấy/carton.', 1, N'recycling');
END
GO

IF @guide_organic IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guide_steps WHERE guide_id = @guide_organic)
BEGIN
    INSERT INTO dbo.waste_guide_steps (guide_id, step_order, title, body, points, icon_name) VALUES
    (@guide_organic, 1, N'Tách bao bì', N'Tách túi nilon, hộp nhựa, kim loại hoặc vật không phân hủy ra khỏi rác hữu cơ.', 1, N'category'),
    (@guide_organic, 2, N'Giảm nước rỉ', N'Đổ bớt nước, để ráo tương đối và buộc kín nếu có mùi.', 1, N'opacity'),
    (@guide_organic, 3, N'Đưa vào thùng hữu cơ', N'Bỏ vào thùng rác hữu cơ hoặc khu ủ compost nếu địa phương hỗ trợ.', 2, N'eco');
END
GO

IF @guide_metal IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guide_steps WHERE guide_id = @guide_metal)
BEGIN
    INSERT INTO dbo.waste_guide_steps (guide_id, step_order, title, body, points, icon_name) VALUES
    (@guide_metal, 1, N'Làm sạch tương đối', N'Đổ hết dung dịch còn lại và làm sạch tương đối nếu an toàn.', 1, N'cleaning_services'),
    (@guide_metal, 2, N'Chú ý cạnh sắc', N'Nếu vật kim loại có cạnh sắc, bọc lại hoặc để trong hộp cứng trước khi gom.', 1, N'warning'),
    (@guide_metal, 3, N'Gom riêng kim loại', N'Đưa vào thùng kim loại, điểm phế liệu hoặc cơ sở thu mua phù hợp.', 2, N'recycling');
END
GO

IF @guide_hazardous IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guide_steps WHERE guide_id = @guide_hazardous)
BEGIN
    INSERT INTO dbo.waste_guide_steps (guide_id, step_order, title, body, points, icon_name) VALUES
    (@guide_hazardous, 1, N'Không cầm tay trần', N'Dùng găng tay hoặc dụng cụ bảo vệ, tránh làm vỡ hoặc gây rò rỉ.', 1, N'health_and_safety'),
    (@guide_hazardous, 2, N'Đóng gói riêng', N'Cho vào túi/hộp riêng, dán nhãn rác nguy hại nếu có thể.', 2, N'inventory'),
    (@guide_hazardous, 3, N'Không bỏ rác thường', N'Tuyệt đối không bỏ chung với rác sinh hoạt hoặc rác tái chế thông thường.', 1, N'block'),
    (@guide_hazardous, 4, N'Mang đến điểm tiếp nhận', N'Đưa đến điểm thu pin, rác điện tử, hóa chất hoặc điểm tiếp nhận rác nguy hại.', 2, N'place');
END
GO

IF @guide_rubber IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.waste_guide_steps WHERE guide_id = @guide_rubber)
BEGIN
    INSERT INTO dbo.waste_guide_steps (guide_id, step_order, title, body, points, icon_name) VALUES
    (@guide_rubber, 1, N'Không bỏ thùng thường', N'Lốp và cao su kỹ thuật không nên bỏ vào thùng rác sinh hoạt.', 1, N'block'),
    (@guide_rubber, 2, N'Làm sạch bùn/nước', N'Loại bỏ nước đọng, bùn đất hoặc dầu nhớt bám ngoài nếu có thể.', 1, N'cleaning_services'),
    (@guide_rubber, 3, N'Đưa về điểm thu hồi', N'Chuyển đến gara, điểm thu hồi lốp hoặc cơ sở tái chế cao su phù hợp.', 2, N'recycling');
END
GO

PRINT N'Waste guide seed completed.';
GO
