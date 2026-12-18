# Навантажувальне тестування (Завдання 2)

## 1. Команда запуску та сценарій
Сценарій у loadtest/loadtest.py запускається однією командою:
python3 loadtest/loadtest.py https://api-planetdrugs-z4qeqf.azurewebsites.net

- Профіль (1:9): 1 запис (POST /drugs/) + 9 читань (GET /drugs/, GET /drugs/<id>, GET /categories/, GET /manufacturers/, GET /drugs/manufacturers, GET /drugs/with-ingredients).
- Фази (570 с / 9.5 хв, N = 20): Ramp-up 150 с -> Steady 300 с -> Ramp-down 120 с.

## 2. Підсумковий звіт (прогін без кешу)
- Усього запитів: 730
- RPS: 1.28 запитів/с
- Частка помилок (таймаути 15 с): 72.05% (526)
- Латентність p50: 15226.72 мс
- Латентність p95: 15506.81 мс
- Латентність p99: 30253.90 мс
