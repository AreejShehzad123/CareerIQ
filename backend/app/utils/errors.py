"""Consistent JSON errors. Clients always receive: {"error": {"code", "message", "details"?}}."""
import logging

from flask import Flask, jsonify
from pydantic import ValidationError
from pymongo.errors import PyMongoError
from werkzeug.exceptions import HTTPException

log = logging.getLogger(__name__)


class ApiError(Exception):
    def __init__(self, status: int, code: str, message: str, details=None):
        super().__init__(message)
        self.status = status
        self.code = code
        self.message = message
        self.details = details


def bad_request(message: str, details=None) -> ApiError:
    return ApiError(400, "bad_request", message, details)


def unauthorized(message: str = "Authentication required.") -> ApiError:
    return ApiError(401, "unauthorized", message)


def forbidden(message: str = "You do not have permission to do this.") -> ApiError:
    return ApiError(403, "forbidden", message)


def not_found(message: str = "Not found.") -> ApiError:
    return ApiError(404, "not_found", message)


def conflict(message: str) -> ApiError:
    return ApiError(409, "conflict", message)


def _payload(code: str, message: str, details=None):
    body = {"error": {"code": code, "message": message}}
    if details:
        body["error"]["details"] = details
    return jsonify(body)


def register_error_handlers(app: Flask) -> None:
    @app.errorhandler(ApiError)
    def handle_api_error(err: ApiError):
        return _payload(err.code, err.message, err.details), err.status

    @app.errorhandler(ValidationError)
    def handle_validation(err: ValidationError):
        details = [
            {"field": ".".join(str(p) for p in e["loc"]), "message": e["msg"].removeprefix("Value error, ")}
            for e in err.errors()
        ]
        return _payload("validation_error", "Some fields are invalid.", details), 422

    @app.errorhandler(HTTPException)
    def handle_http(err: HTTPException):
        code = (err.name or "error").lower().replace(" ", "_")
        return _payload(code, err.description or err.name), err.code or 500

    @app.errorhandler(PyMongoError)
    def handle_db(err: PyMongoError):
        log.exception("Database error")
        return _payload("database_unavailable", "The database is temporarily unavailable."), 503

    @app.errorhandler(Exception)
    def handle_unexpected(err: Exception):
        log.exception("Unhandled error")  # stack trace goes to logs, never to the client
        return _payload("server_error", "Something went wrong on our side."), 500
