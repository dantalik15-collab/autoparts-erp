// middleware/errorHandler.js — централизованная обработка ошибок

export default (err, req, res, next) => {
  console.error(`[${new Date().toISOString()}] ${err.stack}`)

  // Ошибки из хранимых процедур (THROW 50xxx)
  if (err.number && err.number >= 50000) {
    return res.status(400).json({
      success: false,
      data: null,
      error: err.message
    })
  }

  res.status(err.status || 500).json({
    success: false,
    data: null,
    error: process.env.NODE_ENV === 'production'
      ? 'Внутренняя ошибка сервера'
      : err.message
  })
}
