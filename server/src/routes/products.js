// routes/products.js
import { Router } from 'express'
import {
  getProducts,
  getProductById,
  getProductsByVehicle
} from '../controllers/productsController.js'

const router = Router()

router.get('/', getProducts)
router.get('/by-vehicle', getProductsByVehicle)
router.get('/:id', getProductById)

export default router
