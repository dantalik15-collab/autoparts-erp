// controllers/stockController.js
import { pool, sql } from '../config/db.js'
import { success, fail } from '../utils/response.js'
import { isPositiveInt } from '../utils/validators.js'

// POST /api/v1/stock/receive { productId, warehouseId, quantity }
export const receiveStock = async (req, res, next) => {
  try {
    const { productId, warehouseId, quantity } = req.body

    if (!isPositiveInt(productId)) return fail(res, 'Некорректный productId')
    if (!isPositiveInt(warehouseId)) return fail(res, 'Некорректный warehouseId')
    if (!isPositiveInt(quantity)) return fail(res, 'Количество должно быть положительным числом')

    const result = await pool.request()
      .input('productId', sql.Int, productId)
      .input('warehouseId', sql.Int, warehouseId)
      .input('quantity', sql.Int, quantity)
      .execute('usp_ReceiveStock')

    return success(res, result.recordset[0], 201)
  } catch (err) {
    next(err)
  }
}

// POST /api/v1/stock/transfer { productId, fromWarehouseId, toWarehouseId, quantity }
export const transferStock = async (req, res, next) => {
  try {
    const { productId, fromWarehouseId, toWarehouseId, quantity } = req.body

    if (!isPositiveInt(productId)) return fail(res, 'Некорректный productId')
    if (!isPositiveInt(fromWarehouseId)) return fail(res, 'Некорректный fromWarehouseId')
    if (!isPositiveInt(toWarehouseId)) return fail(res, 'Некорректный toWarehouseId')
    if (!isPositiveInt(quantity)) return fail(res, 'Количество должно быть положительным числом')

    const result = await pool.request()
      .input('productId', sql.Int, productId)
      .input('fromWarehouseId', sql.Int, fromWarehouseId)
      .input('toWarehouseId', sql.Int, toWarehouseId)
      .input('quantity', sql.Int, quantity)
      .execute('usp_TransferStock')

    return success(res, { message: 'Перемещение выполнено' })
  } catch (err) {
    next(err)
  }
}
