// controllers/customersController.js
import { pool, sql } from '../config/db.js'
import { success, fail } from '../utils/response.js'
import { isPositiveInt } from '../utils/validators.js'

// GET /api/v1/customers?type=wholesale
export const getCustomers = async (req, res, next) => {
  try {
    const { type } = req.query

    const result = await pool.request()
      .input('type', sql.NVarChar(20), type || null)
      .query(`
        SELECT c.CustomerId, c.Name, c.CustomerType, c.Phone, c.Email,
               pg.Name AS PriceGroupName, pg.DiscountPercent
        FROM Customers c
        LEFT JOIN PriceGroups pg ON c.PriceGroupId = pg.PriceGroupId
        WHERE @type IS NULL OR c.CustomerType = @type
        ORDER BY c.Name
      `)

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/customers/:id
export const getCustomerById = async (req, res, next) => {
  try {
    const { id } = req.params

    if (!isPositiveInt(id)) return fail(res, 'Некорректный ID клиента')

    // Данные клиента
    const customerResult = await pool.request()
      .input('id', sql.Int, id)
      .query(`
        SELECT c.CustomerId, c.Name, c.CustomerType, c.Phone, c.Email,
               pg.Name AS PriceGroupName, pg.DiscountPercent
        FROM Customers c
        LEFT JOIN PriceGroups pg ON c.PriceGroupId = pg.PriceGroupId
        WHERE c.CustomerId = @id
      `)

    if (customerResult.recordset.length === 0) {
      return fail(res, 'Клиент не найден', 404)
    }

    // Последние заказы клиента
    const ordersResult = await pool.request()
      .input('customerId', sql.Int, id)
      .query(`
        SELECT TOP 10 OrderId, Status, TotalAmount, CreatedAt
        FROM Orders
        WHERE CustomerId = @customerId
        ORDER BY CreatedAt DESC
      `)

    const customer = customerResult.recordset[0]
    customer.recentOrders = ordersResult.recordset

    return success(res, customer)
  } catch (err) {
    next(err)
  }
}
