# AutoParts ERP-lite

Система управления складом автозапчастей с элементами ERP: учёт товаров, кросс-применимость по автомобилям, работа с поставщиками, разделение опт/розница, аналитический дашборд.

## Скриншоты



![Каталог товаров](screenshots/katalog.png)

![Создание заказа](screenshots/new_zakaz.png) 

![Детали заказа](screenshots/detali_zakaza.png)

![Клиенты](screenshots/clients.png)

![Дашборд](screenshots/dashboard.png)

## Стек технологий

| Слой | Технология |
|---|---|
| База данных | MS SQL Server 2025 Express |
| Бэкенд | Node.js 24 + Express 5 + mssql 12 |
| Фронтенд | Vue 2.7 + Vue Router 3 + Vuex 3 |
| Графики | Chart.js 4 + vue-chartjs 5 |
| Тестирование | Jest + supertest |

## Функциональность

- **Каталог товаров** — поиск, фильтрация по категории, подбор по автомобилю (марка → модель → год)
- **Карточка товара** — совместимые автомобили, OEM/аналоги, цены (закупка/розница/опт)
- **Создание заказов** — выбор клиента (опт/розница), автоматический расчёт цены с учётом типа клиента и скидки ценовой группы
- **Управление заказами** — конечный автомат статусов (Новый → Подтверждён → Собран → Отгружен)
- **Приход товара** — оприходование с записью движения склада
- **Клиенты** — розница и опт с ценовыми группами
- **Дашборд** — продажи по дням, топ-10 товаров, остатки по категориям, ABC-анализ, неликвиды

## Как запустить

### 1. База данных

Установите MS SQL Server Express (2022 или 2025) с Mixed Mode Authentication.

Создайте базу данных и выполните скрипты в указанном порядке:

```sql
CREATE DATABASE AutoPartsERP
```

```
database/01_schema.sql      -- таблицы
database/02_indexes.sql     -- индексы
database/03_procedures.sql  -- хранимые процедуры
database/04_functions.sql   -- пользовательские функции
database/05_triggers.sql    -- триггеры
database/06_seed.sql        -- тестовые данные
database/07_views.sql       -- представления
```

### 2. Бэкенд

```bash
cd server
cp .env.example .env        # настройте подключение к БД
npm install
node src/app.js             # или npm run dev для hot-reload
```

Сервер запустится на `http://localhost:3000`.

### 3. Фронтенд

```bash
cd client
npm install
npm run serve
```

Откройте `http://localhost:8080` в браузере.

### 4. Тесты

```bash
cd server
npm test
```

## Структура проекта

```
autoparts-erp/
├── database/
│   ├── 01_schema.sql         # 16 таблиц
│   ├── 02_indexes.sql        # 7 индексов с обоснованиями
│   ├── 03_procedures.sql     # 15 хранимых процедур
│   ├── 04_functions.sql      # 3 функции (scalar + table-valued)
│   ├── 05_triggers.sql       # триггер аудита цен
│   ├── 06_seed.sql           # реалистичные тестовые данные
│   └── 07_views.sql          # 3 представления
├── server/
│   ├── src/
│   │   ├── config/db.js      # пул соединений mssql
│   │   ├── controllers/      # 7 контроллеров
│   │   ├── routes/           # 7 роутов
│   │   ├── middleware/       # обработка ошибок
│   │   ├── utils/            # валидация, формат ответов
│   │   └── app.js
│   ├── tests/                # интеграционные тесты
│   ├── .env.example
│   └── package.json
├── client/
│   ├── src/
│   │   ├── api/              # единый Axios-инстанс
│   │   ├── store/modules/    # 5 Vuex модулей
│   │   ├── views/            # 8 страниц
│   │   ├── utils/            # форматирование
│   │   ├── router/
│   │   └── App.vue
│   └── package.json
└── README.md
```

## API-эндпоинты

| Метод | URL | Описание |
|---|---|---|
| GET | `/api/v1/products` | Каталог с пагинацией и фильтрами |
| GET | `/api/v1/products/:id` | Карточка товара с OEM и совместимостью |
| GET | `/api/v1/products/by-vehicle` | Подбор по марке/модели/году |
| POST | `/api/v1/orders` | Создание заказа |
| GET | `/api/v1/orders` | Список заказов с фильтрами |
| GET | `/api/v1/orders/:id` | Детали заказа с позициями |
| PATCH | `/api/v1/orders/:id/status` | Смена статуса заказа |
| POST | `/api/v1/stock/receive` | Приход товара на склад |
| POST | `/api/v1/stock/transfer` | Перемещение между складами |
| GET | `/api/v1/customers` | Список клиентов |
| GET | `/api/v1/vehicles/makes` | Марки автомобилей |
| GET | `/api/v1/analytics/sales` | Продажи за период |
| GET | `/api/v1/analytics/top-products` | Топ товаров по выручке |
| GET | `/api/v1/analytics/abc` | ABC-анализ |
| GET | `/api/v1/analytics/slow-moving` | Неликвиды |
| GET | `/api/v1/analytics/turnover` | Оборачиваемость товаров |
| POST | `/api/v1/integration/sync-vehicles` | Синхронизация с NHTSA API |

## Примеры T-SQL

### ABC-анализ товаров (оконные функции)

```sql
WITH ProductRevenue AS (
    SELECT p.ProductId, p.Name, SUM(oi.LineTotal) AS Revenue
    FROM OrderItems oi
    INNER JOIN Orders o ON oi.OrderId = o.OrderId
    INNER JOIN Products p ON oi.ProductId = p.ProductId
    WHERE o.Status <> 'Cancelled'
    GROUP BY p.ProductId, p.Name
),
RankedProducts AS (
    SELECT *,
        SUM(Revenue) OVER (ORDER BY Revenue DESC) AS CumulativeRevenue,
        SUM(Revenue) OVER () AS TotalRevenue
    FROM ProductRevenue
)
SELECT Name, Revenue,
    CASE
        WHEN CumulativeRevenue * 100.0 / TotalRevenue <= 80 THEN 'A'
        WHEN CumulativeRevenue * 100.0 / TotalRevenue <= 95 THEN 'B'
        ELSE 'C'
    END AS AbcCategory
FROM RankedProducts
ORDER BY Revenue DESC
```

### Создание заказа (атомарная транзакция)

Процедура `usp_CreateOrder` за одну транзакцию: парсит JSON-позиции → проверяет остатки → рассчитывает цену через `ufn_GetEffectivePrice` (опт/розница + скидка группы) → создаёт заказ → списывает остатки → пишет движения склада.

### Конечный автомат статусов заказа

```
New → Confirmed → Assembled → Shipped
 ↓         ↓
Cancelled  Cancelled
```

Процедура `usp_UpdateOrderStatus` хранит таблицу допустимых переходов и блокирует недопустимые.

## ER-диаграмма

```
Categories ←── Products ──→ Suppliers
    ↑              │
    └─ (self)      ├──→ Stock ──→ Warehouses
                   ├──→ StockMovements
                   ├──→ OrderItems ──→ Orders ──→ Customers ──→ PriceGroups
                   ├──→ ProductVehicles ──→ VehicleYears ──→ VehicleModels ──→ VehicleMakes
                   ├──→ ProductOemNumbers
                   └──→ PriceAudit
```

## Архитектурные решения

- **Бизнес-логика в T-SQL** — расчёт цен, проверка остатков, валидация статусов реализованы в хранимых процедурах. Node.js только вызывает процедуры и возвращает результат.
- **MERGE для UPSERT** — приход товара использует MERGE для атомарного создания/обновления записи остатка.
- **UPDLOCK при списании** — блокировка строк Stock предотвращает гонку при параллельных заказах.
- **JSON-параметры** — позиции заказа передаются одним JSON-параметром вместо множества вызовов.
- **Единый формат ответов** — все API возвращают `{ success, data, error, meta }`.
- **Триггер аудита** — multi-row safe через JOIN `inserted`/`deleted`.
