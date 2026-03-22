// utils/response.js — единый формат JSON-ответов

export const success = (res, data, status = 200, meta = null) => {
  const body = { success: true, data, error: null }
  if (meta) body.meta = meta
  return res.status(status).json(body)
}

export const fail = (res, message, status = 400) => {
  return res.status(status).json({ success: false, data: null, error: message })
}
