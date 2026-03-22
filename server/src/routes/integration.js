// routes/integration.js
import { Router } from 'express'
import { syncVehicles } from '../controllers/integrationController.js'

const router = Router()

router.post('/sync-vehicles', syncVehicles)

export default router
