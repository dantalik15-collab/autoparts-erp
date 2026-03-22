// controllers/integrationController.js
// Интеграция с NHTSA Vehicle API для синхронизации марок автомобилей
import { pool, sql } from '../config/db.js'
import { success, fail } from '../utils/response.js'

const VEHICLE_API_URL = process.env.VEHICLE_API_URL || 'https://vpic.nhtsa.dot.gov/api'
const TIMEOUT_MS = 10000

// POST /api/v1/integration/sync-vehicles
export const syncVehicles = async (req, res, next) => {
  try {
    // Запрос к NHTSA API — список марок
    const controller = new AbortController()
    const timeout = setTimeout(() => controller.abort(), TIMEOUT_MS)

    let response
    try {
      response = await fetch(
        `${VEHICLE_API_URL}/vehicles/GetAllMakes?format=json`,
        { signal: controller.signal }
      )
    } catch (fetchErr) {
      clearTimeout(timeout)
      // Если API недоступен — возвращаем понятную ошибку
      return fail(res, `Внешний API недоступен: ${fetchErr.message}`, 502)
    } finally {
      clearTimeout(timeout)
    }

    if (!response.ok) {
      return fail(res, `Внешний API вернул ошибку: ${response.status}`, 502)
    }

    const data = await response.json()
    const makes = data.Results

    if (!Array.isArray(makes) || makes.length === 0) {
      return fail(res, 'Внешний API вернул пустой список марок', 502)
    }

    // Берём только популярные марки (фильтруем по нашему списку)
    const popularMakes = [
      'Toyota', 'Volkswagen', 'Hyundai', 'Kia', 'Nissan',
      'Ford', 'Chevrolet', 'Skoda', 'Renault', 'BMW',
      'Mercedes-Benz', 'Audi', 'Honda', 'Mazda', 'Mitsubishi'
    ]

    const filteredMakes = makes.filter((m) =>
      popularMakes.includes(m.Make_Name)
    )

    // Идемпотентная синхронизация — MERGE не создаёт дубликатов
    let synced = 0
    let skipped = 0

    for (const make of filteredMakes) {
      const result = await pool.request()
        .input('name', sql.NVarChar(100), make.Make_Name)
        .query(`
          MERGE VehicleMakes AS target
          USING (SELECT @name AS Name) AS source
          ON target.Name = source.Name
          WHEN NOT MATCHED THEN
            INSERT (Name) VALUES (source.Name)
          WHEN MATCHED THEN
            UPDATE SET Name = source.Name;

          SELECT @@ROWCOUNT AS Affected
        `)

      // MERGE всегда возвращает 1, но если MATCHED — это update без изменений
      synced++
    }

    return success(res, {
      message: 'Синхронизация завершена',
      totalFromApi: makes.length,
      filtered: filteredMakes.length,
      processed: synced
    })
  } catch (err) {
    next(err)
  }
}
