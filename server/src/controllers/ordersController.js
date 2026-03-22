// controllers/ordersController.js
import { pool, sql } from '../config/db.js'
import { success, fail } from '../utils/response.js'
import { isPositiveInt, isOneOf, normalizePagination, validateOrderItems } from '../utils/validators.js'

const VALID_STATUSES = ['New', 'Confirmed', 'Assembled', 'Shipped', 'Cancelled']

// GET /api/v1/orders?page=1&limit=20&status=New&customerId=1&dateFrom=...&dateTo=...
export const getOrders = async (req, res, next) => {
  try {
    const { page, limit } = normalizePagination(req.query.page, req.query.limit)
    const { status, customerId, dateFrom, dateTo } = req.query

    if (status && !isOneOf(status, VALID_STATUSES)) {
      return fail(res, `Некорректный статус. Допустимые: ${VALID_STATUSES.join(', ')}`)
    }

    const result = await pool.request()
      .input('page', sql.Int, page)
      .input('limit', sql.Int, limit)
      .input('status', sql.NVarChar(20), status || null)
      .input('customerId', sql.Int, customerId || null)
      .input('dateFrom', sql.DateTime, dateFrom || null)
      .input('dateTo', sql.DateTime, dateTo || null)
      .execute('usp_GetOrdersByFilter')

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

// GET /api/v1/orders/:id
export const getOrderById = async (req, res, next) => {
  try {
    const { id } = req.params

    if (!isPositiveInt(id)) {
      return fail(res, 'Некорректный ID заказа')
    }

    const result = await pool.request()
      .input('orderId', sql.Int, id)
      .execute('usp_GetOrderById')

    // Два результирующих набора: [0] — заголовок, [1] — позиции
    const header = result.recordsets[0]
    const items = result.recordsets[1]

    if (header.length === 0) {
      return fail(res, 'Заказ не найден', 404)
    }

    const order = header[0]
    order.items = items

    return success(res, order)
  } catch (err) {
    next(err)
  }
}

// POST /api/v1/orders { customerId, warehouseId, items: [{productId, quantity}] }
export const createOrder = async (req, res, next) => {
  try {
    const { customerId, warehouseId, items } = req.body

    if (!isPositiveInt(customerId)) {
      return fail(res, 'Некорректный customerId')
    }
    if (!isPositiveInt(warehouseId)) {
      return fail(res, 'Некорректный warehouseId')
    }

    const itemsError = validateOrderItems(items)
    if (itemsError) {
      return fail(res, itemsError)
    }

    const result = await pool.request()
      .input('customerId', sql.Int, customerId)
      .input('warehouseId', sql.Int, warehouseId)
      .input('items', sql.NVarChar(sql.MAX), JSON.stringify(items))
      .execute('usp_CreateOrder')

    return success(res, result.recordset[0], 201)
  } catch (err) {
    next(err)
  }
}

// PATCH /api/v1/orders/:id/status { status: "Confirmed" }
export const updateOrderStatus = async (req, res, next) => {
  try {
    const { id } = req.params
    const { status } = req.body

    if (!isPositiveInt(id)) {
      return fail(res, 'Некорректный ID заказа')
    }
    if (!status || !isOneOf(status, VALID_STATUSES)) {
      return fail(res, `Некорректный статус. Допустимые: ${VALID_STATUSES.join(', ')}`)
    }

    const result = await pool.request()
      .input('orderId', sql.Int, id)
      .input('newStatus', sql.NVarChar(20), status)
      .execute('usp_UpdateOrderStatus')

    return success(res, result.recordset[0])
  } catch (err) {
    next(err)
  }
}
