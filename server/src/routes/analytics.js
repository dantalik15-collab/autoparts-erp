// routes/analytics.js
import { Router } from 'express'
import {
  getSalesReport,
  getTopProducts,
  getStockByCategory,
  getAbcAnalysis,
  getSlowMovingProducts,
  getTurnoverReport,
  getPriceHistory
} from '../controllers/analyticsController.js'

const router = Router()

router.get('/sales', getSalesReport)
router.get('/top-products', getTopProducts)
router.get('/stock-by-category', getStockByCategory)
router.get('/abc', getAbcAnalysis)
router.get('/slow-moving', getSlowMovingProducts)
router.get('/turnover', getTurnoverReport)
router.get('/price-history/:productId', getPriceHistory)

export default router
