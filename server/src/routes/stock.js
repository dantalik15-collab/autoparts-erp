// routes/stock.js
import { Router } from 'express'
import { receiveStock, transferStock } from '../controllers/stockController.js'

const router = Router()

router.post('/receive', receiveStock)
router.post('/transfer', transferStock)

export default router
