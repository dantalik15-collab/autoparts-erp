// utils/validators.js — валидация входных данных контроллеров

// Проверяет что значение — положительное целое число
export const isPositiveInt = (value) => {
  const num = Number(value)
  return Number.isInteger(num) && num > 0
}

// Проверяет что значение — неотрицательное целое число
export const isNonNegativeInt = (value) => {
  const num = Number(value)
  return Number.isInteger(num) && num >= 0
}

// Проверяет что строка не пустая после trim
export const isNonEmptyString = (value) => {
  return typeof value === 'string' && value.trim().length > 0
}

// Проверяет что значение входит в список допустимых
export const isOneOf = (value, allowed) => {
  return allowed.includes(value)
}

// Проверяет пагинацию, возвращает нормализованные значения
export const normalizePagination = (page, limit) => {
  const p = Number(page) || 1
  const l = Number(limit) || 20
  return {
    page: Math.max(1, p),
    limit: Math.min(100, Math.max(1, l))
  }
}

// Валидация массива позиций заказа
export const validateOrderItems = (items) => {
  if (!Array.isArray(items) || items.length === 0) {
    return 'Заказ должен содержать хотя бы одну позицию'
  }

  for (const item of items) {
    if (!isPositiveInt(item.productId)) {
      return 'Некорректный productId в позиции заказа'
    }
    if (!isPositiveInt(item.quantity)) {
      return 'Количество должно быть положительным числом'
    }
  }

  return null
}
