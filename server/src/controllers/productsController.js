// controllers/productsController.js
import { pool, sql } from '../config/db.js'
import { success, fail } from '../utils/response.js'
import { isPositiveInt, normalizePagination } from '../utils/validators.js'

// GET /api/v1/products?page=1&limit=20&categoryId=1&search=колодки&warehouseId=1
export const getProducts = async (req, res, next) => {
  try {
    const { page, limit } = normalizePagination(req.query.page, req.query.limit)
    const { categoryId, search, warehouseId } = req.query

    const result = await pool.request()
      .input('page', sql.Int, page)
      .input('limit', sql.Int, limit)
      .input('categoryId', sql.Int, categoryId || null)
      .input('search', sql.NVarChar(100), search || null)
      .input('warehouseId', sql.Int, warehouseId || null)
      .execute('usp_GetProducts')

    const rows = result.recordset
    const total = rows.length > 0 ? rows[0].TotalCount : 0

    return success(res, rows, 200, {
      total,
      page,
      limit,
      pages: Math.ceil(total / limit)
    })
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/products/by-vehicle?makeId=1&modelId=1&year=2020
export const getProductsByVehicle = async (req, res, next) => {
  try {
    const { makeId, modelId, year } = req.query

    const result = await pool.request()
      .input('makeId', sql.Int, makeId || null)
      .input('modelId', sql.Int, modelId || null)
      .input('year', sql.Int, year || null)
      .execute('usp_GetProductsByVehicle')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/products/:id
export const getProductById = async (req, res, next) => {
  try {
    const { id } = req.params

    if (!isPositiveInt(id)) {
      return fail(res, 'Некорректный ID товара')
    }

    // Основная информация о товаре
    const productResult = await pool.request()
      .input('page', sql.Int, 1)
      .input('limit', sql.Int, 1)
      .input('categoryId', sql.Int, null)
      .input('search', sql.NVarChar(100), null)
      .input('warehouseId', sql.Int, null)
      .execute('usp_GetProducts')

    // Ищем нужный товар через отдельный запрос с полными данными
    const detailResult = await pool.request()
      .input('id', sql.Int, id)
      .query(`
        SELECT p.ProductId, p.Name, p.SKU, p.CategoryId, cat.Name AS CategoryName,
               p.SupplierId, sup.Name AS SupplierName,
               p.PurchasePrice, p.RetailPrice, p.WholesalePrice, p.MinStock,
               ISNULL(st.TotalQuantity, 0) AS TotalStock
        FROM Products p
        INNER JOIN Categories cat ON p.CategoryId = cat.CategoryId
        INNER JOIN Suppliers sup ON p.SupplierId = sup.SupplierId
        LEFT JOIN (
          SELECT ProductId, SUM(Quantity) AS TotalQuantity
          FROM Stock GROUP BY ProductId
        ) st ON p.ProductId = st.ProductId
        WHERE p.ProductId = @id
      `)

    if (detailResult.recordset.length === 0) {
      return fail(res, 'Товар не найден', 404)
    }

    // Совместимые автомобили
    const compatResult = await pool.request()
      .input('productId', sql.Int, id)
      .query('SELECT * FROM dbo.ufn_GetVehicleCompatibility(@productId)')

    // OEM-номера
    const oemResult = await pool.request()
      .input('productId', sql.Int, id)
      .query(`
        SELECT OemId, OemNumber, IsOriginal
        FROM ProductOemNumbers
        WHERE ProductId = @productId
      `)

    const product = detailResult.recordset[0]
    product.vehicles = compatResult.recordset
    product.oemNumbers = oemResult.recordset

    return success(res, product)
  } catch (err) {
    next(err)
  }
}
