-- ============================================
-- AutoPartsERP — Схема базы данных
-- 01_schema.sql
-- Порядок создания: справочники → зависимые → связующие
-- ============================================

USE AutoPartsERP
GO

-- ============================================
-- Уровень 1 — Независимые справочники
-- ============================================

CREATE TABLE Categories
(
    CategoryId       INT            IDENTITY(1,1) PRIMARY KEY,
    Name             NVARCHAR(100)  NOT NULL,
    ParentCategoryId INT            NULL,
    CreatedAt        DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT FK_Categories_Parent
        FOREIGN KEY (ParentCategoryId) REFERENCES Categories (CategoryId)
)
GO

CREATE TABLE Suppliers
(
    SupplierId    INT            IDENTITY(1,1) PRIMARY KEY,
    Name          NVARCHAR(200)  NOT NULL,
    ContactPerson NVARCHAR(100)  NULL,
    Phone         NVARCHAR(20)   NULL,
    Email         NVARCHAR(100)  NULL,
    CreatedAt     DATETIME       NOT NULL DEFAULT GETDATE()
)
GO

CREATE TABLE Warehouses
(
    WarehouseId INT            IDENTITY(1,1) PRIMARY KEY,
    Name        NVARCHAR(100)  NOT NULL,
    Address     NVARCHAR(300)  NULL,
    CreatedAt   DATETIME       NOT NULL DEFAULT GETDATE()
)
GO

CREATE TABLE VehicleMakes
(
    MakeId    INT            IDENTITY(1,1) PRIMARY KEY,
    Name      NVARCHAR(100)  NOT NULL,
    CreatedAt DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT UQ_VehicleMakes_Name UNIQUE (Name)
)
GO

CREATE TABLE PriceGroups
(
    PriceGroupId    INT            IDENTITY(1,1) PRIMARY KEY,
    Name            NVARCHAR(100)  NOT NULL,
    DiscountPercent DECIMAL(5,2)   NOT NULL DEFAULT 0,
    CreatedAt       DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT CK_PriceGroups_Discount
        CHECK (DiscountPercent >= 0 AND DiscountPercent <= 100)
)
GO

-- ============================================
-- Уровень 2 — Зависят от справочников
-- ============================================

CREATE TABLE Products
(
    ProductId      INT            IDENTITY(1,1) PRIMARY KEY,
    Name           NVARCHAR(200)  NOT NULL,
    SKU            NVARCHAR(50)   NOT NULL,
    CategoryId     INT            NOT NULL,
    SupplierId     INT            NOT NULL,
    PurchasePrice  DECIMAL(10,2)  NOT NULL,
    RetailPrice    DECIMAL(10,2)  NOT NULL,
    WholesalePrice DECIMAL(10,2)  NOT NULL,
    MinStock       INT            NOT NULL DEFAULT 0,
    CreatedAt      DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT UQ_Products_SKU UNIQUE (SKU),

    CONSTRAINT FK_Products_Category
        FOREIGN KEY (CategoryId) REFERENCES Categories (CategoryId),

    CONSTRAINT FK_Products_Supplier
        FOREIGN KEY (SupplierId) REFERENCES Suppliers (SupplierId),

    CONSTRAINT CK_Products_PurchasePrice  CHECK (PurchasePrice >= 0),
    CONSTRAINT CK_Products_RetailPrice    CHECK (RetailPrice >= 0),
    CONSTRAINT CK_Products_WholesalePrice CHECK (WholesalePrice >= 0),
    CONSTRAINT CK_Products_MinStock       CHECK (MinStock >= 0)
)
GO

CREATE TABLE VehicleModels
(
    ModelId   INT            IDENTITY(1,1) PRIMARY KEY,
    MakeId    INT            NOT NULL,
    Name      NVARCHAR(100)  NOT NULL,
    CreatedAt DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT FK_VehicleModels_Make
        FOREIGN KEY (MakeId) REFERENCES VehicleMakes (MakeId),

    CONSTRAINT UQ_VehicleModels_MakeName UNIQUE (MakeId, Name)
)
GO

CREATE TABLE Customers
(
    CustomerId   INT            IDENTITY(1,1) PRIMARY KEY,
    Name         NVARCHAR(200)  NOT NULL,
    CustomerType NVARCHAR(20)   NOT NULL,
    PriceGroupId INT            NULL,
    Phone        NVARCHAR(20)   NULL,
    Email        NVARCHAR(100)  NULL,
    CreatedAt    DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT FK_Customers_PriceGroup
        FOREIGN KEY (PriceGroupId) REFERENCES PriceGroups (PriceGroupId),

    CONSTRAINT CK_Customers_Type
        CHECK (CustomerType IN ('retail', 'wholesale'))
)
GO

-- ============================================
-- Уровень 3 — Зависят от уровня 2
-- ============================================

CREATE TABLE Stock
(
    StockId     INT            IDENTITY(1,1) PRIMARY KEY,
    ProductId   INT            NOT NULL,
    WarehouseId INT            NOT NULL,
    Quantity    INT            NOT NULL DEFAULT 0,

    CONSTRAINT UQ_Stock_ProductWarehouse
        UNIQUE (ProductId, WarehouseId),

    CONSTRAINT FK_Stock_Product
        FOREIGN KEY (ProductId) REFERENCES Products (ProductId),

    CONSTRAINT FK_Stock_Warehouse
        FOREIGN KEY (WarehouseId) REFERENCES Warehouses (WarehouseId),

    CONSTRAINT CK_Stock_Quantity CHECK (Quantity >= 0)
)
GO

CREATE TABLE StockMovements
(
    MovementId   INT            IDENTITY(1,1) PRIMARY KEY,
    ProductId    INT            NOT NULL,
    WarehouseId  INT            NOT NULL,
    Quantity     INT            NOT NULL,
    MovementType NVARCHAR(20)   NOT NULL,
    CreatedAt    DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT FK_StockMovements_Product
        FOREIGN KEY (ProductId) REFERENCES Products (ProductId),

    CONSTRAINT FK_StockMovements_Warehouse
        FOREIGN KEY (WarehouseId) REFERENCES Warehouses (WarehouseId),

    CONSTRAINT CK_StockMovements_Type
        CHECK (MovementType IN ('incoming', 'outgoing', 'transfer'))
)
GO

CREATE TABLE VehicleYears
(
    YearId    INT      IDENTITY(1,1) PRIMARY KEY,
    ModelId   INT      NOT NULL,
    YearFrom  INT      NOT NULL,
    YearTo    INT      NOT NULL,

    CONSTRAINT FK_VehicleYears_Model
        FOREIGN KEY (ModelId) REFERENCES VehicleModels (ModelId),

    CONSTRAINT CK_VehicleYears_Range
        CHECK (YearTo >= YearFrom)
)
GO

CREATE TABLE ProductOemNumbers
(
    OemId      INT            IDENTITY(1,1) PRIMARY KEY,
    ProductId  INT            NOT NULL,
    OemNumber  NVARCHAR(50)   NOT NULL,
    IsOriginal BIT            NOT NULL DEFAULT 0,

    CONSTRAINT FK_ProductOemNumbers_Product
        FOREIGN KEY (ProductId) REFERENCES Products (ProductId)
)
GO

CREATE TABLE Orders
(
    OrderId     INT            IDENTITY(1,1) PRIMARY KEY,
    CustomerId  INT            NOT NULL,
    WarehouseId INT            NOT NULL,
    Status      NVARCHAR(20)   NOT NULL DEFAULT 'New',
    TotalAmount DECIMAL(12,2)  NOT NULL DEFAULT 0,
    CreatedAt   DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT FK_Orders_Customer
        FOREIGN KEY (CustomerId) REFERENCES Customers (CustomerId),

    CONSTRAINT FK_Orders_Warehouse
        FOREIGN KEY (WarehouseId) REFERENCES Warehouses (WarehouseId),

    CONSTRAINT CK_Orders_Status
        CHECK (Status IN ('New', 'Confirmed', 'Assembled', 'Shipped', 'Cancelled'))
)
GO

-- ============================================
-- Уровень 4 — Зависят от уровня 3
-- ============================================

CREATE TABLE OrderItems
(
    OrderItemId INT            IDENTITY(1,1) PRIMARY KEY,
    OrderId     INT            NOT NULL,
    ProductId   INT            NOT NULL,
    Quantity    INT            NOT NULL,
    UnitPrice   DECIMAL(10,2)  NOT NULL,
    LineTotal   AS (Quantity * UnitPrice) PERSISTED,

    CONSTRAINT FK_OrderItems_Order
        FOREIGN KEY (OrderId) REFERENCES Orders (OrderId),

    CONSTRAINT FK_OrderItems_Product
        FOREIGN KEY (ProductId) REFERENCES Products (ProductId),

    CONSTRAINT CK_OrderItems_Quantity CHECK (Quantity > 0),
    CONSTRAINT CK_OrderItems_UnitPrice CHECK (UnitPrice >= 0)
)
GO

CREATE TABLE ProductVehicles
(
    ProductId INT NOT NULL,
    YearId    INT NOT NULL,

    CONSTRAINT PK_ProductVehicles
        PRIMARY KEY (ProductId, YearId),

    CONSTRAINT FK_ProductVehicles_Product
        FOREIGN KEY (ProductId) REFERENCES Products (ProductId),

    CONSTRAINT FK_ProductVehicles_Year
        FOREIGN KEY (YearId) REFERENCES VehicleYears (YearId)
)
GO

CREATE TABLE PriceAudit
(
    AuditId    INT            IDENTITY(1,1) PRIMARY KEY,
    ProductId  INT            NOT NULL,
    PriceType  NVARCHAR(20)   NOT NULL,
    OldPrice   DECIMAL(10,2)  NOT NULL,
    NewPrice   DECIMAL(10,2)  NOT NULL,
    ChangedAt  DATETIME       NOT NULL DEFAULT GETDATE(),

    CONSTRAINT FK_PriceAudit_Product
        FOREIGN KEY (ProductId) REFERENCES Products (ProductId),

    CONSTRAINT CK_PriceAudit_PriceType
        CHECK (PriceType IN ('purchase', 'retail', 'wholesale'))
)
GO
