import pymysql
pymysql.install_as_MySQLdb()
import os
from flask import Flask, jsonify
from app.utils.config_loader import load_config
from app.db import mysql

from app.my_project.categories.route import bp as categories_bp
from app.my_project.manufacturers.route import bp as manufacturers_bp
from app.my_project.drugs.route import bp as drugs_bp
from app.my_project.packages.route import bp as packages_bp
from app.my_project.ingredients.route import bp as ingredients_bp
from app.my_project.usages.route import bp as usages_bp
from app.my_project.suppliers.route import bp as suppliers_bp


def init_db_schema(app):
    """Ініціалізує таблиці та початкові дані з init.sql, якщо база порожня."""
    init_path = os.path.join(os.path.dirname(__file__), "init.sql")
    if not os.path.exists(init_path):
        return
    try:
        with app.app_context():
            cur = mysql.connection.cursor()
            # Блокування: кілька екземплярів можуть стартувати одночасно
            cur.execute("SELECT GET_LOCK('init_schema', 30)")
            cur.execute(
                "SELECT 1 FROM information_schema.tables "
                "WHERE table_schema = DATABASE() AND LOWER(table_name) = 'categories'"
            )
            if cur.fetchone():
                cur.close()
                return
            with open(init_path, "r", encoding="utf-8") as f:
                sql_script = f.read()
            for statement in sql_script.split(";"):
                stmt = statement.strip()
                if stmt and not stmt.upper().startswith(("CREATE DATABASE", "USE ")):
                    cur.execute(stmt)
            mysql.connection.commit()
            cur.close()
            print("Database schema initialized successfully.")
    except Exception as e:
        print(f"DB init skipped or failed: {e}")


def create_app():
    app = Flask(__name__)

    config = load_config("app/config/app.yml")
    mysql_cfg = config.get("mysql", {})

    app.config["MYSQL_HOST"] = os.getenv("MYSQL_HOST", mysql_cfg.get("MYSQL_HOST", "localhost"))
    app.config["MYSQL_PORT"] = int(os.getenv("MYSQL_PORT", mysql_cfg.get("MYSQL_PORT", 3306)))
    app.config["MYSQL_USER"] = os.getenv("MYSQL_USER", mysql_cfg.get("MYSQL_USER", "root"))
    app.config["MYSQL_PASSWORD"] = os.getenv("MYSQL_PASSWORD", mysql_cfg.get("MYSQL_PASSWORD", ""))
    app.config["MYSQL_DB"] = os.getenv("MYSQL_DB", mysql_cfg.get("MYSQL_DB", "planetdrugsdirect"))
    app.config["MYSQL_CURSORCLASS"] = "DictCursor"

    if os.getenv("MYSQL_SSL", "false").lower() == "true":
        app.config["MYSQL_CUSTOM_OPTIONS"] = {"ssl": {"fake_flag_to_enable_tls": True}}

    mysql.init_app(app)

    @app.get("/")
    def index():
        return jsonify({
            "status": "running",
            "service": "PlanetDrugsDirect API",
            "version": os.getenv("APP_VERSION", "local"),
        }), 200

    @app.get("/health")
    def health():
        try:
            cur = mysql.connection.cursor()
            cur.execute("SELECT 1")
            cur.close()
            return jsonify({"status": "healthy", "database": "connected"}), 200
        except Exception as e:
            return jsonify({"status": "unhealthy", "error": str(e)}), 500

    app.register_blueprint(categories_bp)
    app.register_blueprint(manufacturers_bp)
    app.register_blueprint(drugs_bp)
    app.register_blueprint(packages_bp)
    app.register_blueprint(ingredients_bp)
    app.register_blueprint(usages_bp)
    app.register_blueprint(suppliers_bp)

    init_db_schema(app)
    return app


app = create_app()

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", 5000)))
