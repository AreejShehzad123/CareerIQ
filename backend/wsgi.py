"""Entry point.

Development:   python wsgi.py
Flask CLI:     flask --app wsgi init-db   |   flask --app wsgi seed
Production:    waitress-serve --listen=0.0.0.0:5000 wsgi:app
"""
from app import create_app

app = create_app()

if __name__ == "__main__":
    # Debug stays off by default; set APP_ENV=development and use FLASK_DEBUG=1 if you want reloads.
    app.run(host="0.0.0.0", port=5000)
