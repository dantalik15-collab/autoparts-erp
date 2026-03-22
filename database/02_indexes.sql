-- ============================================
-- AutoPartsERP — Индексы
-- 02_indexes.sql
-- ============================================

USE AutoPartsERP
GO

-- Фильтрация каталога по категории + покрывающий для списка товаров
CREATE NONCLUSTERED INDEX IX_Products_CategoryId
    ON Products (CategoryId)
    INCLUDE (Name, RetailPrice, WholesalePrice, MinStock)
GO

-- Фильтрация товаров по поставщику
CREATE NONCLUSTERED INDEX IX_Products_SupplierId
    ON Products (SupplierId)
GO

-- Список заказов клиента с фильтром по статусу и сортировкой по дате
CREATE NONCLUSTERED INDEX IX_Orders_Customer_Status_Date
    ON Orders (CustomerId, Status, CreatedAt DESC)
    INCLUDE (TotalAmount)
GO

-- Получение позиций конкретного заказа
CREATE NONCLUSTERED INDEX IX_OrderItems_OrderId
    ON OrderItems (OrderId)
    INCLUDE (ProductId, Quantity, UnitPrice)
GO

-- Аналитика движений товара за период
CREATE NONCLUSTERED INDEX IX_StockMovements_Product_Date
    ON StockMovements (ProductId, CreatedAt DESC)
    INCLUDE (WarehouseId, Quantity, MovementType)
GO

-- История изменений цен по товару
CREATE NONCLUSTERED INDEX IX_PriceAudit_Product_Date
    ON PriceAudit (ProductId, ChangedAt DESC)
    INCLUDE (PriceType, OldPrice, NewPrice)
GO

-- Поиск клиентов по типу (опт/розница)
CREATE NONCLUSTERED INDEX IX_Customers_Type
    ON Customers (CustomerType)
GO
