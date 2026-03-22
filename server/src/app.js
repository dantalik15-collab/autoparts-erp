// app.js — точка входа приложения
import 'dotenv/config'
import express from 'express'
import cors from 'cors'
import morgan from 'morgan'
import { fileURLToPath } from 'url'

import { poolConnect } from './config/db.js'
import errorHandler from './middleware/errorHandler.js'

import productsRouter from './routes/products.js'
import ordersRouter from './routes/orders.js'
import stockRouter from './routes/stock.js'
import customersRouter from './routes/customers.js'
import vehiclesRouter from './routes/vehicles.js'
import analyticsRouter from './routes/analytics.js'
import integrationRouter from './routes/integration.js'

const app = express()
const PORT = process.env.PORT || 3000

// Middleware
app.use(cors())
app.use(morgan('dev'))
app.use(express.json())

// Роуты
app.use('/api/v1/products', productsRouter)
app.use('/api/v1/orders', ordersRouter)
app.use('/api/v1/stock', stockRouter)
app.use('/api/v1/customers', customersRouter)
app.use('/api/v1/vehicles', vehiclesRouter)
app.use('/api/v1/analytics', analyticsRouter)
app.use('/api/v1/integration', integrationRouter)

// 404
app.use((req, res) => {
  res.status(404).json({ success: false, data: null, error: 'Маршрут не найден' })
})

// Обработка ошибок
app.use(errorHandler)

// Запуск сервера только при прямом вызове (не при импорте из тестов)
const isMainModule = process.argv[1] &&
  fileURLToPath(import.meta.url) === process.argv[1]

if (isMainModule) {
  poolConnect.then(() => {
    app.listen(PORT, () => {
      console.log(`Server running on port ${PORT}`)
    })
  })
}

export default app