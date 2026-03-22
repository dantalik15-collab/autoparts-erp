// tests/orders.test.js — интеграционные тесты
import { describe, it, expect, beforeAll, afterAll } from '@jest/globals'
import request from 'supertest'
import 'dotenv/config'
import { pool, poolConnect } from '../src/config/db.js'
import app from '../src/app.js'

let server

beforeAll(async () => {
  // Ждём подключения к БД
  await poolConnect
  // Запускаем сервер на случайном порту чтобы не конфликтовать
  server = app.listen(0)
})

afterAll(async () => {
  if (server) server.close()
  await pool.close()
})

describe('POST /api/v1/orders — создание заказа', () => {

  it('успешно создаёт заказ для розничного клиента', async () => {
    const res = await request(app)
      .post('/api/v1/orders')
      .send({
        customerId: 1,     // Смирнов, розница
        warehouseId: 1,
        items: [
          { productId: 34, quantity: 2 }  // Свечи NGK, розница 620
        ]
      })

    expect(res.status).toBe(201)
    expect(res.body.success).toBe(true)
    expect(res.body.data.OrderId).toBeDefined()
    expect(res.body.data.Status).toBe('New')
    expect(res.body.data.TotalAmount).toBe(1240) // 2 × 620
  })

  it('возвращает 400 при недостаточном остатке', async () => {
    const res = await request(app)
      .post('/api/v1/orders')
      .send({
        customerId: 1,
        warehouseId: 1,
        items: [
          { productId: 1, quantity: 999999 }
        ]
      })

    expect(res.status).toBe(400)
    expect(res.body.success).toBe(false)
    expect(res.body.error).toMatch(/остатка/i)
  })

  it('применяет оптовую цену со скидкой для wholesale-клиента', async () => {
    // Клиент 9 — ООО "АвтоТрейд", wholesale, скидка 12%
    // Товар 34 — свечи, WholesalePrice = 510, скидка 12% → 510 * 0.88 = 448.80
    const res = await request(app)
      .post('/api/v1/orders')
      .send({
        customerId: 9,
        warehouseId: 1,
        items: [
          { productId: 34, quantity: 5 }
        ]
      })

    expect(res.status).toBe(201)
    expect(res.body.success).toBe(true)
    // 5 × 448.80 = 2244.00
    expect(res.body.data.TotalAmount).toBe(2244)
  })

  it('возвращает 400 при пустом теле запроса', async () => {
    const res = await request(app)
      .post('/api/v1/orders')
      .send({})

    expect(res.status).toBe(400)
    expect(res.body.success).toBe(false)
  })
})

describe('POST /api/v1/stock/receive — приход товара', () => {

  it('увеличивает остаток и возвращает новое количество', async () => {
    // Запоминаем текущий остаток
    const before = await request(app).get('/api/v1/products/36')
    const stockBefore = before.body.data.TotalStock

    const res = await request(app)
      .post('/api/v1/stock/receive')
      .send({
        productId: 36,
        warehouseId: 1,
        quantity: 10
      })

    expect(res.status).toBe(201)
    expect(res.body.success).toBe(true)
    expect(res.body.data.NewQuantity).toBeGreaterThan(0)

    // Проверяем что остаток увеличился
    const after = await request(app).get('/api/v1/products/36')
    expect(after.body.data.TotalStock).toBe(stockBefore + 10)
  })
})

describe('GET /api/v1/products/by-vehicle — подбор по автомобилю', () => {

  it('возвращает запчасти для конкретного авто', async () => {
    const res = await request(app)
      .get('/api/v1/products/by-vehicle?makeId=1&modelId=1')

    expect(res.status).toBe(200)
    expect(res.body.success).toBe(true)
    expect(res.body.data.length).toBeGreaterThan(0)

    // Все результаты должны быть для Toyota Camry
    res.body.data.forEach(product => {
      expect(product.MakeName).toBe('Toyota')
      expect(product.ModelName).toBe('Camry')
    })
  })
})