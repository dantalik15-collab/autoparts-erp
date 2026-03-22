// routes/customers.js
import { Router } from 'express'
import { getCustomers, getCustomerById } from '../controllers/customersController.js'

const router = Router()

router.get('/', getCustomers)
router.get('/:id', getCustomerById)

export default router
