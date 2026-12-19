FROM python:3.12.8-slim

# Встановлюємо системні пакети для компіляції mysqlclient
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    default-libmysqlclient-dev \
    pkg-config \
    && rm -rf /var/lib/apt/lists/*

# Створюємо непривілейованого користувача
RUN useradd -m -u 1000 appuser

WORKDIR /app

# Окремий шар для залежностей (кешування при зміні коду)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Копіюємо код застосунку та передаємо права appuser
COPY --chown=appuser:appuser . .

USER appuser

# Версія (хеш коміту) видна у відповіді GET /
ARG APP_VERSION=local
ENV APP_VERSION=$APP_VERSION

EXPOSE 5000

CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--preload", "run:app"]
