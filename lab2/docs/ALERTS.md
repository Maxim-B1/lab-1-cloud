# Налаштування сповіщень (Завдання 4)

## 1. Умова спрацювання та обґрунтування
У Terraform (azurerm_monitor_metric_alert.high_latency + azurerm_monitor_action_group.email_alert) налаштовано Email-сповіщення на max.maxon2020@gmail.com:
- Метрика: OnDemandFunctionExecutionCount (Total > 30 за вікно PT5M, перевірка PT1M, auto_mitigate = true).
- Обґрунтування: у простої кількість запитів дорівнює 0, а під навантаженням перевищує 30 за вікно спостереження, сигналізуючи про піковий трафік і зростання черги.

## 2. Результати тестування та оцінка часу реакції
- Отримано лист Fired: Sev2 Azure Monitor Alert alert-planetdrugs-latency (19:05:25 UTC) та після спаду навантаження лист Resolved: Sev2 Azure Monitor Alert alert-planetdrugs-latency (19:10:17 UTC).
- Час реакції: ~3–4 хвилини від початку сталого навантаження (агрегація метрик + 1 хв цикл перевірки + доставка SMTP). Для продакшн-сервісу це прийнятно для сповіщення інженера, але для миттєвого захисту трафіку має доповнюватися автомасштабуванням.
