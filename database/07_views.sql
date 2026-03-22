-- ============================================
-- AutoPartsERP — Представления
-- 07_views.sql
-- ============================================

USE AutoPartsERP
GO

-- Полная карточка товара: категория, поставщик, суммарный остаток
CREATE OR ALTER VIEW vw_ProductCatalog
AS
SELECT
    p.ProductId,
    p.Name,
    p.SKU,
    cat.Name            AS CategoryName,
    parent.Name         AS ParentCategoryName,
    sup.Name            AS SupplierName,
    p.PurchasePrice,
    p.RetailPrice,
    p.WholesalePrice,
    p.MinStock,
    ISNULL(st.TotalQuantity, 0) AS TotalStock,
    CASE
        WHEN ISNULL(st.TotalQuantity, 0) = 0 THEN 'Нет в наличии'
        WHEN ISNULL(st.TotalQuantity, 0) <= p.MinStock THEN 'Мало'
        ELSE 'В наличии'
    END AS StockStatus
FROM Products p
INNER JOIN Categories cat   ON p.CategoryId = cat.CategoryId
LEFT JOIN Categories parent ON cat.ParentCategoryId = parent.CategoryId
INNER JOIN Suppliers sup    ON p.SupplierId = sup.SupplierId
LEFT JOIN (
    SELECT s.ProductId, SUM(s.Quantity) AS TotalQuantity
    FROM Stock s
    GROUP BY s.ProductId
) st ON p.ProductId = st.ProductId
GO

-- Заказы с данными клиента и склада — для списка заказов
CREATE OR ALTER VIEW vw_OrdersList
AS
SELECT
    o.OrderId,
    o.CustomerId,
    c.Name           AS CustomerName,
    c.CustomerType,
    o.WarehouseId,
    w.Name           AS WarehouseName,
    o.Status,
    o.TotalAmount,
    o.CreatedAt,
    itemStats.ItemCount,
    itemStats.TotalQuantity
FROM Orders o
INNER JOIN Customers c  ON o.CustomerId = c.CustomerId
INNER JOIN Warehouses w ON o.WarehouseId = w.WarehouseId
LEFT JOIN (
    SELECT
        oi.OrderId,
        COUNT(*)        AS ItemCount,
        SUM(oi.Quantity) AS TotalQuantity
    FROM OrderItems oi
    GROUP BY oi.OrderId
) itemStats ON o.OrderId = itemStats.OrderId
GO

-- Остатки по складам — развёрнутая информация
CREATE OR ALTER VIEW vw_StockDetails
AS
SELECT
    s.StockId,
    s.ProductId,
    p.Name          AS ProductName,
    p.SKU,
    cat.Name        AS CategoryName,
    s.WarehouseId,
    w.Name          AS WarehouseName,
    s.Quantity,
    p.MinStock,
    s.Quantity * p.PurchasePrice AS StockValue,
    CASE
        WHEN s.Quantity = 0 THEN 'Нет в наличии'
        WHEN s.Quantity <= p.MinStock THEN 'Мало'
        ELSE 'В наличии'
    END AS StockStatus
FROM Stock s
INNER JOIN Products p    ON s.ProductId = p.ProductId
INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
INNER JOIN Warehouses w  ON s.WarehouseId = w.WarehouseId
GO
