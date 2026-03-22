-- ============================================
-- AutoPartsERP — Триггеры
-- 05_triggers.sql
-- ============================================

USE AutoPartsERP
GO

-- Логирует изменения цен в PriceAudit при UPDATE на Products.
-- Обрабатывает multi-row UPDATE через JOIN inserted/deleted.
CREATE OR ALTER TRIGGER trg_PriceAudit
ON Products
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON

    -- Три отдельных INSERT — по одному на каждый тип цены.
    -- Записываем только если цена реально изменилась.

    INSERT INTO PriceAudit (ProductId, PriceType, OldPrice, NewPrice)
    SELECT i.ProductId, 'purchase', d.PurchasePrice, i.PurchasePrice
    FROM inserted i
    INNER JOIN deleted d ON i.ProductId = d.ProductId
    WHERE i.PurchasePrice <> d.PurchasePrice

    INSERT INTO PriceAudit (ProductId, PriceType, OldPrice, NewPrice)
    SELECT i.ProductId, 'retail', d.RetailPrice, i.RetailPrice
    FROM inserted i
    INNER JOIN deleted d ON i.ProductId = d.ProductId
    WHERE i.RetailPrice <> d.RetailPrice

    INSERT INTO PriceAudit (ProductId, PriceType, OldPrice, NewPrice)
    SELECT i.ProductId, 'wholesale', d.WholesalePrice, i.WholesalePrice
    FROM inserted i
    INNER JOIN deleted d ON i.ProductId = d.ProductId
    WHERE i.WholesalePrice <> d.WholesalePrice
END
GO
