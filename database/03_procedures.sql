-- ============================================
-- AutoPartsERP — Хранимые процедуры
-- 03_procedures.sql
-- ============================================

USE AutoPartsERP
GO

-- ============================================
-- 1. Каталог товаров с пагинацией и фильтрами
-- Демонстрирует: OFFSET/FETCH, опциональные параметры,
-- подзапрос суммарного остатка
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetProducts
    @page        INT = 1,
    @limit       INT = 20,
    @categoryId  INT = NULL,
    @search      NVARCHAR(100) = NULL,
    @warehouseId INT = NULL
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @offset INT = (@page - 1) * @limit
    DECLARE @total  INT

    -- Общее количество для пагинации
    SELECT @total = COUNT(*)
    FROM Products p
    WHERE (@categoryId IS NULL OR p.CategoryId = @categoryId
           OR p.CategoryId IN (
               SELECT c.CategoryId FROM Categories c
               WHERE c.ParentCategoryId = @categoryId
           ))
      AND (@search IS NULL OR p.Name LIKE '%' + @search + '%'
           OR p.SKU LIKE '%' + @search + '%')
      AND (@warehouseId IS NULL OR EXISTS (
           SELECT 1 FROM Stock s
           WHERE s.ProductId = p.ProductId
             AND s.WarehouseId = @warehouseId
             AND s.Quantity > 0
      ))

    -- Основной запрос с данными
    SELECT
        p.ProductId,
        p.Name,
        p.SKU,
        p.CategoryId,
        cat.Name          AS CategoryName,
        p.SupplierId,
        sup.Name          AS SupplierName,
        p.PurchasePrice,
        p.RetailPrice,
        p.WholesalePrice,
        p.MinStock,
        ISNULL(st.TotalQuantity, 0) AS TotalStock,
        @total            AS TotalCount
    FROM Products p
    INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
    INNER JOIN Suppliers sup  ON p.SupplierId = sup.SupplierId
    LEFT JOIN (
        SELECT s.ProductId, SUM(s.Quantity) AS TotalQuantity
        FROM Stock s
        WHERE @warehouseId IS NULL OR s.WarehouseId = @warehouseId
        GROUP BY s.ProductId
    ) st ON p.ProductId = st.ProductId
    WHERE (@categoryId IS NULL OR p.CategoryId = @categoryId
           OR p.CategoryId IN (
               SELECT c.CategoryId FROM Categories c
               WHERE c.ParentCategoryId = @categoryId
           ))
      AND (@search IS NULL OR p.Name LIKE '%' + @search + '%'
           OR p.SKU LIKE '%' + @search + '%')
      AND (@warehouseId IS NULL OR ISNULL(st.TotalQuantity, 0) > 0)
    ORDER BY p.Name
    OFFSET @offset ROWS FETCH NEXT @limit ROWS ONLY
END
GO

-- ============================================
-- 2. Подбор запчастей по автомобилю
-- Демонстрирует: JOIN через 4 таблицы, параметрическая фильтрация
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetProductsByVehicle
    @makeId  INT = NULL,
    @modelId INT = NULL,
    @year    INT = NULL
AS
BEGIN
    SET NOCOUNT ON

    SELECT
        p.ProductId,
        p.Name,
        p.SKU,
        cat.Name            AS CategoryName,
        p.RetailPrice,
        p.WholesalePrice,
        ISNULL(st.TotalQuantity, 0) AS TotalStock,
        vm.Name             AS MakeName,
        vmod.Name           AS ModelName,
        vy.YearFrom,
        vy.YearTo
    FROM Products p
    INNER JOIN ProductVehicles pv  ON p.ProductId = pv.ProductId
    INNER JOIN VehicleYears vy     ON pv.YearId = vy.YearId
    INNER JOIN VehicleModels vmod  ON vy.ModelId = vmod.ModelId
    INNER JOIN VehicleMakes vm     ON vmod.MakeId = vm.MakeId
    INNER JOIN Categories cat      ON p.CategoryId = cat.CategoryId
    LEFT JOIN (
        SELECT s.ProductId, SUM(s.Quantity) AS TotalQuantity
        FROM Stock s
        GROUP BY s.ProductId
    ) st ON p.ProductId = st.ProductId
    WHERE (@makeId IS NULL  OR vm.MakeId = @makeId)
      AND (@modelId IS NULL OR vmod.ModelId = @modelId)
      AND (@year IS NULL    OR (@year >= vy.YearFrom AND @year <= vy.YearTo))
    ORDER BY cat.Name, p.Name
END
GO

-- ============================================
-- 3. Приход товара на склад
-- Демонстрирует: транзакция, MERGE-паттерн (UPSERT), запись движения
-- ============================================
CREATE OR ALTER PROCEDURE usp_ReceiveStock
    @productId   INT,
    @warehouseId INT,
    @quantity    INT
AS
BEGIN
    SET NOCOUNT ON
    SET XACT_ABORT ON

    IF @quantity <= 0
        THROW 50001, 'Количество должно быть больше нуля', 1

    IF NOT EXISTS (SELECT 1 FROM Products WHERE ProductId = @productId)
        THROW 50002, 'Товар не найден', 1

    IF NOT EXISTS (SELECT 1 FROM Warehouses WHERE WarehouseId = @warehouseId)
        THROW 50003, 'Склад не найден', 1

    BEGIN TRY
        BEGIN TRANSACTION

        MERGE Stock AS target
        USING (SELECT @productId AS ProductId, @warehouseId AS WarehouseId) AS source
        ON target.ProductId = source.ProductId
           AND target.WarehouseId = source.WarehouseId
        WHEN MATCHED THEN
            UPDATE SET Quantity = target.Quantity + @quantity
        WHEN NOT MATCHED THEN
            INSERT (ProductId, WarehouseId, Quantity)
            VALUES (@productId, @warehouseId, @quantity);

        INSERT INTO StockMovements (ProductId, WarehouseId, Quantity, MovementType)
        VALUES (@productId, @warehouseId, @quantity, 'incoming')

        COMMIT TRANSACTION

        SELECT s.Quantity AS NewQuantity
        FROM Stock s
        WHERE s.ProductId = @productId
          AND s.WarehouseId = @warehouseId

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

-- ============================================
-- 4. Перемещение товара между складами
-- Демонстрирует: транзакция с двойной проверкой, блокировка строк
-- ============================================
CREATE OR ALTER PROCEDURE usp_TransferStock
    @productId       INT,
    @fromWarehouseId INT,
    @toWarehouseId   INT,
    @quantity        INT
AS
BEGIN
    SET NOCOUNT ON
    SET XACT_ABORT ON

    IF @quantity <= 0
        THROW 50001, 'Количество должно быть больше нуля', 1

    IF @fromWarehouseId = @toWarehouseId
        THROW 50004, 'Склад-источник и склад-назначение совпадают', 1

    BEGIN TRY
        BEGIN TRANSACTION

        DECLARE @currentQuantity INT

        SELECT @currentQuantity = s.Quantity
        FROM Stock s WITH (UPDLOCK)
        WHERE s.ProductId = @productId
          AND s.WarehouseId = @fromWarehouseId

        IF @currentQuantity IS NULL
            THROW 50005, 'Товар отсутствует на складе-источнике', 1

        IF @currentQuantity < @quantity
            THROW 50006, 'Недостаточно остатка для перемещения', 1

        UPDATE Stock
        SET Quantity = Quantity - @quantity
        WHERE ProductId = @productId
          AND WarehouseId = @fromWarehouseId

        MERGE Stock AS target
        USING (SELECT @productId AS ProductId, @toWarehouseId AS WarehouseId) AS source
        ON target.ProductId = source.ProductId
           AND target.WarehouseId = source.WarehouseId
        WHEN MATCHED THEN
            UPDATE SET Quantity = target.Quantity + @quantity
        WHEN NOT MATCHED THEN
            INSERT (ProductId, WarehouseId, Quantity)
            VALUES (@productId, @toWarehouseId, @quantity);

        INSERT INTO StockMovements (ProductId, WarehouseId, Quantity, MovementType)
        VALUES
            (@productId, @fromWarehouseId, @quantity, 'transfer'),
            (@productId, @toWarehouseId, @quantity, 'transfer')

        COMMIT TRANSACTION

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

-- ============================================
-- 5. Создание заказа
-- Демонстрирует: сложная транзакция, JSON-парсинг,
-- проверка остатков + расчёт цен + списание — атомарно
-- ============================================
CREATE OR ALTER PROCEDURE usp_CreateOrder
    @customerId  INT,
    @warehouseId INT,
    @items       NVARCHAR(MAX)  -- JSON: [{"productId":1,"quantity":2}, ...]
AS
BEGIN
    SET NOCOUNT ON
    SET XACT_ABORT ON

    IF NOT EXISTS (SELECT 1 FROM Customers WHERE CustomerId = @customerId)
        THROW 50010, 'Клиент не найден', 1

    IF NOT EXISTS (SELECT 1 FROM Warehouses WHERE WarehouseId = @warehouseId)
        THROW 50011, 'Склад не найден', 1

    IF @items IS NULL OR ISJSON(@items) = 0
        THROW 50012, 'Некорректный формат позиций заказа', 1

    BEGIN TRY
        BEGIN TRANSACTION

        DECLARE @orderItems TABLE
        (
            ProductId INT,
            Quantity  INT
        )

        INSERT INTO @orderItems (ProductId, Quantity)
        SELECT
            JSON_VALUE(j.value, '$.productId'),
            JSON_VALUE(j.value, '$.quantity')
        FROM OPENJSON(@items) j

        IF NOT EXISTS (SELECT 1 FROM @orderItems)
            THROW 50013, 'Заказ должен содержать хотя бы одну позицию', 1

        IF EXISTS (
            SELECT 1 FROM @orderItems oi
            WHERE NOT EXISTS (SELECT 1 FROM Products p WHERE p.ProductId = oi.ProductId)
        )
            THROW 50014, 'Один или несколько товаров не найдены', 1

        -- Проверяем остатки с блокировкой
        IF EXISTS (
            SELECT 1
            FROM @orderItems oi
            LEFT JOIN Stock s WITH (UPDLOCK)
                ON s.ProductId = oi.ProductId AND s.WarehouseId = @warehouseId
            WHERE ISNULL(s.Quantity, 0) < oi.Quantity
        )
            THROW 50015, 'Недостаточно остатка на складе для одной или нескольких позиций', 1

        DECLARE @orderId INT

        INSERT INTO Orders (CustomerId, WarehouseId, Status)
        VALUES (@customerId, @warehouseId, 'New')

        SET @orderId = SCOPE_IDENTITY()

        -- Позиции с расчётом цены через UDF
        INSERT INTO OrderItems (OrderId, ProductId, Quantity, UnitPrice)
        SELECT
            @orderId,
            oi.ProductId,
            oi.Quantity,
            dbo.ufn_GetEffectivePrice(oi.ProductId, @customerId)
        FROM @orderItems oi

        UPDATE Orders
        SET TotalAmount = (
            SELECT SUM(oit.LineTotal)
            FROM OrderItems oit
            WHERE oit.OrderId = @orderId
        )
        WHERE OrderId = @orderId

        -- Списываем остатки
        UPDATE s
        SET s.Quantity = s.Quantity - oi.Quantity
        FROM Stock s
        INNER JOIN @orderItems oi ON s.ProductId = oi.ProductId
        WHERE s.WarehouseId = @warehouseId

        INSERT INTO StockMovements (ProductId, WarehouseId, Quantity, MovementType)
        SELECT oi.ProductId, @warehouseId, oi.Quantity, 'outgoing'
        FROM @orderItems oi

        COMMIT TRANSACTION

        SELECT
            o.OrderId,
            o.CustomerId,
            c.Name        AS CustomerName,
            o.Status,
            o.TotalAmount,
            o.CreatedAt
        FROM Orders o
        INNER JOIN Customers c ON o.CustomerId = c.CustomerId
        WHERE o.OrderId = @orderId

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

-- ============================================
-- 6. Смена статуса заказа (конечный автомат)
-- Демонстрирует: валидация допустимых переходов в T-SQL
-- New → Confirmed → Assembled → Shipped
-- New → Cancelled, Confirmed → Cancelled
-- ============================================
CREATE OR ALTER PROCEDURE usp_UpdateOrderStatus
    @orderId   INT,
    @newStatus NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON
    SET XACT_ABORT ON

    DECLARE @currentStatus NVARCHAR(20)

    SELECT @currentStatus = o.Status
    FROM Orders o
    WHERE o.OrderId = @orderId

    IF @currentStatus IS NULL
        THROW 50020, 'Заказ не найден', 1

    -- Таблица допустимых переходов
    DECLARE @transitions TABLE (FromStatus NVARCHAR(20), ToStatus NVARCHAR(20))
    INSERT INTO @transitions VALUES
        ('New',       'Confirmed'),
        ('New',       'Cancelled'),
        ('Confirmed', 'Assembled'),
        ('Confirmed', 'Cancelled'),
        ('Assembled', 'Shipped')

    IF NOT EXISTS (
        SELECT 1 FROM @transitions
        WHERE FromStatus = @currentStatus AND ToStatus = @newStatus
    )
    BEGIN
        DECLARE @msg NVARCHAR(200) = CONCAT(
            N'Недопустимый переход статуса: ', @currentStatus, N' → ', @newStatus
        )
        ;THROW 50021, @msg, 1
    END

    BEGIN TRY
        BEGIN TRANSACTION

        UPDATE Orders
        SET Status = @newStatus
        WHERE OrderId = @orderId

        COMMIT TRANSACTION

        SELECT o.OrderId, o.Status, o.TotalAmount, o.CreatedAt
        FROM Orders o
        WHERE o.OrderId = @orderId

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

-- ============================================
-- 7. Получение заказа со всеми позициями
-- Демонстрирует: multi-table JOIN, два результирующих набора
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetOrderById
    @orderId INT
AS
BEGIN
    SET NOCOUNT ON

    SELECT
        o.OrderId,
        o.CustomerId,
        c.Name          AS CustomerName,
        c.CustomerType,
        o.WarehouseId,
        w.Name          AS WarehouseName,
        o.Status,
        o.TotalAmount,
        o.CreatedAt
    FROM Orders o
    INNER JOIN Customers c  ON o.CustomerId = c.CustomerId
    INNER JOIN Warehouses w ON o.WarehouseId = w.WarehouseId
    WHERE o.OrderId = @orderId

    SELECT
        oi.OrderItemId,
        oi.ProductId,
        p.Name          AS ProductName,
        p.SKU,
        oi.Quantity,
        oi.UnitPrice,
        oi.LineTotal
    FROM OrderItems oi
    INNER JOIN Products p ON oi.ProductId = p.ProductId
    WHERE oi.OrderId = @orderId
    ORDER BY oi.OrderItemId
END
GO

-- ============================================
-- ЧАСТЬ 2 — Фильтры заказов и аналитика
-- ============================================

-- ============================================
-- 8. Список заказов с фильтрами
-- Демонстрирует: динамическая фильтрация, пагинация
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetOrdersByFilter
    @page       INT = 1,
    @limit      INT = 20,
    @status     NVARCHAR(20) = NULL,
    @customerId INT = NULL,
    @dateFrom   DATETIME = NULL,
    @dateTo     DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @offset INT = (@page - 1) * @limit
    DECLARE @total  INT

    SELECT @total = COUNT(*)
    FROM Orders o
    WHERE (@status IS NULL     OR o.Status = @status)
      AND (@customerId IS NULL OR o.CustomerId = @customerId)
      AND (@dateFrom IS NULL   OR o.CreatedAt >= @dateFrom)
      AND (@dateTo IS NULL     OR o.CreatedAt <= @dateTo)

    SELECT
        o.OrderId,
        o.CustomerId,
        c.Name          AS CustomerName,
        c.CustomerType,
        o.Status,
        o.TotalAmount,
        o.CreatedAt,
        @total          AS TotalCount
    FROM Orders o
    INNER JOIN Customers c ON o.CustomerId = c.CustomerId
    WHERE (@status IS NULL     OR o.Status = @status)
      AND (@customerId IS NULL OR o.CustomerId = @customerId)
      AND (@dateFrom IS NULL   OR o.CreatedAt >= @dateFrom)
      AND (@dateTo IS NULL     OR o.CreatedAt <= @dateTo)
    ORDER BY o.CreatedAt DESC
    OFFSET @offset ROWS FETCH NEXT @limit ROWS ONLY
END
GO

-- ============================================
-- 9. Продажи за период с группировкой по дням
-- Демонстрирует: CTE, CAST для группировки по дате, агрегации
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetSalesReport
    @dateFrom DATETIME = NULL,
    @dateTo   DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON

    -- По умолчанию — последние 30 дней
    SET @dateFrom = ISNULL(@dateFrom, DATEADD(DAY, -30, GETDATE()))
    SET @dateTo   = ISNULL(@dateTo, GETDATE())

    ;WITH DailySales AS
    (
        SELECT
            CAST(o.CreatedAt AS DATE) AS SaleDate,
            COUNT(DISTINCT o.OrderId) AS OrderCount,
            SUM(oi.LineTotal)         AS Revenue
        FROM Orders o
        INNER JOIN OrderItems oi ON o.OrderId = oi.OrderId
        WHERE o.Status <> 'Cancelled'
          AND o.CreatedAt >= @dateFrom
          AND o.CreatedAt <= @dateTo
        GROUP BY CAST(o.CreatedAt AS DATE)
    )
    SELECT
        SaleDate,
        OrderCount,
        Revenue,
        SUM(Revenue) OVER (ORDER BY SaleDate) AS CumulativeRevenue
    FROM DailySales
    ORDER BY SaleDate
END
GO

-- ============================================
-- 10. Топ товаров по сумме продаж
-- Демонстрирует: ROW_NUMBER(), TOP, агрегация
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetTopProducts
    @top      INT = 10,
    @dateFrom DATETIME = NULL,
    @dateTo   DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON

    SET @dateFrom = ISNULL(@dateFrom, DATEADD(DAY, -30, GETDATE()))
    SET @dateTo   = ISNULL(@dateTo, GETDATE())

    SELECT TOP (@top)
        p.ProductId,
        p.Name,
        p.SKU,
        cat.Name             AS CategoryName,
        SUM(oi.Quantity)     AS TotalQuantity,
        SUM(oi.LineTotal)    AS TotalRevenue,
        COUNT(DISTINCT o.OrderId) AS OrderCount
    FROM OrderItems oi
    INNER JOIN Orders o    ON oi.OrderId = o.OrderId
    INNER JOIN Products p  ON oi.ProductId = p.ProductId
    INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
    WHERE o.Status <> 'Cancelled'
      AND o.CreatedAt >= @dateFrom
      AND o.CreatedAt <= @dateTo
    GROUP BY p.ProductId, p.Name, p.SKU, cat.Name
    ORDER BY TotalRevenue DESC
END
GO

-- ============================================
-- 11. Остатки в разрезе категорий
-- Демонстрирует: GROUP BY с JOIN, агрегация по иерархии
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetStockByCategory
AS
BEGIN
    SET NOCOUNT ON

    SELECT
        -- Если есть родительская категория — группируем по ней
        ISNULL(parent.CategoryId, cat.CategoryId) AS CategoryId,
        ISNULL(parent.Name, cat.Name)             AS CategoryName,
        COUNT(DISTINCT p.ProductId)               AS ProductCount,
        SUM(s.Quantity)                           AS TotalQuantity,
        SUM(s.Quantity * p.PurchasePrice)         AS StockValue
    FROM Products p
    INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
    LEFT JOIN Categories parent ON cat.ParentCategoryId = parent.CategoryId
    LEFT JOIN Stock s ON p.ProductId = s.ProductId
    GROUP BY
        ISNULL(parent.CategoryId, cat.CategoryId),
        ISNULL(parent.Name, cat.Name)
    ORDER BY StockValue DESC
END
GO

-- ============================================
-- 12. ABC-анализ товаров по выручке
-- Демонстрирует: оконные функции SUM() OVER, процентные пороги
-- A = 80% выручки, B = следующие 15%, C = оставшиеся 5%
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetAbcAnalysis
    @dateFrom DATETIME = NULL,
    @dateTo   DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON

    SET @dateFrom = ISNULL(@dateFrom, DATEADD(DAY, -90, GETDATE()))
    SET @dateTo   = ISNULL(@dateTo, GETDATE())

    ;WITH ProductRevenue AS
    (
        SELECT
            p.ProductId,
            p.Name,
            p.SKU,
            cat.Name             AS CategoryName,
            SUM(oi.LineTotal)    AS Revenue
        FROM OrderItems oi
        INNER JOIN Orders o   ON oi.OrderId = o.OrderId
        INNER JOIN Products p ON oi.ProductId = p.ProductId
        INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
        WHERE o.Status <> 'Cancelled'
          AND o.CreatedAt >= @dateFrom
          AND o.CreatedAt <= @dateTo
        GROUP BY p.ProductId, p.Name, p.SKU, cat.Name
    ),
    RankedProducts AS
    (
        SELECT
            ProductId,
            Name,
            SKU,
            CategoryName,
            Revenue,
            SUM(Revenue) OVER (ORDER BY Revenue DESC) AS CumulativeRevenue,
            SUM(Revenue) OVER ()                      AS TotalRevenue
        FROM ProductRevenue
    )
    SELECT
        ProductId,
        Name,
        SKU,
        CategoryName,
        Revenue,
        ROUND(CumulativeRevenue * 100.0 / TotalRevenue, 2) AS CumulativePercent,
        CASE
            WHEN CumulativeRevenue * 100.0 / TotalRevenue <= 80 THEN 'A'
            WHEN CumulativeRevenue * 100.0 / TotalRevenue <= 95 THEN 'B'
            ELSE 'C'
        END AS AbcCategory
    FROM RankedProducts
    ORDER BY Revenue DESC
END
GO

-- ============================================
-- 13. Неликвиды — товары без продаж за N дней
-- Демонстрирует: LEFT JOIN + IS NULL, DATEDIFF
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetSlowMovingProducts
    @days INT = 30
AS
BEGIN
    SET NOCOUNT ON

    SELECT
        p.ProductId,
        p.Name,
        p.SKU,
        cat.Name                     AS CategoryName,
        ISNULL(st.TotalQuantity, 0)  AS TotalStock,
        ISNULL(st.TotalQuantity, 0) * p.PurchasePrice AS StockValue,
        lastSale.LastSaleDate
    FROM Products p
    INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
    LEFT JOIN (
        SELECT s.ProductId, SUM(s.Quantity) AS TotalQuantity
        FROM Stock s
        GROUP BY s.ProductId
    ) st ON p.ProductId = st.ProductId
    LEFT JOIN (
        SELECT
            oi.ProductId,
            MAX(o.CreatedAt) AS LastSaleDate
        FROM OrderItems oi
        INNER JOIN Orders o ON oi.OrderId = o.OrderId
        WHERE o.Status <> 'Cancelled'
        GROUP BY oi.ProductId
    ) lastSale ON p.ProductId = lastSale.ProductId
    WHERE ISNULL(st.TotalQuantity, 0) > 0
      AND (lastSale.LastSaleDate IS NULL
           OR DATEDIFF(DAY, lastSale.LastSaleDate, GETDATE()) > @days)
    ORDER BY StockValue DESC
END
GO

-- ============================================
-- 14. Оборачиваемость товаров
-- Демонстрирует: CTE, расчёт коэффициента оборачиваемости
-- Оборачиваемость = Продано за период / Текущий остаток
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetTurnoverReport
    @dateFrom DATETIME = NULL,
    @dateTo   DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON

    SET @dateFrom = ISNULL(@dateFrom, DATEADD(DAY, -90, GETDATE()))
    SET @dateTo   = ISNULL(@dateTo, GETDATE())

    DECLARE @periodDays INT = DATEDIFF(DAY, @dateFrom, @dateTo)

    ;WITH SoldQuantities AS
    (
        SELECT
            oi.ProductId,
            SUM(oi.Quantity) AS TotalSold
        FROM OrderItems oi
        INNER JOIN Orders o ON oi.OrderId = o.OrderId
        WHERE o.Status <> 'Cancelled'
          AND o.CreatedAt >= @dateFrom
          AND o.CreatedAt <= @dateTo
        GROUP BY oi.ProductId
    )
    SELECT
        p.ProductId,
        p.Name,
        p.SKU,
        cat.Name                    AS CategoryName,
        ISNULL(sq.TotalSold, 0)    AS TotalSold,
        ISNULL(st.TotalQuantity, 0) AS CurrentStock,
        CASE
            WHEN ISNULL(st.TotalQuantity, 0) = 0 THEN 0
            ELSE ROUND(
                CAST(ISNULL(sq.TotalSold, 0) AS DECIMAL(10,2))
                / st.TotalQuantity, 2
            )
        END AS TurnoverRatio,
        -- На сколько дней хватит остатка при текущем темпе продаж
        CASE
            WHEN ISNULL(sq.TotalSold, 0) = 0 THEN 999
            ELSE ROUND(
                CAST(ISNULL(st.TotalQuantity, 0) AS DECIMAL(10,2))
                / (CAST(sq.TotalSold AS DECIMAL(10,2)) / @periodDays), 0
            )
        END AS DaysOfStock
    FROM Products p
    INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
    LEFT JOIN SoldQuantities sq ON p.ProductId = sq.ProductId
    LEFT JOIN (
        SELECT s.ProductId, SUM(s.Quantity) AS TotalQuantity
        FROM Stock s
        GROUP BY s.ProductId
    ) st ON p.ProductId = st.ProductId
    WHERE ISNULL(st.TotalQuantity, 0) > 0 OR ISNULL(sq.TotalSold, 0) > 0
    ORDER BY TurnoverRatio DESC
END
GO

-- ============================================
-- 15. История изменений цен по товару
-- Демонстрирует: простой запрос с фильтрацией
-- ============================================
CREATE OR ALTER PROCEDURE usp_GetPriceHistory
    @productId INT,
    @dateFrom  DATETIME = NULL,
    @dateTo    DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON

    SELECT
        pa.AuditId,
        pa.ProductId,
        p.Name         AS ProductName,
        pa.PriceType,
        pa.OldPrice,
        pa.NewPrice,
        pa.NewPrice - pa.OldPrice AS PriceDiff,
        pa.ChangedAt
    FROM PriceAudit pa
    INNER JOIN Products p ON pa.ProductId = p.ProductId
    WHERE pa.ProductId = @productId
      AND (@dateFrom IS NULL OR pa.ChangedAt >= @dateFrom)
      AND (@dateTo IS NULL   OR pa.ChangedAt <= @dateTo)
    ORDER BY pa.ChangedAt DESC
END
GO
