import express from "express";
import request from "supertest";
import { describe, expect, it } from "vitest";
import upload from "../src/middleware/studyMaterialUpload.js";
import errorHandler from "../src/middleware/error-handler.js";

const app = express();
app.post("/upload", upload.single("file"), (_req, res) => res.sendStatus(204));
app.use(errorHandler);

describe("study upload format checks", () => {
  it("rejects a text file labeled as a PDF", async () => {
    const result = await request(app).post("/upload")
      .attach("file", Buffer.from("plain text"), { filename: "notes.pdf", contentType: "application/pdf" });
    expect(result.status).toBe(400);
  });

  it("rejects unrelated ZIP bytes labeled as a Word document", async () => {
    const bytes = Buffer.from("504b030400000000", "hex");
    const result = await request(app).post("/upload").attach("file", bytes, {
      filename: "notes.docx",
      contentType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    });
    expect(result.status).toBe(400);
  });
});
