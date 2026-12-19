# PlanetDrugsDirect API

REST API каталогу ліків (Flask + MySQL), розгорнуте в Microsoft Azure. Лабораторні роботи №1 і №2 з дисципліни «Хмарні технології».

**Публічна адреса:** http://planetdrugs-wl35h6.polandcentral.cloudapp.azure.com

## Архітектура

```text
Інтернет ──HTTP:80──► Application Gateway (snet-gateway, єдина публічна адреса)
                            │ HTTPS, health check /health
                            ▼
                      Container Apps: api, 1–4 екземпляри (snet-apps, внутрішнє середовище)
                            │ TLS:3306, дозволено лише з snet-apps
                            ▼
                      MySQL Flexible Server (snet-db, без публічної адреси)

GitHub Actions ──OIDC──► Container Registry ──► нова ревізія api
```

## Структура

| Шлях | Вміст |
|---|---|
| `app/`, `run.py`, `init.sql` | код застосунку і схема бази |
| `Dockerfile`, `compose.yaml` | образ і локальний запуск |
| `terraform/network.tf` | мережа, підмережі, правила NSG |
| `terraform/database.tf` | MySQL у приватній підмережі |
| `terraform/app.tf` | реєстр образів, Container Apps, масштабування |
| `terraform/gateway.tf` | балансувальник і health check |
| `terraform/github.tf` | доступ GitHub Actions через OIDC |
| `terraform/monitoring.tf` | панель, сповіщення, бюджет |
| `.github/workflows/deploy.yml` | автоматичний деплой |
| `loadtest/`, `docs/` | навантажувальний тест і документація лабораторної №2 |

## Локальний запуск

```bash
docker compose up -d --build
curl localhost:5000/health
```

Дані зберігаються у volume `mysql_data` і переживають `docker compose down`.

## Розгортання

Потрібні Terraform, Azure CLI (`az login`) і Docker.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # вказати свою пошту
terraform init
terraform apply
```

Terraform збирає перший образ, публікує його в реєстр і записує параметри для workflow у `.github/deploy.env` (секретів там немає). Пароль бази генерується і зберігається лише у стані Terraform та в секреті Container Apps.

Видалення всіх ресурсів: `terraform destroy`.

## Автоматичний деплой

Push у `main` запускає збірку образу з тегом, що дорівнює хешу коміту, публікацію в реєстр і оновлення сервісу. Версію видно у відповіді `GET /`. Повернутися до попередньої версії:

```bash
az containerapp update -n api -g <група> --image <реєстр>.azurecr.io/api:<хеш коміту>
```

## Ендпоінти

| Шлях | Дія |
|---|---|
| `GET /`, `GET /health` | версія; стан і зв'язок із базою |
| `/drugs/`, `/drugs/<id>` | CRUD препаратів; `GET /drugs/` повертає 100 найновіших |
| `GET /drugs/manufacturers`, `/with-ingredients`, `/with-usages` | препарати з пов'язаними даними |
| `GET /drugs/cache-stats` | статистика кешу |
| `/categories/`, `/manufacturers/`, `/packages/`, `/ingredients/`, `/usages/`, `/suppliers/` | довідники |
