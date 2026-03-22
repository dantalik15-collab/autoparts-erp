// config/db.js — единый пул соединений к MS SQL Server
import sql from 'mssql'

const config = {
  server: process.env.DB_SERVER,
  database: process.env.DB_NAME,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  options: {
    encrypt: process.env.DB_ENCRYPT === 'true',
    trustServerCertificate: process.env.DB_TRUST_SERVER_CERTIFICATE === 'true'
  },
  pool: {
    max: 10,
    min: 0,
    idleTimeoutMillis: 30000
  }
}

// Один пул на всё приложение — переиспользуется во всех контроллерах
const pool = new sql.ConnectionPool(config)
const poolConnect = pool.connect()

poolConnect
  .then(() => console.log('Database connected'))
  .catch((err) => console.error('Database connection failed:', err.message))

export { sql, pool, poolConnect }
