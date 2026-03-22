// controllers/analyticsController.js
import { pool, sql } from '../config/db.js'
import { success, fail } from '../utils/response.js'
import { isPositiveInt } from '../utils/validators.js'

// GET /api/v1/analytics/sales?dateFrom=...&dateTo=...
export const getSalesReport = async (req, res, next) => {
  try {
    const { dateFrom, dateTo } = req.query

    const result = await pool.request()
      .input('dateFrom', sql.DateTime, dateFrom || null)
      .input('dateTo', sql.DateTime, dateTo || null)
      .execute('usp_GetSalesReport')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/analytics/top-products?top=10&dateFrom=...&dateTo=...
export const getTopProducts = async (req, res, next) => {
  try {
    const { top, dateFrom, dateTo } = req.query

    const result = await pool.request()
      .input('top', sql.Int, top || 10)
      .input('dateFrom', sql.DateTime, dateFrom || null)
      .input('dateTo', sql.DateTime, dateTo || null)
      .execute('usp_GetTopProducts')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/analytics/stock-by-category
export const getStockByCategory = async (req, res, next) => {
  try {
    const result = await pool.request()
      .execute('usp_GetStockByCategory')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/analytics/abc?dateFrom=...&dateTo=...
export const getAbcAnalysis = async (req, res, next) => {
  try {
    const { dateFrom, dateTo } = req.query

    const result = await pool.request()
      .input('dateFrom', sql.DateTime, dateFrom || null)
      .input('dateTo', sql.DateTime, dateTo || null)
      .execute('usp_GetAbcAnalysis')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/analytics/slow-moving?days=30
export const getSlowMovingProducts = async (req, res, next) => {
  try {
    const { days } = req.query

    const result = await pool.request()
      .input('days', sql.Int, days || 30)
      .execute('usp_GetSlowMovingProducts')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/analytics/turnover?dateFrom=...&dateTo=...
export const getTurnoverReport = async (req, res, next) => {
  try {
    const { dateFrom, dateTo } = req.query

    const result = await pool.request()
      .input('dateFrom', sql.DateTime, dateFrom || null)
      .input('dateTo', sql.DateTime, dateTo || null)
      .execute('usp_GetTurnoverReport')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/analytics/price-history/:productId?dateFrom=...&dateTo=...
export const getPriceHistory = async (req, res, next) => {
  try {
    const { productId } = req.params
    const { dateFrom, dateTo } = req.query

    if (!isPositiveInt(productId)) return fail(res, 'Некорректный ID товара')

    const result = await pool.request()
      .input('productId', sql.Int, productId)
      .input('dateFrom', sql.DateTime, dateFrom || null)
      .input('dateTo', sql.DateTime, dateTo || null)
      .execute('usp_GetPriceHistory')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}
