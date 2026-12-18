# Автоматичне масштабування та панель моніторингу (Завдання 1 і 3)

## 1. Параметри політики масштабування у Terraform
- Мінімальна кількість екземплярів: 1 (0 у тривалому простої).
- Максимальна кількість екземплярів: 4 (maximum_instance_count = 4), пам'ять: 512 МБ.
- Цільова метрика: кількість запитів (OnDemandFunctionExecutionCount). Для I/O-bound REST API, що очікує відповіді від MySQL у polandcentral, кількість запитів точніше відображає навантаження, ніж CPU (< 1%).

## 2. Період стабілізації (Cooldown)
Cooldown — мінімальний час очікування після масштабування перед наступною зміною кількості інстансів. При cooldown = 0 виникає flapping (постійне додавання і видалення екземплярів при коливаннях трафіку, холодні старти та обриви з'єднань).

## 3. Панель моніторингу (5 графіків у Terraform)
Створено azurerm_portal_dashboard.main (dash-planetdrugs-z4qeqf) із метриками: InstanceCount, CpuPercentage, OnDemandFunctionExecutionCount, HttpResponseTime, OnDemandFunctionExecutionUnits.
- Затримка додавання (Scale-Out, 30–90 с): агрегація метрик (1 хв), виділення контейнера, cold start Python та TLS-з'єднання з MySQL.
- Затримка вилучення (Scale-In, 3–5 хв): очікування cooldown та коректне завершення поточних запитів (graceful shutdown).
