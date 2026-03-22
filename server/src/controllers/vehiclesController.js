// controllers/vehiclesController.js
import { pool, sql } from '../config/db.js'
import { success, fail } from '../utils/response.js'
import { isPositiveInt } from '../utils/validators.js'

// GET /api/v1/vehicles/makes
export const getMakes = async (req, res, next) => {
  try {
    const result = await pool.request()
      .query('SELECT MakeId, Name FROM VehicleMakes ORDER BY Name')

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}

// GET /api/v1/vehicles/makes/:makeId/models
export const getModelsByMake = async (req, res, next) => {
  try {
    const { makeId } = req.params

    if (!isPositiveInt(makeId)) return fail(res, 'Некорректный ID марки')

    const result = await pool.request()
      .input('makeId', sql.Int, makeId)
      .query(`
        SELECT vm.ModelId, vm.Name AS ModelName,
               vy.YearId, vy.YearFrom, vy.YearTo
        FROM VehicleModels vm
        LEFT JOIN VehicleYears vy ON vm.ModelId = vy.ModelId
        WHERE vm.MakeId = @makeId
        ORDER BY vm.Name, vy.YearFrom
      `)

    return success(res, result.recordset)
  } catch (err) {
    next(err)
  }
}
