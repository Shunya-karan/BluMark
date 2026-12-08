import AppError from "../utils/AppError.js";

const errorHandler = (err, req, res, next) => {
  if (res.headersSent) return next(err);

  let e = err;
  if (err.code === "P2002") {
    e = new AppError("A record with these details already exists", 409);
  } else if (err.code === "P2025") {
    e = new AppError("Record not found", 404);
  }

  const statusCode = e.statusCode || err.status || err.statusCode || 500;

  if (statusCode >= 500) {
    console.error(JSON.stringify({
      event: "api_error", requestId: req.id, method: req.method,
      route: req.route?.path, statusCode, errorType: err.name,
      errorCode: typeof err.code === "string" && /^[A-Z0-9_]{1,40}$/.test(err.code) ? err.code : undefined,
    }));
  }

  const body = {
    success: false,
    message: statusCode < 500 && e instanceof AppError ? e.message : "Internal server error",
  };

  if (statusCode < 500 && e.details) {
    body.details = e.details;
  }

  return res.status(statusCode).json(body);
};

export default errorHandler;
