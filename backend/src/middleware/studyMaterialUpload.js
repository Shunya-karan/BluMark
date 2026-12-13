import path from "node:path";
import multer from "multer";
import { rateLimit } from "express-rate-limit";
import AppError from "../utils/AppError.js";

const allowedMimeTypes = new Set([
  "application/pdf",
  "application/msword",
  "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  "application/vnd.ms-powerpoint",
  "application/vnd.openxmlformats-officedocument.presentationml.presentation",
  "image/jpeg",
  "image/png",
]);

const configuredMb = Number(process.env.STUDY_UPLOAD_MAX_MB ?? 30);
if (!Number.isInteger(configuredMb) || configuredMb < 1 || configuredMb > 30) {
  throw new Error("STUDY_UPLOAD_MAX_MB must be an integer from 1 to 30");
}

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: configuredMb * 1024 * 1024,
    files: 1,
    fields: 8,
    fieldSize: 32 * 1024,
  },
  fileFilter: (_req, file, callback) => {
    if (!allowedMimeTypes.has(file.mimetype)) {
      return callback(
        new AppError(
          "Unsupported file type. Upload PDF, DOC, DOCX, PPT, PPTX, JPG or PNG.",
          400,
        ),
      );
    }

    callback(null, true);
  },
});

const signatures = {
  ".pdf": ["application/pdf", Buffer.from("%PDF-")],
  ".doc": ["application/msword", Buffer.from("d0cf11e0a1b11ae1", "hex")],
  ".ppt": ["application/vnd.ms-powerpoint", Buffer.from("d0cf11e0a1b11ae1", "hex")],
  ".docx": ["application/vnd.openxmlformats-officedocument.wordprocessingml.document", Buffer.from("504b0304", "hex")],
  ".pptx": ["application/vnd.openxmlformats-officedocument.presentationml.presentation", Buffer.from("504b0304", "hex")],
  ".jpg": ["image/jpeg", Buffer.from("ffd8ff", "hex")],
  ".png": ["image/png", Buffer.from("89504e470d0a1a0a", "hex")],
};
signatures[".jpeg"] = signatures[".jpg"];

const uploadLimiter = (limit, keyGenerator) => rateLimit({
  windowMs: 15 * 60_000,
  limit,
  keyGenerator,
  skip: (req) => !req.user?.id || !req.user?.institutionId,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: { success: false, message: "Upload rate limit reached. Try again later." },
});
const limitUploader = uploadLimiter(20, (req) => `${req.user.institutionId}:${req.user.id}`);
const limitInstitution = uploadLimiter(120, (req) => req.user.institutionId);

let activeUploads = 0;

export default {
  single(field) {
    const parse = upload.single(field);
    const validateUpload = (req, res, next) => {
      if (activeUploads >= 4) {
        return next(new AppError("Too many uploads are in progress. Try again shortly.", 429));
      }
      activeUploads++;
      const release = () => {
        activeUploads--;
        res.removeListener("finish", release);
        res.removeListener("close", release);
      };
      res.once("finish", release);
      res.once("close", release);
      parse(req, res, (error) => {
        if (error?.code === "LIMIT_FILE_SIZE") {
          return next(new AppError("File exceeds the upload size limit", 413));
        }
        if (error) return next(error);
        const file = req.file;
        if (!file) return next();
        const name = file.originalname.split(/[\\/]/).pop().replace(/[\u0000-\u001f\u007f]/g, "");
        const ext = path.extname(name).toLowerCase();
        const expected = signatures[ext];
        if (!expected || file.mimetype !== expected[0] ||
            !file.buffer.subarray(0, expected[1].length).equals(expected[1])) {
          return next(new AppError("File content does not match the selected file type", 400));
        }
        if (ext === ".docx" || ext === ".pptx") {
          const entry = ext === ".docx" ? "word/document.xml" : "ppt/presentation.xml";
          if (!file.buffer.includes(Buffer.from("[Content_Types].xml")) ||
              !file.buffer.includes(Buffer.from(entry))) {
            return next(new AppError("Office document is missing its required entries", 400));
          }
        }
        file.originalname = name.slice(0, -ext.length).slice(0, 180 - ext.length) + ext;
        next();
      });
    };
    return [limitUploader, limitInstitution, validateUpload];
  },
};