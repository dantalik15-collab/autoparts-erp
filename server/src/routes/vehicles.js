// routes/vehicles.js
import { Router } from 'express'
import { getMakes, getModelsByMake } from '../controllers/vehiclesController.js'

const router = Router()

router.get('/makes', getMakes)
router.get('/makes/:makeId/models', getModelsByMake)

export default router
