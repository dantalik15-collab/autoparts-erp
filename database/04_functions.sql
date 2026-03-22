-- ============================================
-- AutoPartsERP — Пользовательские функции
-- 04_functions.sql
-- ============================================

USE AutoPartsERP
GO

-- Возвращает итоговую цену товара для конкретного клиента.
-- Логика: берём розничную или оптовую цену по типу клиента,
-- затем применяем скидку ценовой группы (если есть).
CREATE OR ALTER FUNCTION ufn_GetEffectivePrice
(
    @productId  INT,
    @customerId INT
)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @basePrice      DECIMAL(10,2)
    DECLARE @discountPercent DECIMAL(5,2)

    SELECT
        @basePrice = CASE
            WHEN c.CustomerType = 'wholesale' THEN p.WholesalePrice
            ELSE p.RetailPrice
        END,
        @discountPercent = ISNULL(pg.DiscountPercent, 0)
    FROM Products p
    CROSS JOIN Customers c
    LEFT JOIN PriceGroups pg ON c.PriceGroupId = pg.PriceGroupId
    WHERE p.ProductId = @productId
      AND c.CustomerId = @customerId

    RETURN ROUND(@basePrice * (1 - @discountPercent / 100), 2)
END
GO

-- Возвращает доступный остаток товара.
-- @warehouseId = NULL — суммарный остаток по всем складам.
CREATE OR ALTER FUNCTION ufn_GetProductAvailability
(
    @productId   INT,
    @warehouseId INT = NULL
)
RETURNS INT
AS
BEGIN
    DECLARE @quantity INT

    SELECT @quantity = SUM(s.Quantity)
    FROM Stock s
    WHERE s.ProductId = @productId
      AND (@warehouseId IS NULL OR s.WarehouseId = @warehouseId)

    RETURN ISNULL(@quantity, 0)
END
GO

-- Возвращает список совместимых автомобилей для товара.
CREATE OR ALTER FUNCTION ufn_GetVehicleCompatibility
(
    @productId INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT
        vm.MakeId,
        vm.Name     AS MakeName,
        vmod.ModelId,
        vmod.Name   AS ModelName,
        vy.YearFrom,
        vy.YearTo
    FROM ProductVehicles pv
    INNER JOIN VehicleYears vy   ON pv.YearId = vy.YearId
    INNER JOIN VehicleModels vmod ON vy.ModelId = vmod.ModelId
    INNER JOIN VehicleMakes vm   ON vmod.MakeId = vm.MakeId
    WHERE pv.ProductId = @productId
)
GO
